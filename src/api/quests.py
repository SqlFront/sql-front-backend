import logging
import re

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.ext.asyncio import AsyncSession

from config import settings
from database import get_db
from src.api.dependencies import get_achievement_repository
from src.models.user import User
from src.repositories.achievement import AchievementRepository
from src.repositories.quest import QuestRepository
from src.schemas.quest import (
    QuestProgressResponse,
    QuestRunRequest,
    QuestSubmitRequest,
    QuestSubmitResponse,
    SQLResponse,
    QuestsListResponse,
)
from src.utils.auth import get_current_user
from src.utils.sql_executor import SQLExecutor
from src.utils.quest_loader import QuestLoader
from src.utils.scoring_service import ScoringService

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

    quests_response = []
    for q in all_quests:
        quests_response.append({
            "id": q["id"],
            "title": q["title"],
            "description": q["description"],
            "is_completed": q["id"] in completed_quests
        })

    return {"quests": quests_response}


@router.get(
    "/{quest_id}/progress",
    summary="Инициализация или продолжение квеста",
    response_model=dict,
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

    # Вычисление прогресса
    quest_meta = QuestLoader.get_quest(quest_id)
    total_scenes = len(quest_meta.get("scenes", {}))
    # В идеале нужно считать пройденные, но пока так:
    history = await repo.get_history(current_user.user_id, quest_id)
    percent = round((len(history) / total_scenes) * 100) if total_scenes > 0 else 0

    return {
        "scene_id": scene_data["scene_id"],
        "legend": scene_data["legend"],
        "task": scene_data["task"],
        "has_clue": scene_data["has_clue"],
        "total_scenes": total_scenes,
        "completed_scenes": len(history),
        "percent_completed": percent
    }


@router.get(
    "/{quest_id}/history",
    summary="Получение истории решений квеста",
)
async def get_quest_history(
    quest_id: str,
    current_user: User = Depends(get_current_user),
    repo: QuestRepository = Depends(get_quest_repository),
):
    history = await repo.get_history(current_user.user_id, quest_id)
    result = []
    for h in history:
        result.append({
            "scene_id": h.scene_id,
            "user_query": h.user_query,
            "created_at": h.created_at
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
    response_model=dict,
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
    
    already_solved = await repo.is_task_solved(current_user.user_id, quest_id, scene_id)

    cleaned_query = sanitize_quest_query(request.sql_query)
    user_answer_value = ""
    is_correct = False

    try:
        exp_res = scene.get("expected_result") or {}
        if scene.get("is_branching"):
            user_answer_value = _extract_update_value(cleaned_query)
            target_table = exp_res.get("target_table")
            if target_table:
                # Check safely via transaction rollback
                await sql_executor.simulate_update(
                    cleaned_query, allowed_tables=[target_table]
                )
            branches = scene.get("branches", {})
            is_correct = (
                user_answer_value in branches
                or str(user_answer_value) in [str(k) for k in branches.keys()]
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

                for i in range(1, 5):
                    req_col = exp_res.get(f"required_where_column_{i}")
                    if req_col and req_col.lower() not in cleaned_query.lower():
                        is_correct = False
                        break
                    req_val = exp_res.get(f"required_where_value_{i}")
                    if req_val and str(req_val).lower() not in cleaned_query.lower():
                        is_correct = False
                        break
                    req_cond = exp_res.get(f"required_where_condition_{i}")
                    if req_cond:
                        cond_tokens = req_cond.lower().split()
                        if not all(tok in cleaned_query.lower() for tok in cond_tokens):
                            is_correct = False
                            break
        else:
            if scene.get("expected_result"):
                user_result = await sql_executor.execute_sql(cleaned_query, allow_star=True)
                expected = scene["expected_result"]
                user_data = user_result.get("data", [])
                expected_data = expected.get("data", [])
                try:
                    is_correct = sorted(user_data) == sorted(expected_data)
                except TypeError:
                    is_correct = user_data == expected_data
            else:
                is_correct = True
    except (HTTPException, Exception):
        is_correct = False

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
            
            # Log event
            from src.models.user_event import UserEvent
            event = UserEvent(user_id=current_user.user_id, event_type="quest_task_solved", payload={"quest_id": quest_id, "scene_id": scene_id, "is_correct": True})
            db.add(event)
        else:
            if not already_solved:
                await scoring_service.deduct_points(current_user.user_id, 10)
            from src.models.user_event import UserEvent
            event = UserEvent(user_id=current_user.user_id, event_type="quest_task_failed", payload={"quest_id": quest_id, "scene_id": scene_id, "is_correct": False})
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

    return {
        "is_correct": is_correct,
        "points": {
            "earned": 100 if is_correct and not already_solved else 0,
            "penalty": 10 if not is_correct and not already_solved else 0,
        },
        "is_quest_completed": is_quest_completed,
        "awarded_achievements": awarded_achievements,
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
