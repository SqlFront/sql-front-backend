import inspect
import logging
import re
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from config import settings
from database import get_db
from src.api.dependencies import get_achievement_repository
from src.models.user import User
from src.repositories.achievement import AchievementRepository
from src.repositories.quest import QuestRepository
from src.schemas.quest import (
    QuestClueResponse,
    QuestHistoryResponse,
    QuestProgressResponse,
    QuestRunRequest,
    QuestSubmitRequest,
    QuestSubmitResponse,
    QuestsListResponse,
    SQLResponse,
)
from src.utils.auth import get_current_user
from src.utils.quest_loader import QuestLoader
from src.utils.scoring_service import ScoringService
from src.utils.sql_executor import SQLExecutor

logger = logging.getLogger("api.quests")

router = APIRouter(prefix="/api/quests", tags=["Квесты"])
sql_executor = SQLExecutor(settings.QUEST_DATABASE_URL)


def get_quest_repository(db: AsyncSession = Depends(get_db)) -> QuestRepository:
    return QuestRepository(db)


def sanitize_quest_query(query: str) -> str:
    """Нормализация и очистка SQL-запроса перед валидацией и выполнением.
    Удаляет хвостовые точки с запятой, пробелы, символы табуляции и переводы строк.
    """
    if not query:
        return ""
    cleaned = query.strip()
    while cleaned and (
        cleaned.endswith(";")
        or cleaned.endswith(" ")
        or cleaned.endswith("\n")
        or cleaned.endswith("\r")
        or cleaned.endswith("\t")
    ):
        cleaned = cleaned.rstrip("; \n\r\t").strip()
    return cleaned


def _extract_update_value(sql_query: str) -> str:
    """Извлечение значения из UPDATE запроса (поддержка чисел, строк в одинарных и двойных кавычках)."""
    cleaned = sanitize_quest_query(sql_query)
    match = re.search(
        r"SET\s+[\w.]+\s*=\s*(?:'([^']*)'|\"([^\"]*)\"|([^\s;]+))",
        cleaned,
        re.IGNORECASE,
    )
    if match:
        val = (
            match.group(1)
            if match.group(1) is not None
            else (
                match.group(2)
                if match.group(2) is not None
                else (match.group(3) if match.group(3) is not None else "")
            )
        )
        return val.strip().strip("'\"")
    return ""


def _sanitize_expected_result(exp_res: Optional[dict]) -> Optional[dict]:
    """Удаляет служебные флаги проверки (например, order_required) перед отправкой на клиент."""
    if not isinstance(exp_res, dict):
        return None
    if "columns" in exp_res and "data" in exp_res:
        data = exp_res.get("data", [])
        return {
            "columns": list(exp_res.get("columns", [])),
            "data": data,
            "row_count": exp_res.get("row_count", len(data)),
        }
    if exp_res.get("query_type") == "UPDATE":
        return {
            "query_type": "UPDATE",
            "target_table": exp_res.get("target_table"),
            "target_column": exp_res.get("target_column"),
        }
    return None


def _rows_match_unordered(user_data: list, expected_data: list) -> bool:
    try:
        return sorted(user_data) == sorted(expected_data)
    except TypeError:
        return user_data == expected_data


def _build_select_mismatch_hint(
    user_result: dict, expected: dict, order_required: bool
) -> str:
    user_cols = user_result.get("columns", [])
    expected_cols = expected.get("columns", [])
    user_data = user_result.get("data", [])
    expected_data = expected.get("data", [])

    if expected_cols and len(user_cols) != len(expected_cols):
        return (
            f"Неверное количество столбцов: получено {len(user_cols)}, "
            f"ожидалось {len(expected_cols)}."
        )
    if len(user_data) != len(expected_data):
        return (
            f"Неверное количество строк: получено {len(user_data)}, "
            f"ожидалось {len(expected_data)}."
        )
    if order_required and _rows_match_unordered(user_data, expected_data):
        return "Данные верны, но нарушен порядок строк. Проверьте ORDER BY."
    return "Данные не совпадают с ожидаемым результатом. Проверьте условия WHERE и состав столбцов."


@router.get(
    "",
    summary="Получение списка всех квестов",
    response_model=QuestsListResponse,
)
async def get_all_quests(
    current_user: User = Depends(get_current_user),
    repo: QuestRepository = Depends(get_quest_repository),
):
    all_quests = QuestLoader.get_all_quests()

    completed_quests = await repo.get_user_completed_quests(current_user.user_id)
    progress_map = await repo.get_user_quests_progress(current_user.user_id)
    solved_counts = await repo.get_solved_counts_by_quest(current_user.user_id)

    quests_response = []
    for q in all_quests:
        qid = q["id"]
        quest_meta = QuestLoader.get_quest(qid)
        total_scenes = len(quest_meta.get("scenes", {}))
        is_completed = qid in completed_quests
        progress = progress_map.get(qid)
        is_started = progress is not None
        current_scene_id = progress.current_scene_id if progress is not None else None
        completed_scenes = int(solved_counts.get(qid, 0))
        if is_completed:
            percent_completed = 100
        elif total_scenes > 0:
            percent_completed = round(
                (min(completed_scenes, total_scenes) / total_scenes) * 100
            )
        else:
            percent_completed = 0

        quests_response.append({
            "id": qid,
            "title": q["title"],
            "description": q["description"],
            "is_completed": is_completed,
            "is_started": is_started,
            "current_scene_id": current_scene_id,
            "completed_scenes": completed_scenes,
            "total_scenes": total_scenes,
            "percent_completed": percent_completed,
        })

    return {"quests": quests_response}


@router.get(
    "/{quest_id}/progress",
    summary="Инициализация или продолжение квеста",
    response_model=QuestProgressResponse,
)
async def get_quest_progress(
    quest_id: str,
    current_user: User = Depends(get_current_user),
    repo: QuestRepository = Depends(get_quest_repository),
):
    try:
        scene_data = await repo.get_user_current_scene(current_user.user_id, quest_id)
    except HTTPException as e:
        if e.status_code == 404:
            await repo.start_quest(current_user.user_id, quest_id)
            scene_data = await repo.get_user_current_scene(
                current_user.user_id, quest_id
            )
        else:
            raise e

    quest_meta = QuestLoader.get_quest(quest_id)
    total_scenes = len(quest_meta.get("scenes", {}))
    history = await repo.get_history(current_user.user_id, quest_id)
    completed_scenes = len({h.scene_id for h in history})
    percent = (
        round((min(completed_scenes, total_scenes) / total_scenes) * 100)
        if total_scenes > 0
        else 0
    )

    return {
        "scene_id": scene_data["scene_id"],
        "legend": scene_data["legend"],
        "task": scene_data["task"],
        "has_clue": scene_data["has_clue"],
        "total_scenes": total_scenes,
        "completed_scenes": completed_scenes,
        "percent_completed": percent,
    }


@router.get(
    "/{quest_id}/scenes/{scene_id}/clue",
    summary="Получение бесплатной подсказки для текущей или решённой сцены квеста",
    response_model=QuestClueResponse,
)
async def get_quest_scene_clue(
    quest_id: str,
    scene_id: str,
    current_user: User = Depends(get_current_user),
    repo: QuestRepository = Depends(get_quest_repository),
):
    current_scene = await repo.get_user_current_scene(current_user.user_id, quest_id)
    if current_scene["scene_id"] != scene_id:
        already_solved = await repo.is_task_solved(
            current_user.user_id, quest_id, scene_id
        )
        if not already_solved:
            raise HTTPException(
                status_code=403, detail="Подсказка недоступна для этой сцены"
            )

    scene_data = QuestLoader.get_scene(quest_id, scene_id)
    clue = scene_data.get("clue")
    if not scene_data.get("has_clue") or not clue:
        raise HTTPException(
            status_code=404, detail="Подсказка для этой сцены не найдена"
        )

    return {"scene_id": scene_id, "clue": clue}


@router.get(
    "/{quest_id}/history",
    summary="Получение истории решений квеста",
    response_model=QuestHistoryResponse,
)
async def get_quest_history(
    quest_id: str,
    current_user: User = Depends(get_current_user),
    repo: QuestRepository = Depends(get_quest_repository),
):
    history = await repo.get_history(current_user.user_id, quest_id)
    result = []
    for h in history:
        try:
            scene_data = QuestLoader.get_scene(quest_id, h.scene_id)
        except HTTPException:
            scene_data = {}

        result.append({
            "scene_id": h.scene_id,
            "user_query": h.user_query,
            "created_at": h.created_at,
            "legend": scene_data.get("legend"),
            "task": scene_data.get("task"),
            "is_branching": bool(scene_data.get("is_branching", False)),
            "expected_result": _sanitize_expected_result(
                scene_data.get("expected_result")
            ),
        })
    return {"history": result}


@router.post(
    "/{quest_id}/run",
    summary="Выполнение SQL запроса в квесте",
    response_model=SQLResponse,
)
async def run_quest_sql(
    quest_id: str,
    request: QuestRunRequest,
    current_user: User = Depends(get_current_user),
    repo: QuestRepository = Depends(get_quest_repository),
):
    scene_data = await repo.get_user_current_scene(current_user.user_id, quest_id)
    if scene_data["scene_id"] != request.scene_id:
        raise HTTPException(status_code=400, detail="Неверная сцена для выполнения")

    try:
        exp_res = scene_data.get("expected_result") or {}
        is_update_scene = scene_data.get("is_branching") or (
            exp_res.get("query_type") == "UPDATE"
        )
        cleaned_query = sanitize_quest_query(request.sql_query)
        is_update_query = bool(re.match(r"^\s*UPDATE\b", cleaned_query, re.IGNORECASE))
        if is_update_scene and is_update_query:
            target_table = exp_res.get("target_table")
            return await sql_executor.simulate_update(
                cleaned_query,
                allowed_tables=[target_table] if target_table else None,
            )
        return await sql_executor.execute_sql(cleaned_query, allow_star=True)
    except HTTPException:
        raise
    except Exception:
        logger.exception("Unexpected error in run_quest_sql")
        raise HTTPException(
            status_code=500, detail="Внутренняя ошибка сервера"
        )


@router.post(
    "/{quest_id}/submit",
    summary="Отправка решения квеста на проверку",
    response_model=QuestSubmitResponse,
)
async def submit_quest_solution(
    quest_id: str,
    request: QuestSubmitRequest,
    current_user: User = Depends(get_current_user),
    repo: QuestRepository = Depends(get_quest_repository),
    db: AsyncSession = Depends(get_db),
    achievement_repo: AchievementRepository = Depends(get_achievement_repository),
):
    scene = await repo.get_user_current_scene(current_user.user_id, quest_id)
    scene_id = scene["scene_id"]
    if scene_id != request.scene_id:
        raise HTTPException(status_code=400, detail="Неверная сцена для отправки")

    already_solved = await repo.is_task_solved(current_user.user_id, quest_id, scene_id)

    cleaned_query = sanitize_quest_query(request.sql_query)
    user_answer_value = ""
    is_correct = False
    message: Optional[str] = None
    hint: Optional[str] = None
    execution_result: Optional[dict] = None
    expected_result_payload: Optional[dict] = None

    try:
        exp_res = scene.get("expected_result") or {}
        if scene.get("is_branching"):
            user_answer_value = _extract_update_value(cleaned_query)
            target_table = exp_res.get("target_table")
            if target_table:
                await sql_executor.simulate_update(
                    cleaned_query, allowed_tables=[target_table]
                )
            branches = scene.get("branches", {})
            is_correct = (
                user_answer_value in branches
                or str(user_answer_value) in [str(k) for k in branches.keys()]
            )
            if is_correct:
                message = "Выбор принят!"
            else:
                valid = ", ".join(str(k) for k in branches.keys())
                hint = (
                    f"Указано недопустимое значение ветки: {user_answer_value or 'не задано'}. "
                    f"Допустимые варианты: {valid}."
                )
        elif exp_res.get("query_type") == "UPDATE":
            user_answer_value = _extract_update_value(cleaned_query)
            target_table = exp_res.get("target_table")
            allowed_tables = [target_table] if target_table else None
            sim_res = await sql_executor.simulate_update(
                cleaned_query, allowed_tables=allowed_tables
            )
            affected_rows = (
                sim_res.get("affected_rows", 0)
                if isinstance(sim_res, dict)
                else (sim_res or 0)
            )

            if affected_rows > 0:
                is_correct = True

                target_column = exp_res.get("target_column")
                if target_column and target_column.lower() not in cleaned_query.lower():
                    is_correct = False
                    hint = f"Запрос должен изменять столбец {target_column}."

                if is_correct:
                    for i in range(1, 5):
                        req_col = exp_res.get(f"required_where_column_{i}")
                        if req_col and req_col.lower() not in cleaned_query.lower():
                            is_correct = False
                            hint = "Не задано обязательное условие фильтрации в WHERE."
                            break
                        req_val = exp_res.get(f"required_where_value_{i}")
                        if req_val and str(req_val).lower() not in cleaned_query.lower():
                            is_correct = False
                            hint = "Не задано обязательное условие фильтрации в WHERE."
                            break
                        req_cond = exp_res.get(f"required_where_condition_{i}")
                        if req_cond:
                            cond_tokens = req_cond.lower().split()
                            if not all(tok in cleaned_query.lower() for tok in cond_tokens):
                                is_correct = False
                                hint = "Не задано обязательное условие фильтрации в WHERE."
                                break

                if is_correct:
                    message = "Решение принято!"
            else:
                hint = "Затронуто 0 строк. Проверьте условие WHERE."
        else:
            if scene.get("expected_result"):
                user_result = await sql_executor.execute_sql(cleaned_query, allow_star=True)
                execution_result = {
                    "columns": list(user_result.get("columns", [])),
                    "data": user_result.get("data", []),
                    "row_count": user_result.get(
                        "row_count", len(user_result.get("data", []))
                    ),
                }
                expected = scene["expected_result"]
                user_data = execution_result["data"]
                expected_data = expected.get("data", [])
                order_required = bool(expected.get("order_required", False))
                if order_required:
                    is_correct = user_data == expected_data
                else:
                    is_correct = _rows_match_unordered(user_data, expected_data)

                if is_correct:
                    message = "Решение принято!"
                    expected_result_payload = _sanitize_expected_result(expected)
                else:
                    hint = _build_select_mismatch_hint(
                        execution_result, expected, order_required
                    )
            else:
                is_correct = True
                message = "Сцена пройдена!"
    except HTTPException as e:
        is_correct = False
        hint = str(e.detail)
    except Exception:
        logger.exception("Unexpected error evaluating quest submission")
        is_correct = False
        hint = "Ошибка выполнения SQL-запроса"

    is_quest_completed = False
    scoring_service = ScoringService(db)

    try:
        if is_correct:
            result = await repo.submit_answer(
                user_id=current_user.user_id,
                quest_id=quest_id,
                user_answer=user_answer_value,
                is_correct=is_correct,
            )
            if not already_solved:
                await repo.mark_task_solved(current_user.user_id, quest_id, scene_id, cleaned_query)
                await scoring_service.add_points(current_user.user_id, 100)
            is_quest_completed = result.get("status") == "completed"

            from src.models.user_event import UserEvent
            event = UserEvent(
                user_id=current_user.user_id,
                event_type="quest_task_solved",
                payload={"quest_id": quest_id, "scene_id": scene_id, "is_correct": True},
            )
            db.add(event)
        else:
            if not already_solved:
                await scoring_service.deduct_points(current_user.user_id, 10)
            from src.models.user_event import UserEvent
            event = UserEvent(
                user_id=current_user.user_id,
                event_type="quest_task_failed",
                payload={"quest_id": quest_id, "scene_id": scene_id, "is_correct": False},
            )
            db.add(event)

        await db.commit()
    except Exception:
        await db.rollback()
        logger.exception("Unexpected error in submit_quest_solution")
        raise HTTPException(status_code=500, detail="Внутренняя ошибка сервера")

    awarded_achievements = []
    if is_correct:
        try:
            awarded_achievements = await achievement_repo.evaluate(current_user.user_id)
        except Exception:
            logger.exception("Achievement evaluation failed")
            await db.rollback()
            awarded_achievements = []

    current_points: Optional[int] = getattr(current_user, "total_score", None)
    try:
        score_result = await db.execute(
            select(User.total_score).where(User.user_id == current_user.user_id)
        )
        fetched_score = score_result.scalar() if score_result is not None else None
        if inspect.iscoroutine(fetched_score):
            fetched_score.close()
        elif isinstance(fetched_score, int) and not isinstance(fetched_score, bool):
            current_points = fetched_score
    except Exception:
        logger.debug("Could not refresh current_points from db", exc_info=True)

    return {
        "is_correct": is_correct,
        "points": {
            "earned": 100 if is_correct and not already_solved else 0,
            "penalty": 10 if not is_correct and not already_solved else 0,
        },
        "is_quest_completed": is_quest_completed,
        "awarded_achievements": awarded_achievements,
        "message": message,
        "hint": hint,
        "execution_result": execution_result,
        "current_points": current_points,
        "expected_result": expected_result_payload,
    }


@router.post(
    "/{quest_id}/restart",
    summary="Повторное прохождение завершённого квеста",
)
async def restart_quest(
    quest_id: str,
    current_user: User = Depends(get_current_user),
    repo: QuestRepository = Depends(get_quest_repository),
):
    await repo.restart_quest(current_user.user_id, quest_id)
    return {"status": "ok"}
