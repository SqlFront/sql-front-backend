from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from config import settings
from database import get_db
from src.api.dependencies import get_achievement_repository, get_task_repository
from src.models.clue import PurchasedClue
from src.models.user import User
from src.repositories.achievement import AchievementRepository
from src.repositories.task import TaskRepository
from src.schemas.task import (
    GroupedTasksResponse,
    MissionsResponse,
    SQLRequest,
    SQLResponse,
    TaskClue,
    TaskExpectedResult,
    TasksCount,
    TaskSubmissionResult,
    TaskWithStatusResponse,
    DatabaseSchemaResponse,
)
from src.utils.schema_inspector import schema_inspector
from src.utils.analytics import log_user_event
from src.utils.auth import get_current_user
from src.utils.dml_checker import (
    check_dml_result,
    check_dml_submission,
    strip_dml_metadata,
)
from src.utils.pg_error_formatter import format_pg_error
from src.utils.sql_executor import (
    DriverCacheError,
    SQLExecutor,
    SelectStarNotAllowedError,
)
from src.utils import catalog_model, pg_ddl_sandbox
import logging
import re
from typing import Optional

logger = logging.getLogger("api.task")

router = APIRouter(prefix="/api/missions", tags=["Миссии и задачи"])
sql_executor = SQLExecutor(settings.GAME_DATABASE_URL)


async def _evaluate_achievements(
    achievement_repo: AchievementRepository, db: AsyncSession, user_id: int
) -> list:
    try:
        return await achievement_repo.evaluate(user_id)
    except Exception:
        logger.exception("Achievement evaluation failed")
        await db.rollback()
        return []


def _reveal_expected(task):
    """Скрывает реальный ожидаемый результат для модельных задач и внутренние метаданные DML."""
    payload = task.expected_result
    if isinstance(payload, dict):
        if payload.get("mode") == "model":
            checklist = [
                item["title"].strip()
                for item in payload.get("expect", [])
                if isinstance(item, dict)
                and isinstance(item.get("title"), str)
                and item["title"].strip()
            ]
            reveal_clean = re.sub(
                r"^\s*что\s+проверяется\s*:\s*",
                "",
                str(payload.get("reveal", "") or ""),
                flags=re.IGNORECASE,
            ).strip()
            if not checklist and reveal_clean:
                checklist = [
                    part.strip().rstrip(".").strip()
                    for part in reveal_clean.split(";")
                    if part.strip().rstrip(".").strip()
                ]
            return {
                "mode": "model",
                "checklist": checklist,
                "columns": ["Что проверяется:"],
                "data": [[item] for item in checklist] if checklist else [[reveal_clean]],
                "row_count": len(checklist) if checklist else 1,
            }
        elif payload.get("mode") in ("ddl", "plpgsql"):
            if "columns" in payload and "data" in payload:
                data = payload.get("data", [])
                return {
                    "columns": payload.get("columns", ["Результат"]),
                    "data": data,
                    "row_count": len(data),
                }
            if payload.get("reveal"):
                return {
                    "columns": ["Что проверяется:"],
                    "data": [[payload.get("reveal", "")]],
                    "row_count": 1,
                }
            test_cases = payload.get("test_cases") or []
            error_case = next(
                (c for c in test_cases if isinstance(c, dict) and c.get("expect_error")),
                None,
            )
            if payload.get("expect_error") or error_case is not None:
                sub = (
                    error_case.get("expected_error_substring")
                    if error_case
                    else payload.get("expected_error_substring")
                )
                msg = (
                    f"Исключение успешно перехвачено: {sub}"
                    if sub
                    else "Исключение успешно перехвачено: ..."
                )
                return {
                    "columns": ["Результат"],
                    "data": [[msg]],
                    "row_count": 1,
                }
            return {
                "columns": payload.get("columns", ["Результат"]),
                "data": payload.get("data", [["Успешная проверка DDL"]]),
                "row_count": len(payload.get("data", [1])),
            }
        return strip_dml_metadata(payload)
    return payload



@router.get(
    "/schema",
    summary="Динамическая схема базы данных (ER-диаграмма)",
    description="Возвращает актуальный граф таблиц, колонок и связей из системного каталога PostgreSQL для отображения в ER-диаграмме",
    response_model=DatabaseSchemaResponse,
)
async def get_database_schema(
    refresh: bool = False,
    mission_id: Optional[int] = None,
    task_id: Optional[int] = None,
    db: AsyncSession = Depends(get_db),
):
    try:
        if mission_id in (3, 4) and task_id is not None:
            task = await TaskRepository(db).get_task_info(mission_id, task_id)
            setup_statements = (
                list((task.expected_result or {}).get("setup") or [])
                if task and isinstance(task.expected_result, dict)
                else []
            )
            return await schema_inspector.get_schema(
                refresh=refresh,
                mission_id=mission_id,
                task_id=task_id,
                setup_statements=setup_statements,
            )
        return await schema_inspector.get_schema(
            refresh=refresh,
            mission_id=mission_id,
            task_id=task_id,
        )
    except Exception as e:
        logger.error(f"Error fetching database schema: {e}")
        raise HTTPException(status_code=500, detail="Не удалось получить схему базы данных")

@router.get(
    "/get_info",
    summary="Количество задач по категориям",
    tags=["Профиль"],
    response_model=TasksCount,
)
async def get_tasks_count(db: AsyncSession = Depends(get_db)):
    repo = TaskRepository(db)
    return await repo.get_tasks_count()


@router.get(
    "/{mission_id}/tasks/{task_id}",
    summary="Основная информация о задаче",
    response_model=TaskWithStatusResponse,
)
async def get_task_info(
    mission_id: int,
    task_id: int,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    repo = TaskRepository(db)
    task, is_solved, user_solution = await repo.get_task_info_with_status(
        mission_id, task_id, current_user.user_id
    )
    if not task:
        raise HTTPException(status_code=404, detail="Задача не найдена")
    purchased_clue1 = await repo.session.execute(
        select(PurchasedClue.clue_type).where(
            (PurchasedClue.user_id == current_user.user_id)
            & (PurchasedClue.task_global_id == task.task_global_id)
            & (PurchasedClue.clue_type == 1)
        )
    )
    purchased_clue2 = await repo.session.execute(
        select(PurchasedClue.clue_type).where(
            (PurchasedClue.user_id == current_user.user_id)
            & (PurchasedClue.task_global_id == task.task_global_id)
            & (PurchasedClue.clue_type == 2)
        )
    )
    has_clue1 = purchased_clue1.scalar_one_or_none()
    has_clue2 = purchased_clue2.scalar_one_or_none()

    prev_mission_id, prev_task_id = await repo.find_prev_task_data(mission_id, task_id)
    next_mission_id, next_task_id = await repo.find_next_task_data(mission_id, task_id)

    await log_user_event(
        session=db,
        user_id=current_user.user_id,
        event_type="task_started",
        task_id=task.task_global_id,
        payload={"mission_id": mission_id, "task_id": task_id},
    )

    difficulty = None
    if task.tags:
        for d in ["easy", "medium", "hard"]:
            if d in task.tags:
                difficulty = d
                break

    base_points = (
        settings.TASK_POINTS[mission_id]
        if 0 <= mission_id < len(settings.TASK_POINTS)
        else 0
    )
    clue_cost = 0 if (is_solved or bool(has_clue1)) else int(base_points * 0.1)
    expected_result_cost = (
        0 if (is_solved or bool(has_clue2)) else int(base_points * 0.2)
    )

    return {
        "task_id": task.task_id,
        "mission_id": task.mission_id,
        "title": task.title,
        "description": task.description,
        "is_solved": is_solved,
        "has_clue1": bool(has_clue1),
        "has_clue2": bool(has_clue2),
        "clue": task.clue if has_clue1 else None,
        "expected_result": _reveal_expected(task) if has_clue2 else None,
        "previous": {"mission_id": prev_mission_id, "task_id": prev_task_id},
        "next": {"mission_id": next_mission_id, "task_id": next_task_id},
        "difficulty": difficulty,
        "user_solution": user_solution,
        "clue_cost": clue_cost,
        "expected_result_cost": expected_result_cost,
    }


@router.post(
    "/{mission_id}/tasks/{task_id}/clue",
    summary="Купить текстовую подсказку",
    tags=["Подсказки"],
)
async def purchase_clue(
    mission_id: int,
    task_id: int,
    current_user: User = Depends(get_current_user),
    repo: TaskRepository = Depends(get_task_repository),
    db: AsyncSession = Depends(get_db),
):
    task = await repo.get_task_info(mission_id, task_id)
    if not task:
        raise HTTPException(status_code=404, detail="Задача на найдена")
    cost = int(settings.TASK_POINTS[mission_id] * 0.1)
    purchased_clue1 = await repo.session.execute(
        select(PurchasedClue.clue_type).where(
            (PurchasedClue.user_id == current_user.user_id)
            & (PurchasedClue.task_global_id == task.task_global_id)
            & (PurchasedClue.clue_type == 1)
        )
    )
    has_clue1 = purchased_clue1.scalar_one_or_none()
    if has_clue1:
        return {
            "points_spent": 0,
            "total_score": current_user.total_score,
            "clue": task.clue,
        }
    actual_cost, new_total = await repo.purchase_clue(
        user_id=current_user.user_id,
        task_global_id=task.task_global_id,
        clue_type=1,
        cost=cost,
    )
    await log_user_event(
        session=db,
        user_id=current_user.user_id,
        event_type="purchase_clue",
        task_id=task.task_global_id,
        payload={"mission_id": mission_id, "task_id": task_id, "clue_type": 1},
    )
    return {
        "points_spent": actual_cost,
        "total_score": new_total,
        "clue": task.clue,
    }


@router.post(
    "/{mission_id}/tasks/{task_id}/expected_result",
    summary="Купить ожидаемый результат",
    tags=["Подсказки"],
)
async def purchase_expected_result(
    mission_id: int,
    task_id: int,
    current_user: User = Depends(get_current_user),
    repo: TaskRepository = Depends(get_task_repository),
    db: AsyncSession = Depends(get_db),
):
    task = await repo.get_task_info(mission_id, task_id)
    if not task:
        raise HTTPException(status_code=404, detail="Задача на найдена")
    cost = int(settings.TASK_POINTS[mission_id] * 0.2)
    purchased_clue2 = await repo.session.execute(
        select(PurchasedClue.clue_type).where(
            (PurchasedClue.user_id == current_user.user_id)
            & (PurchasedClue.task_global_id == task.task_global_id)
            & (PurchasedClue.clue_type == 2)
        )
    )
    has_clue2 = purchased_clue2.scalar_one_or_none()
    if has_clue2:
        return {
            "points_spent": 0,
            "total_score": current_user.total_score,
            "expected_result": _reveal_expected(task),
        }
    actual_cost, new_total = await repo.purchase_clue(
        user_id=current_user.user_id,
        task_global_id=task.task_global_id,
        clue_type=2,
        cost=cost,
    )
    await log_user_event(
        session=db,
        user_id=current_user.user_id,
        event_type="purchase_clue",
        task_id=task.task_global_id,
        payload={"mission_id": mission_id, "task_id": task_id, "clue_type": 2},
    )
    return {
        "points_spent": actual_cost,
        "total_score": new_total,
        "expected_result": _reveal_expected(task),
    }


@router.post(
    "/{mission_id}/tasks/{task_id}/run",
    summary="Выполнение SQL",
    response_model=SQLResponse,
)
async def run_sql_query(
    mission_id: int,
    task_id: int,
    request: SQLRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    repo = TaskRepository(db)
    task = await repo.get_task_info(mission_id, task_id)
    if not task:
        raise HTTPException(status_code=404, detail="Задача не найдена")

    try:
        await log_user_event(
            session=db,
            user_id=current_user.user_id,
            event_type="task_attempt",
            task_id=task.task_global_id,
            payload={"mission_id": mission_id, "task_id": task_id},
        )
        sql_query = (request.sql_query or "").strip()
        if not sql_query:
            raise HTTPException(status_code=400, detail="Пустой запрос")

        exp_res = task.expected_result or {}
        tags = task.tags or []
        is_ddl = (
            mission_id == 3
            or exp_res.get("mode") in ("model", "ddl", "plpgsql")
            or "ddl" in tags
        )

        if is_ddl:
            for pat in (r"\bdrop\s+database\b", r"\balter\s+system\b"):
                if re.search(pat, sql_query, re.IGNORECASE):
                    raise HTTPException(
                        status_code=400,
                        detail="Запрещенная системная операция (DROP DATABASE / ALTER SYSTEM запрещены)",
                    )

            if exp_res.get("mode") == "model":
                if settings.DDL_SANDBOX_BACKEND == "pg_sandbox":
                    try:
                        res = await pg_ddl_sandbox.run_ddl(sql_query, exp_res)
                        if (
                            isinstance(res, dict)
                            and res.get("columns") == ["Статус операции"]
                            and "is_status" not in res
                        ):
                            res = {**res, "is_status": True}
                        return res
                    except pg_ddl_sandbox.SandboxUnavailableError as exc:
                        logger.warning(
                            "PG DDL sandbox unavailable, falling back to catalog_model: %s",
                            exc,
                        )
                model = catalog_model.Model(
                    exp_res.get("database", "quest_sandbox"),
                    allow_dml_inspection=True,
                )
                try:
                    for stmt in exp_res.get("setup", []):
                        model.execute(stmt)
                    stmts = catalog_model.split_statements(sql_query)
                    if not stmts:
                        raise HTTPException(status_code=400, detail="Пустой запрос")
                    executed_tags = []
                    last_select_result = None
                    last_was_select = False
                    for stmt in stmts:
                        model.last_select_result = None
                        model.last_tag = ""
                        model.execute_one(stmt)
                        last_was_select = model.last_select_result is not None
                        if last_was_select:
                            last_select_result = model.last_select_result
                        executed_tags.append(
                            model.last_tag or SQLExecutor._extract_operation_type(stmt)
                        )
                except catalog_model.ModelError as exc:
                    raise HTTPException(
                        status_code=400, detail=f"Ошибка выполнения: {str(exc)}"
                    )
                if last_was_select and last_select_result is not None:
                    return last_select_result
                if len(executed_tags) == 1:
                    return {
                        "columns": ["Статус операции"],
                        "data": [
                            [
                                f"Команда успешно выполнена: {executed_tags[0]} (симуляция завершена успешно)"
                            ]
                        ],
                        "row_count": 1,
                        "is_status": True,
                    }
                return {
                    "columns": ["Статус операции"],
                    "data": [
                        [f"Команда {idx} выполнена: {tag} (симуляция завершена успешно)"]
                        for idx, tag in enumerate(executed_tags, 1)
                    ],
                    "row_count": len(executed_tags),
                    "is_status": True,
                }
            elif exp_res.get("mode") in ("ddl", "plpgsql"):
                test_cases = exp_res.get("test_cases")
                test_query = exp_res.get("test_query", "")
                expect_error = exp_res.get("expect_error", False)
                if test_cases or test_query:
                    return await sql_executor.simulate_ddl(
                        sql_query,
                        test_query,
                        expect_error=expect_error,
                        test_cases=test_cases,
                        preview_user_queries=True,
                    )
                return await sql_executor.execute_sql(
                    sql_query, allow_ddl_simulation=True
                )
            else:
                return await sql_executor.execute_sql(
                    sql_query, allow_ddl_simulation=True
                )

        return await sql_executor.execute_sql(request.sql_query, allow_star=True)
    except HTTPException:
        raise
    except Exception:
        logger.exception("Unexpected error in run_sql_query")
        raise HTTPException(status_code=500, detail="Внутренняя ошибка сервера")


@router.post(
    "/{mission_id}/tasks/{task_id}/submit",
    summary="Проверка ответа",
    response_model=TaskSubmissionResult,
)
async def submit_sql_query(
    mission_id: int,
    task_id: int,
    request: SQLRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
    achievement_repo: AchievementRepository = Depends(get_achievement_repository),
):
    repo = TaskRepository(db)
    task = await repo.get_task_info(mission_id, task_id)
    if not task:
        raise HTTPException(status_code=404, detail="Задача не найдена")

    expected_result = task.expected_result
    if not expected_result:
        raise HTTPException(
            status_code=404, detail="Для этой задачи еще не добавлен ответ"
        )

    hint = ""
    user_result = {}
    try:
        if expected_result.get("mode") == "model":
            if settings.DDL_SANDBOX_BACKEND == "pg_sandbox":
                try:
                    is_correct, hint = await pg_ddl_sandbox.verify_ddl(
                        request.sql_query,
                        expected_result,
                        correct_query=getattr(task, "correct_query", None),
                    )
                except pg_ddl_sandbox.SandboxUnavailableError as exc:
                    logger.warning(
                        "PG DDL sandbox unavailable, falling back to catalog_model: %s",
                        exc,
                    )
                    is_correct, hint = catalog_model.verify(
                        request.sql_query, expected_result
                    )
            else:
                is_correct, hint = catalog_model.verify(
                    request.sql_query, expected_result
                )
            user_result = {
                "columns": ["Статус операции"],
                "data": [[hint if hint else "Решение успешно проверено"]],
                "row_count": 1,
                "is_status": True,
            }
        elif expected_result.get("mode") in ("ddl", "plpgsql"):
            test_cases = expected_result.get("test_cases")
            test_query = expected_result.get("test_query", "")
            expect_error = expected_result.get("expect_error", False)
            if test_cases:
                user_result = await sql_executor.simulate_ddl(
                    request.sql_query,
                    test_query,
                    expect_error=expect_error,
                    test_cases=test_cases,
                    preview_user_queries=False,
                )
                is_correct = bool(user_result.get("all_cases_passed", False))
                if is_correct and user_result.get("error_caught"):
                    hint = "Триггер успешно заблокировал некорректную операцию"
                elif not is_correct:
                    hint = "Решение не прошло проверку всех тестовых сценариев"
            else:
                user_result = await sql_executor.simulate_ddl(
                    request.sql_query, test_query, expect_error=expect_error
                )
                if expect_error:
                    is_correct = user_result.get("error_caught", False)
                    hint = "Триггер успешно заблокировал некорректную операцию" if is_correct else "Операция не была заблокирована триггером"
                else:
                    user_data = user_result.get("data", [])
                    expected_data = expected_result.get("data", [])
                    try:
                        is_correct = sorted(user_data) == sorted(expected_data)
                    except TypeError:
                        is_correct = user_data == expected_data
        else:
            user_result = await sql_executor.execute_sql(request.sql_query)
            check = check_dml_submission(
                sql_query=request.sql_query,
                user_result=user_result,
                expected_result=expected_result,
            )
            is_correct = check.is_correct
            hint = check.hint
            correct_query = getattr(task, "correct_query", None)
            if (
                is_correct
                and isinstance(correct_query, str)
                and correct_query.strip()
                and await sql_executor.has_schema("game_hidden")
            ):
                try:
                    hidden_expected = await sql_executor.execute_reference_sql(
                        correct_query, schema="game_hidden"
                    )
                except Exception:
                    logger.exception(
                        "Reference query execution failed on game_hidden for task %s.%s",
                        mission_id,
                        task_id,
                    )
                    hidden_expected = None

                if hidden_expected is not None:
                    hidden_check_spec = {
                        key: value
                        for key, value in expected_result.items()
                        if key not in ("columns", "data", "row_count", "tie_group_sizes")
                    }
                    hidden_check_spec.update(
                        {
                            "columns": hidden_expected.get("columns", []),
                            "data": hidden_expected.get("data", []),
                            "row_count": hidden_expected.get("row_count", 0),
                        }
                    )
                    try:
                        hidden_user = await sql_executor.execute_sql(
                            request.sql_query, schema="game_hidden"
                        )
                    except SelectStarNotAllowedError:
                        raise
                    except HTTPException as hidden_exc:
                        logger.warning(
                            "User query failed on game_hidden for task %s.%s: %s",
                            mission_id,
                            task_id,
                            hidden_exc.detail,
                        )
                        is_correct = False
                        hint = (
                            "Запрос не прошёл проверку на скрытом наборе данных "
                            "(проверьте граничные случаи, NULL и деление на ноль)"
                        )
                    except Exception:
                        logger.exception(
                            "Unexpected error executing user query on game_hidden for task %s.%s",
                            mission_id,
                            task_id,
                        )
                        is_correct = False
                        hint = (
                            "Запрос не прошёл проверку на скрытом наборе данных "
                            "(проверьте граничные случаи, NULL и деление на ноль)"
                        )
                    else:
                        hidden_check = check_dml_result(
                            user_result=hidden_user,
                            expected_result=hidden_check_spec,
                            hide_expected_values=True,
                        )
                        if not hidden_check.is_correct:
                            is_correct = False
                            hint = hidden_check.hint
    except SelectStarNotAllowedError:
        raise
    except DriverCacheError:
        raise
    except HTTPException as e:
        is_correct = False
        hint = str(e.detail)
    except Exception as e:
        logger.exception("Unexpected error during submit_sql_query execution")
        is_correct = False
        hint = format_pg_error(e, logger=logger)
    try:
        if is_correct:
            result = await repo.check_and_reward_task(
                user_id=current_user.user_id,
                mission_id=mission_id,
                task_id=task_id,
                is_correct=is_correct,
                user_query=request.sql_query,
            )
        else:
            result = await repo.check_and_reward_task(
                user_id=current_user.user_id,
                mission_id=mission_id,
                task_id=task_id,
                is_correct=is_correct,
            )
        await log_user_event(
            session=db,
            user_id=current_user.user_id,
            event_type="task_submitted",
            task_id=task.task_global_id,
            payload={
                "mission_id": mission_id,
                "task_id": task_id,
                "is_correct": is_correct,
            },
        )
        if is_correct:
            result["awarded_achievements"] = await _evaluate_achievements(
                achievement_repo, db, current_user.user_id
            )
        return {
            **result, 
            "is_correct": is_correct,
            "columns": user_result.get("columns", []),
            "data": user_result.get("data", []),
            "display_data": user_result.get("display_data"),
            "is_status": bool(user_result.get("is_status", False)),
            "hint": hint,
        }

    except IndexError:
        raise HTTPException(
            status_code=400,
            detail="Некорректный mission_id: отсутствует в TASK_POINTS (config.py)",
        )


@router.get("/", summary="Задачи со статусом решения", response_model=MissionsResponse)
async def get_tasks_grouped(
    current_user: User = Depends(get_current_user),
    repo: TaskRepository = Depends(get_task_repository),
):
    grouped_tasks = await repo.get_tasks_grouped_by_mission(current_user.user_id)
    return {"missions": grouped_tasks}
