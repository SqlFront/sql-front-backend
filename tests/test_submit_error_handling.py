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


if __name__ == "__main__":
    unittest.main()
