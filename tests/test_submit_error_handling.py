import unittest
from unittest.mock import AsyncMock, patch, MagicMock
from types import SimpleNamespace
from fastapi import HTTPException
from src.api.task import run_sql_query, submit_sql_query
from src.schemas.task import SQLRequest
from src.utils.sql_executor import SelectStarNotAllowedError


class TestSubmitSQLQueryErrorHandling(unittest.IsolatedAsyncioTestCase):
    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_invalid_sql_returns_not_correct_without_500(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        
        # Fake task
        mock_repo.get_task_info = AsyncMock(return_value=SimpleNamespace(
            task_global_id=1,
            expected_result={"data": [["some_data"]]}
        ))
        
        # When user submits a broken SQL, execute_sql throws HTTPException(400)
        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=HTTPException(status_code=400, detail="Ошибка синтаксиса: syntax error at or near 'SELEC'")
        )
        
        mock_repo.check_and_reward_task = AsyncMock(return_value={
            "was_solved_before": False,
            "points_earned": 0,
            "points_penalty": 10,
            "message": "Ответ неверный! Списано 10 баллов",
            "awarded_achievements": [],
            "current_points": 90,
        })
        
        current_user = SimpleNamespace(user_id=1, total_score=100)
        db_session = AsyncMock()
        
        result = await submit_sql_query(
            mission_id=0,
            task_id=1,
            request=SQLRequest(sql_query="SELEC * FROM table"),
            current_user=current_user,
            db=db_session,
        )
        
        self.assertFalse(result["is_correct"])
        self.assertEqual(result["hint"], "Ошибка синтаксиса: syntax error at or near 'SELEC'")
        self.assertEqual(result["points_penalty"], 10)
        mock_repo.check_and_reward_task.assert_awaited_once_with(
            user_id=1,
            mission_id=0,
            task_id=1,
            is_correct=False,
        )

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_select_star_rejected_without_penalty_or_attempt_recording(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.get_task_info = AsyncMock(return_value=SimpleNamespace(
            task_global_id=1,
            expected_result={"data": [["some_data"]]},
        ))
        mock_repo.check_and_reward_task = AsyncMock()
        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=SelectStarNotAllowedError(
                status_code=400,
                detail="Использование SELECT * запрещено при отправке решения (кнопка «Отправить»): перечислите столбцы явно. Баллы не списаны.",
            )
        )

        current_user = SimpleNamespace(user_id=1, total_score=100)
        db_session = AsyncMock()

        with self.assertRaises(HTTPException) as ctx:
            await submit_sql_query(
                mission_id=1,
                task_id=1,
                request=SQLRequest(sql_query="SELECT * FROM (VALUES (1)) AS t(x)"),
                current_user=current_user,
                db=db_session,
            )

        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("Баллы не списаны", ctx.exception.detail)
        mock_repo.check_and_reward_task.assert_not_awaited()
        mock_log_event.assert_not_awaited()

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_unexpected_exception_in_submit_is_sanitized(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.get_task_info = AsyncMock(return_value=SimpleNamespace(
            task_global_id=1,
            expected_result={"data": [["some_data"]]},
        ))
        mock_repo.check_and_reward_task = AsyncMock(return_value={
            "was_solved_before": False,
            "points_earned": 0,
            "points_penalty": 0,
            "message": "Ответ неверный!",
            "awarded_achievements": [],
            "current_points": 100,
        })
        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=RuntimeError("<class 'asyncpg.exceptions.InternalServerError'>: secret")
        )

        current_user = SimpleNamespace(user_id=1, total_score=100)
        db_session = AsyncMock()

        with self.assertLogs("api.task", level="ERROR"):
            result = await submit_sql_query(
                mission_id=1,
                task_id=1,
                request=SQLRequest(sql_query="SELECT 1"),
                current_user=current_user,
                db=db_session,
            )

        self.assertFalse(result["is_correct"])
        self.assertNotIn("asyncpg", result["hint"].lower())
        self.assertNotIn("<class", result["hint"].lower())
        self.assertNotIn("secret", result["hint"].lower())
        self.assertEqual(result["hint"], "Ошибка выполнения SQL-запроса")

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_run_sql_query_does_not_add_runtime_error_prefix_or_leak_500(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.get_task_info = AsyncMock(return_value=SimpleNamespace(
            task_global_id=1,
            tags=[],
            expected_result={"data": [["x"]]},
        ))
        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=HTTPException(status_code=400, detail="Команда EXPLAIN в тренажере не поддерживается")
        )

        current_user = SimpleNamespace(user_id=1, total_score=100)
        db_session = AsyncMock()

        with self.assertRaises(HTTPException) as ctx:
            await run_sql_query(
                mission_id=0,
                task_id=15,
                request=SQLRequest(sql_query="EXPLAIN SELECT 1"),
                current_user=current_user,
                db=db_session,
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertEqual(ctx.exception.detail, "Команда EXPLAIN в тренажере не поддерживается")

        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=RuntimeError("<class 'asyncpg.exceptions.PostgresError'>: db password")
        )
        with self.assertLogs("api.task", level="ERROR"):
            with self.assertRaises(HTTPException) as ctx500:
                await run_sql_query(
                    mission_id=0,
                    task_id=15,
                    request=SQLRequest(sql_query="SELECT 1"),
                    current_user=current_user,
                    db=db_session,
                )
        self.assertEqual(ctx500.exception.status_code, 500)
        self.assertEqual(ctx500.exception.detail, "Внутренняя ошибка сервера")
        self.assertNotIn("asyncpg", ctx500.exception.detail.lower())
        self.assertNotIn("db password", ctx500.exception.detail.lower())

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_sql_query_model_sets_is_status_on_status_only(
        self, mock_repo_class, mock_log_event
    ):
        from config import settings

        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        task = SimpleNamespace(
            task_global_id=301,
            tags=["ddl"],
            expected_result={
                "mode": "model",
                "database": "quest_sandbox",
                "setup": ["CREATE SCHEMA podpolye"],
            },
        )
        mock_repo.get_task_info = AsyncMock(return_value=task)
        user = SimpleNamespace(user_id=1, total_score=100)

        with patch.object(settings, "DDL_SANDBOX_BACKEND", "catalog_model"):
            single = await run_sql_query(
                3, 1, SQLRequest(sql_query="CREATE TABLE podpolye.t (id integer PRIMARY KEY)"),
                current_user=user, db=AsyncMock(),
            )
            self.assertTrue(single["is_status"])
            self.assertEqual(single["columns"], ["Статус операции"])

            multi = await run_sql_query(
                3, 1,
                SQLRequest(
                    sql_query=(
                        "CREATE TABLE podpolye.t1 (id integer PRIMARY KEY); "
                        "CREATE TABLE podpolye.t2 (id integer PRIMARY KEY);"
                    )
                ),
                current_user=user, db=AsyncMock(),
            )
            self.assertTrue(multi["is_status"])
            self.assertEqual(multi["row_count"], 2)

            sel = await run_sql_query(
                3, 1,
                SQLRequest(
                    sql_query="CREATE TABLE podpolye.t (id integer PRIMARY KEY); SELECT id FROM podpolye.t;"
                ),
                current_user=user, db=AsyncMock(),
            )
            self.assertFalse(sel.get("is_status", False))
            self.assertEqual(sel["columns"], ["id"])

        with (
            patch.object(settings, "DDL_SANDBOX_BACKEND", "pg_sandbox"),
            patch("src.api.task.pg_ddl_sandbox.run_ddl", new_callable=AsyncMock) as mock_run_ddl,
        ):
            mock_run_ddl.return_value = {
                "columns": ["Статус операции"],
                "data": [["Команда выполнена"]],
                "row_count": 1,
            }
            sb_res = await run_sql_query(
                3, 1, SQLRequest(sql_query="CREATE SCHEMA podpolye"),
                current_user=user, db=AsyncMock(),
            )
            self.assertTrue(sb_res["is_status"])

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_submit_sql_query_propagates_display_data_and_is_status(
        self, mock_repo_class, mock_log_event, mock_sql_executor
    ):
        from config import settings
        from src.schemas.task import TaskSubmissionResult

        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.check_and_reward_task = AsyncMock(
            return_value={
                "was_solved_before": False,
                "points_earned": 50,
                "points_penalty": 0,
                "message": "ok",
                "awarded_achievements": [],
                "current_points": 150,
            }
        )
        ach_repo = SimpleNamespace(evaluate=AsyncMock(return_value=[]))
        user = SimpleNamespace(user_id=1, total_score=100)

        # 1. Model submission sets is_status=True
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=302,
                correct_query=None,
                expected_result={
                    "mode": "model",
                    "setup": [],
                    "expect": [
                        {
                            "probe": "schema_exists",
                            "args": {"name": "podpolye"},
                            "value": True,
                            "title": "схема podpolye",
                        }
                    ],
                },
            )
        )
        with patch.object(settings, "DDL_SANDBOX_BACKEND", "catalog_model"):
            model_res = await submit_sql_query(
                3, 1, SQLRequest(sql_query="CREATE SCHEMA podpolye"),
                current_user=user, db=AsyncMock(), achievement_repo=ach_repo,
            )
        self.assertTrue(model_res["is_correct"])
        self.assertTrue(model_res["is_status"])
        self.assertIsNone(model_res["display_data"])
        TaskSubmissionResult.model_validate(model_res)

        # 2. DML submission propagates display_data and is_status=False
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=10,
                correct_query=None,
                expected_result={"columns": ["val"], "data": [[1.5]], "row_count": 1},
            )
        )
        mock_sql_executor.execute_sql = AsyncMock(
            return_value={
                "columns": ["val"],
                "data": [[1.5]],
                "display_data": [["1.50"]],
                "row_count": 1,
            }
        )
        dml_res = await submit_sql_query(
            0, 1, SQLRequest(sql_query="SELECT 1.50::numeric(10,2) AS val FROM soldier LIMIT 1"),
            current_user=user, db=AsyncMock(), achievement_repo=ach_repo,
        )
        self.assertTrue(dml_res["is_correct"])
        self.assertEqual(dml_res["display_data"], [["1.50"]])
        self.assertFalse(dml_res["is_status"])
        TaskSubmissionResult.model_validate(dml_res)


if __name__ == "__main__":
    unittest.main()
