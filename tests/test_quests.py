import asyncio
import json
import os
import re
import unittest
from pathlib import Path
from unittest.mock import AsyncMock, MagicMock, patch
from types import SimpleNamespace
import asyncpg
from fastapi import HTTPException

from config import settings
from src.api.quests import (
    sanitize_quest_query,
    _extract_update_value,
    get_all_quests,
    get_quest_history,
    get_quest_progress,
    run_quest_sql,
    submit_quest_solution,
)
from src.schemas.quest import QuestRunRequest, QuestSubmitRequest
from src.utils.sql_executor import SQLExecutor


def achievement_repo_mock():
    repo = MagicMock()
    repo.evaluate = AsyncMock(return_value=[])
    return repo


class TestSanitizeQuestQuery(unittest.TestCase):
    def test_semicolon_at_end(self):
        self.assertEqual(sanitize_quest_query("SELECT id FROM map;"), "SELECT id FROM map")

    def test_semicolon_with_trailing_spaces(self):
        self.assertEqual(sanitize_quest_query("SELECT id FROM map ; "), "SELECT id FROM map")

    def test_semicolon_with_newlines_and_tabs(self):
        self.assertEqual(sanitize_quest_query("SELECT id FROM map ;\n\r\t"), "SELECT id FROM map")

    def test_multiple_semicolons_and_spaces(self):
        self.assertEqual(sanitize_quest_query("SELECT id FROM map ; ; ; "), "SELECT id FROM map")

    def test_update_with_semicolon(self):
        self.assertEqual(sanitize_quest_query("UPDATE decision SET result = 1;"), "UPDATE decision SET result = 1")

    def test_update_with_semicolon_and_spaces(self):
        self.assertEqual(sanitize_quest_query("UPDATE decision SET result = 1 ;  \n"), "UPDATE decision SET result = 1")

    def test_semicolon_inside_string_literal_preserved(self):
        self.assertEqual(
            sanitize_quest_query("SELECT * FROM map WHERE status = 'semi;colon'; "),
            "SELECT * FROM map WHERE status = 'semi;colon'",
        )

    def test_empty_or_none(self):
        self.assertEqual(sanitize_quest_query(""), "")
        self.assertEqual(sanitize_quest_query(None), "")
        self.assertEqual(sanitize_quest_query("   \n\t; ; "), "")


class TestExtractUpdateValue(unittest.TestCase):
    def test_integer_value(self):
        self.assertEqual(_extract_update_value("UPDATE decision SET result = 1;"), "1")

    def test_integer_value_trailing_spaces(self):
        self.assertEqual(_extract_update_value("UPDATE decision SET result = 1 ; "), "1")

    def test_single_quoted_string(self):
        self.assertEqual(_extract_update_value("UPDATE decision SET result = '1';"), "1")

    def test_single_quoted_string_with_spaces(self):
        self.assertEqual(_extract_update_value("UPDATE decision SET result = '1' ; "), "1")

    def test_double_quoted_string(self):
        self.assertEqual(_extract_update_value('UPDATE decision SET result = "1";'), "1")

    def test_double_quoted_with_spaces(self):
        self.assertEqual(_extract_update_value('UPDATE decision SET result = "2" ; '), "2")

    def test_two_digit_number(self):
        self.assertEqual(_extract_update_value("UPDATE decision_factory SET result = 10;"), "10")

    def test_with_where_clause(self):
        self.assertEqual(_extract_update_value("UPDATE decision SET result = 2 WHERE 1=1;"), "2")

    def test_string_with_where_clause(self):
        self.assertEqual(
            _extract_update_value("UPDATE items SET assigned_to = 'Sasha' WHERE weight <= 2;"),
            "Sasha",
        )

    def test_string_with_double_quotes_and_where(self):
        self.assertEqual(
            _extract_update_value('UPDATE items SET assigned_to = "Grisha" WHERE weight > 2;'),
            "Grisha",
        )

    def test_non_update_returns_empty(self):
        self.assertEqual(_extract_update_value("SELECT * FROM map;"), "")


class TestSQLExecutorSanitize(unittest.TestCase):
    def test_clean_query_static_method(self):
        self.assertEqual(SQLExecutor._clean_query("SELECT 1 ; "), "SELECT 1")
        self.assertEqual(SQLExecutor._clean_query("SELECT 1;\n"), "SELECT 1")
        self.assertEqual(SQLExecutor._clean_query(""), "")
        self.assertEqual(SQLExecutor._clean_query(None), "")


class TestQuestEndpoints(unittest.IsolatedAsyncioTestCase):
    @patch("src.api.quests.sql_executor")
    async def test_run_quest_sql_sanitizes_query(self, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_1",
            "is_branching": False,
        })
        mock_sql_executor.execute_sql = AsyncMock(return_value={"columns": ["id"], "data": [[1]], "row_count": 1})

        user = SimpleNamespace(user_id=1)
        req = QuestRunRequest(scene_id="chapter_1", sql_query="SELECT id FROM map ; \n")

        res = await run_quest_sql("hope", req, user, mock_repo)
        self.assertEqual(res["row_count"], 1)
        mock_sql_executor.execute_sql.assert_awaited_once_with("SELECT id FROM map", allow_star=True)

    @patch("src.api.quests.sql_executor")
    async def test_run_quest_sql_branching_scene_simulates_update(self, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_4",
            "is_branching": True,
            "expected_result": {
                "query_type": "UPDATE",
                "target_table": "decision",
                "target_column": "result",
            },
        })
        mock_sql_executor.simulate_update = AsyncMock(return_value={
            "columns": ["Статус операции", "Затронуто строк"],
            "data": [["Симуляция UPDATE успешно выполнена", 1]],
            "row_count": 1,
            "affected_rows": 1,
        })

        user = SimpleNamespace(user_id=1)
        req = QuestRunRequest(scene_id="chapter_4", sql_query="UPDATE decision SET result = 1;")

        res = await run_quest_sql("hope", req, user, mock_repo)
        self.assertEqual(res["row_count"], 1)
        self.assertEqual(res["columns"], ["Статус операции", "Затронуто строк"])
        self.assertEqual(res["data"], [["Симуляция UPDATE успешно выполнена", 1]])
        mock_sql_executor.simulate_update.assert_awaited_once_with(
            "UPDATE decision SET result = 1", allowed_tables=["decision"]
        )

    @patch("src.api.quests.sql_executor")
    async def test_run_quest_sql_branching_scene_select_executes_select(self, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_4",
            "is_branching": True,
            "expected_result": {
                "query_type": "UPDATE",
                "target_table": "decision",
                "target_column": "result",
            },
        })
        mock_sql_executor.execute_sql = AsyncMock(return_value={
            "columns": ["result"],
            "data": [[0]],
            "row_count": 1,
        })
        mock_sql_executor.simulate_update = AsyncMock()

        user = SimpleNamespace(user_id=1)
        req = QuestRunRequest(scene_id="chapter_4", sql_query="SELECT * FROM decision;")

        res = await run_quest_sql("hope", req, user, mock_repo)
        self.assertEqual(res["columns"], ["result"])
        self.assertEqual(res["data"], [[0]])
        mock_sql_executor.execute_sql.assert_awaited_once_with("SELECT * FROM decision", allow_star=True)
        mock_sql_executor.simulate_update.assert_not_awaited()

    @patch("src.api.quests.sql_executor")
    async def test_run_quest_sql_items_update_simulates_update(self, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_5_1_20_1",
            "is_branching": False,
            "expected_result": {
                "query_type": "UPDATE",
                "target_table": "items",
                "target_column": "assigned_to",
            },
        })
        mock_sql_executor.simulate_update = AsyncMock(return_value={
            "columns": ["Статус операции", "Затронуто строк"],
            "data": [["Симуляция UPDATE успешно выполнена", 2]],
            "row_count": 1,
            "affected_rows": 2,
        })

        user = SimpleNamespace(user_id=1)
        query = "UPDATE items SET assigned_to = 'Sasha' WHERE weight <= 2; UPDATE items SET assigned_to = 'Grisha' WHERE weight > 2;"
        req = QuestRunRequest(scene_id="chapter_5_1_20_1", sql_query=query)

        res = await run_quest_sql("hope", req, user, mock_repo)
        self.assertEqual(res["row_count"], 1)
        self.assertEqual(res["columns"], ["Статус операции", "Затронуто строк"])
        mock_sql_executor.simulate_update.assert_awaited_once_with(
            "UPDATE items SET assigned_to = 'Sasha' WHERE weight <= 2; UPDATE items SET assigned_to = 'Grisha' WHERE weight > 2",
            allowed_tables=["items"],
        )

    @patch("src.api.quests.sql_executor")
    async def test_run_quest_sql_track_segments_update_simulates_update(self, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_5_2_2",
            "is_branching": False,
            "expected_result": {
                "query_type": "UPDATE",
                "target_table": "track_segments",
                "target_column": "status",
                "required_where_column_1": "bridge",
                "required_where_value_1": "NorthBridge",
                "required_where_column_2": "km_marker",
                "required_where_condition_2": "BETWEEN 120 AND 122",
            },
        })
        mock_sql_executor.simulate_update = AsyncMock(return_value={
            "columns": ["Статус операции", "Затронуто строк"],
            "data": [["Симуляция UPDATE успешно выполнена", 3]],
            "row_count": 1,
            "affected_rows": 3,
        })

        user = SimpleNamespace(user_id=1)
        query = "UPDATE track_segments SET status = 'damaged' WHERE bridge = 'NorthBridge' AND km_marker BETWEEN 120 AND 122;"
        req = QuestRunRequest(scene_id="chapter_5_2_2", sql_query=query)

        res = await run_quest_sql("hope", req, user, mock_repo)
        self.assertEqual(res["row_count"], 1)
        mock_sql_executor.simulate_update.assert_awaited_once_with(
            "UPDATE track_segments SET status = 'damaged' WHERE bridge = 'NorthBridge' AND km_marker BETWEEN 120 AND 122",
            allowed_tables=["track_segments"],
        )

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_select_star_allowed(self, mock_scoring_cls, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_1",
            "is_branching": False,
            "expected_result": {
                "columns": ["id"],
                "data": [[1]],
            },
        })
        mock_repo.submit_answer = AsyncMock(return_value={"status": "success"})
        mock_repo.mark_task_solved = AsyncMock()

        mock_scoring = MagicMock()
        mock_scoring.add_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        mock_sql_executor.execute_sql = AsyncMock(return_value={
            "columns": ["id"],
            "data": [[1]],
            "row_count": 1,
        })

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        req = QuestSubmitRequest(scene_id="chapter_1", sql_query="SELECT * FROM map WHERE id = 1 ; ")

        res = await submit_quest_solution("hope", req, user, mock_repo, db_mock, achievement_repo_mock())
        self.assertTrue(res["is_correct"])
        mock_sql_executor.execute_sql.assert_awaited_once_with(
            "SELECT * FROM map WHERE id = 1", allow_star=True
        )

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_branching_with_semicolon(self, mock_scoring_cls, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_4",
            "is_branching": True,
            "branches": {
                "1": "chapter_5_1",
                "2": "chapter_5_2_1",
            },
            "expected_result": {
                "query_type": "UPDATE",
                "target_table": "decision",
                "target_column": "result",
            },
        })
        mock_repo.submit_answer = AsyncMock(return_value={"status": "success"})
        mock_repo.mark_task_solved = AsyncMock()

        mock_scoring = MagicMock()
        mock_scoring.add_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        mock_sql_executor.simulate_update = AsyncMock(return_value={
            "columns": ["Статус операции", "Затронуто строк"],
            "data": [["Симуляция UPDATE успешно выполнена", 1]],
            "row_count": 1,
            "affected_rows": 1,
        })

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        req = QuestSubmitRequest(scene_id="chapter_4", sql_query="UPDATE decision SET result = 1 ;  ")

        res = await submit_quest_solution("hope", req, user, mock_repo, db_mock, achievement_repo_mock())
        self.assertTrue(res["is_correct"])
        mock_sql_executor.simulate_update.assert_awaited_once_with(
            "UPDATE decision SET result = 1", allowed_tables=["decision"]
        )
        mock_repo.submit_answer.assert_awaited_once_with(
            user_id=1,
            quest_id="hope",
            user_answer="1",
            is_correct=True,
        )

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_items_update_success(self, mock_scoring_cls, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_5_1_20_1",
            "is_branching": False,
            "expected_result": {
                "query_type": "UPDATE",
                "target_table": "items",
                "target_column": "assigned_to",
            },
        })
        mock_repo.submit_answer = AsyncMock(return_value={"status": "success"})
        mock_repo.mark_task_solved = AsyncMock()

        mock_scoring = MagicMock()
        mock_scoring.add_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        mock_sql_executor.simulate_update = AsyncMock(return_value={
            "columns": ["Статус операции", "Затронуто строк"],
            "data": [["Симуляция UPDATE успешно выполнена", 2]],
            "row_count": 1,
            "affected_rows": 2,
        })

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        query = "UPDATE items SET assigned_to = 'Sasha' WHERE weight <= 2; UPDATE items SET assigned_to = 'Grisha' WHERE weight > 2;"
        req = QuestSubmitRequest(scene_id="chapter_5_1_20_1", sql_query=query)

        res = await submit_quest_solution("hope", req, user, mock_repo, db_mock, achievement_repo_mock())
        self.assertTrue(res["is_correct"])
        self.assertEqual(res["points"]["earned"], 100)
        mock_sql_executor.simulate_update.assert_awaited_once_with(
            "UPDATE items SET assigned_to = 'Sasha' WHERE weight <= 2; UPDATE items SET assigned_to = 'Grisha' WHERE weight > 2",
            allowed_tables=["items"],
        )
        mock_repo.submit_answer.assert_awaited_once()
        mock_repo.mark_task_solved.assert_awaited_once()

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_items_update_zero_affected(self, mock_scoring_cls, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_5_1_20_1",
            "is_branching": False,
            "expected_result": {
                "query_type": "UPDATE",
                "target_table": "items",
                "target_column": "assigned_to",
            },
        })

        mock_scoring = MagicMock()
        mock_scoring.deduct_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        # 0 affected rows
        mock_sql_executor.simulate_update = AsyncMock(return_value={
            "columns": ["Статус операции", "Затронуто строк"],
            "data": [["Симуляция UPDATE успешно выполнена", 0]],
            "row_count": 1,
            "affected_rows": 0,
        })

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        query = "UPDATE items SET assigned_to = 'Sasha' WHERE 1 = 0;"
        req = QuestSubmitRequest(scene_id="chapter_5_1_20_1", sql_query=query)

        res = await submit_quest_solution("hope", req, user, mock_repo, db_mock, achievement_repo_mock())
        self.assertFalse(res["is_correct"])
        self.assertEqual(res["points"]["penalty"], 10)

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_track_segments_update_success(self, mock_scoring_cls, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_5_2_2",
            "is_branching": False,
            "expected_result": {
                "query_type": "UPDATE",
                "target_table": "track_segments",
                "target_column": "status",
                "required_where_column_1": "bridge",
                "required_where_value_1": "NorthBridge",
                "required_where_column_2": "km_marker",
                "required_where_condition_2": "BETWEEN 120 AND 122",
            },
        })
        mock_repo.submit_answer = AsyncMock(return_value={"status": "success"})
        mock_repo.mark_task_solved = AsyncMock()

        mock_scoring = MagicMock()
        mock_scoring.add_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        mock_sql_executor.simulate_update = AsyncMock(return_value={
            "columns": ["Статус операции", "Затронуто строк"],
            "data": [["Симуляция UPDATE успешно выполнена", 3]],
            "row_count": 1,
            "affected_rows": 3,
        })

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        query = "UPDATE track_segments SET status = 'damaged' WHERE bridge = 'NorthBridge' AND km_marker BETWEEN 120 AND 122;"
        req = QuestSubmitRequest(scene_id="chapter_5_2_2", sql_query=query)

        res = await submit_quest_solution("hope", req, user, mock_repo, db_mock, achievement_repo_mock())
        self.assertTrue(res["is_correct"])
        self.assertEqual(res["points"]["earned"], 100)
        mock_sql_executor.simulate_update.assert_awaited_once_with(
            "UPDATE track_segments SET status = 'damaged' WHERE bridge = 'NorthBridge' AND km_marker BETWEEN 120 AND 122",
            allowed_tables=["track_segments"],
        )
        mock_repo.submit_answer.assert_awaited_once()
        mock_repo.mark_task_solved.assert_awaited_once()

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_track_segments_update_missing_where(self, mock_scoring_cls, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_5_2_2",
            "is_branching": False,
            "expected_result": {
                "query_type": "UPDATE",
                "target_table": "track_segments",
                "target_column": "status",
                "required_where_column_1": "bridge",
                "required_where_value_1": "NorthBridge",
                "required_where_column_2": "km_marker",
                "required_where_condition_2": "BETWEEN 120 AND 122",
            },
        })

        mock_scoring = MagicMock()
        mock_scoring.deduct_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        mock_sql_executor.simulate_update = AsyncMock(return_value={
            "columns": ["Статус операции", "Затронуто строк"],
            "data": [["Симуляция UPDATE успешно выполнена", 3]],
            "row_count": 1,
            "affected_rows": 3,
        })

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        query = "UPDATE track_segments SET status = 'damaged' WHERE km_marker BETWEEN 120 AND 122;"
        req = QuestSubmitRequest(scene_id="chapter_5_2_2", sql_query=query)

        res = await submit_quest_solution("hope", req, user, mock_repo, db_mock, achievement_repo_mock())
        self.assertFalse(res["is_correct"])
        self.assertEqual(res["points"]["penalty"], 10)
        mock_scoring.deduct_points.assert_awaited_once_with(1, 10)

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_no_penalty_for_already_solved_scene(self, mock_scoring_cls, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=True)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_1",
            "is_branching": False,
            "expected_result": {
                "columns": ["id"],
                "data": [[1]],
            },
        })

        mock_scoring = MagicMock()
        mock_scoring.deduct_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        mock_sql_executor.execute_sql = AsyncMock(return_value={
            "columns": ["id"],
            "data": [[2]],
            "row_count": 1,
        })

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        req = QuestSubmitRequest(scene_id="chapter_1", sql_query="SELECT id FROM map WHERE id = 2")
        achievements = achievement_repo_mock()

        res = await submit_quest_solution("hope", req, user, mock_repo, db_mock, achievements)
        self.assertFalse(res["is_correct"])
        self.assertEqual(res["points"], {"earned": 0, "penalty": 0})
        mock_scoring.deduct_points.assert_not_awaited()
        achievements.evaluate.assert_not_awaited()

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_evaluates_achievements_via_dependency(self, mock_scoring_cls, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_1",
            "is_branching": False,
            "expected_result": {
                "columns": ["id"],
                "data": [[1]],
            },
        })
        mock_repo.submit_answer = AsyncMock(return_value={"status": "success"})
        mock_repo.mark_task_solved = AsyncMock()

        mock_scoring = MagicMock()
        mock_scoring.add_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        mock_sql_executor.execute_sql = AsyncMock(return_value={
            "columns": ["id"],
            "data": [[1]],
            "row_count": 1,
        })

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        req = QuestSubmitRequest(scene_id="chapter_1", sql_query="SELECT id FROM map WHERE id = 1")
        achievements = achievement_repo_mock()
        achievements.evaluate = AsyncMock(side_effect=RuntimeError("boom"))

        with self.assertLogs("api.quests", level="ERROR"):
            res = await submit_quest_solution("hope", req, user, mock_repo, db_mock, achievements)
        self.assertTrue(res["is_correct"])
        self.assertEqual(res["awarded_achievements"], [])
        achievements.evaluate.assert_awaited_once_with(1)
        db_mock.rollback.assert_awaited()

    @patch("src.api.quests.sql_executor")
    async def test_run_quest_sql_no_double_prefix_and_no_asyncpg_leak(self, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_4",
            "is_branching": False,
        })
        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=HTTPException(
                status_code=400,
                detail="Ошибка выполнения: Недостаточно прав для выполнения операции",
            )
        )

        user = SimpleNamespace(user_id=1)
        req = QuestRunRequest(scene_id="chapter_4", sql_query="SELECT * FROM decision")

        with self.assertRaises(HTTPException) as ctx:
            await run_quest_sql("hope", req, user, mock_repo)

        self.assertEqual(ctx.exception.status_code, 400)
        self.assertNotIn("Ошибка выполнения: Ошибка выполнения:", ctx.exception.detail)
        self.assertNotIn("asyncpg", ctx.exception.detail.lower())
        self.assertNotIn("<class", ctx.exception.detail.lower())

    @patch("src.api.quests.sql_executor")
    async def test_run_quest_sql_500_hides_internal_exception(self, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_4",
            "is_branching": False,
        })
        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=RuntimeError("<class 'asyncpg.exceptions.InsufficientPrivilegeError'>: secret")
        )

        user = SimpleNamespace(user_id=1)
        req = QuestRunRequest(scene_id="chapter_4", sql_query="SELECT * FROM decision")

        with self.assertLogs("api.quests", level="ERROR"):
            with self.assertRaises(HTTPException) as ctx:
                await run_quest_sql("hope", req, user, mock_repo)

        self.assertEqual(ctx.exception.status_code, 500)
        self.assertEqual(ctx.exception.detail, "Внутренняя ошибка сервера")
        self.assertNotIn("asyncpg", ctx.exception.detail.lower())
        self.assertNotIn("secret", ctx.exception.detail.lower())

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_500_hides_internal_exception(self, mock_scoring_cls, mock_sql_executor):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_1",
            "is_branching": False,
            "expected_result": {"columns": ["id"], "data": [[1]]},
        })
        mock_repo.submit_answer = AsyncMock(return_value={"status": "success"})
        mock_repo.mark_task_solved = AsyncMock()
        mock_scoring = MagicMock()
        mock_scoring.add_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring
        mock_sql_executor.execute_sql = AsyncMock(return_value={"columns": ["id"], "data": [[1]], "row_count": 1})

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        db_mock.commit = AsyncMock(
            side_effect=RuntimeError("<class 'asyncpg.exceptions.PostgresError'>: internal db detail")
        )
        req = QuestSubmitRequest(scene_id="chapter_1", sql_query="SELECT id FROM map WHERE id = 1")

        with self.assertLogs("api.quests", level="ERROR"):
            with self.assertRaises(HTTPException) as ctx:
                await submit_quest_solution("hope", req, user, mock_repo, db_mock, achievement_repo_mock())

        self.assertEqual(ctx.exception.status_code, 500)
        self.assertEqual(ctx.exception.detail, "Внутренняя ошибка сервера")
        self.assertNotIn("asyncpg", ctx.exception.detail.lower())
        self.assertNotIn("internal db detail", ctx.exception.detail.lower())


class TestSQLExecutorUpdateValidation(unittest.TestCase):
    def setUp(self):
        self.executor = SQLExecutor.__new__(SQLExecutor)

    def test_validate_multiple_updates_allowed(self):
        query = (
            "UPDATE items SET assigned_to = 'Sasha' WHERE weight <= 2; "
            "UPDATE items SET assigned_to = 'Grisha' WHERE weight > 2;"
        )
        # Should not raise exception
        self.executor._validate_sql(query, allow_update=True, allowed_tables=["items"])

    def test_validate_update_disallowed_table(self):
        query = "UPDATE secrets SET password = '123' WHERE id = 1;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_update=True, allowed_tables=["items"])
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("Обновление таблицы secrets не разрешено", ctx.exception.detail)

    def test_validate_update_forbidden_users_table(self):
        query = "UPDATE users SET is_admin = true WHERE id = 1;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_update=True, allowed_tables=["users"])
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("запрещенной таблице", ctx.exception.detail)

    def test_validate_update_mixed_with_drop(self):
        query = "UPDATE items SET assigned_to = 'Sasha'; DROP TABLE items;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_update=True, allowed_tables=["items"])
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("Запрещенная операция: DROP", ctx.exception.detail)

    def test_validate_update_disallowed_when_not_allow_update(self):
        query = "UPDATE items SET assigned_to = 'Sasha';"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_update=False)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("Запрещенная операция: UPDATE", ctx.exception.detail)


class TestSQLExecutorSimulateUpdateAsync(unittest.IsolatedAsyncioTestCase):
    async def test_simulate_update_rejects_select_only(self):
        executor = SQLExecutor.__new__(SQLExecutor)
        with self.assertRaises(HTTPException) as ctx:
            await executor.simulate_update("SELECT result FROM decision;", allowed_tables=["decision"])
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("требуется запрос UPDATE", ctx.exception.detail)


class TestQuestHopeEndpointsChange8(unittest.IsolatedAsyncioTestCase):
    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_order_required_rejects_wrong_order_and_accepts_exact(
        self, mock_scoring_cls, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_2",
            "is_branching": False,
            "expected_result": {
                "columns": ["id", "importance"],
                "data": [[1, 50], [2, 50], [3, 48]],
                "row_count": 3,
                "order_required": True,
            },
        })
        mock_repo.submit_answer = AsyncMock(return_value={"status": "success"})
        mock_repo.mark_task_solved = AsyncMock()
        mock_scoring = MagicMock()
        mock_scoring.add_points = AsyncMock()
        mock_scoring.deduct_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        user = SimpleNamespace(user_id=1, total_score=90)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        score_res = MagicMock()
        score_res.scalar.return_value = 90
        db_mock.execute = AsyncMock(return_value=score_res)

        # Swapped tie rows 2, 1 must be rejected when order_required=True
        mock_sql_executor.execute_sql = AsyncMock(return_value={
            "columns": ["id", "importance"],
            "data": [[2, 50], [1, 50], [3, 48]],
            "row_count": 3,
        })
        req_wrong = QuestSubmitRequest(
            scene_id="chapter_2",
            sql_query="SELECT id, importance FROM is_sensitive ORDER BY importance DESC, id DESC LIMIT 3",
        )
        res_wrong = await submit_quest_solution(
            "hope", req_wrong, user, mock_repo, db_mock, achievement_repo_mock()
        )
        self.assertFalse(res_wrong["is_correct"])
        self.assertIn("порядок", res_wrong["hint"].lower())
        self.assertEqual(res_wrong["execution_result"]["data"], [[2, 50], [1, 50], [3, 48]])
        self.assertEqual(res_wrong["current_points"], 90)
        self.assertIsNone(res_wrong["expected_result"])

        # Exact order passes and returns sanitized expected_result
        score_res.scalar.return_value = 190
        mock_sql_executor.execute_sql = AsyncMock(return_value={
            "columns": ["id", "importance"],
            "data": [[1, 50], [2, 50], [3, 48]],
            "row_count": 3,
        })
        req_ok = QuestSubmitRequest(
            scene_id="chapter_2",
            sql_query="SELECT id, importance FROM is_sensitive ORDER BY importance DESC, id ASC LIMIT 3",
        )
        res_ok = await submit_quest_solution(
            "hope", req_ok, user, mock_repo, db_mock, achievement_repo_mock()
        )
        self.assertTrue(res_ok["is_correct"])
        self.assertEqual(res_ok["current_points"], 190)
        self.assertEqual(res_ok["expected_result"], {
            "columns": ["id", "importance"],
            "data": [[1, 50], [2, 50], [3, 48]],
            "row_count": 3,
        })

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_preserves_http_exception_detail_in_hint_and_masks_unknown(
        self, mock_scoring_cls, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_3",
            "is_branching": False,
            "expected_result": {"columns": ["id"], "data": [[1]], "row_count": 1},
        })
        mock_scoring = MagicMock()
        mock_scoring.deduct_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        req = QuestSubmitRequest(scene_id="chapter_3", sql_query="SELECT nope FROM map")

        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=HTTPException(status_code=400, detail="Столбец 'nope' не найден")
        )
        res_http = await submit_quest_solution(
            "hope", req, user, mock_repo, db_mock, achievement_repo_mock()
        )
        self.assertFalse(res_http["is_correct"])
        self.assertEqual(res_http["hint"], "Столбец 'nope' не найден")
        self.assertIsNone(res_http["execution_result"])

        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=RuntimeError("asyncpg secret boom")
        )
        with self.assertLogs("api.quests", level="ERROR"):
            res_err = await submit_quest_solution(
                "hope", req, user, mock_repo, db_mock, achievement_repo_mock()
            )
        self.assertFalse(res_err["is_correct"])
        self.assertEqual(res_err["hint"], "Ошибка выполнения SQL-запроса")
        self.assertNotIn("secret", res_err["hint"])

    async def test_get_quest_scene_clue_endpoint(self):
        from src.api import quests as quests_api

        self.assertTrue(
            hasattr(quests_api, "get_quest_scene_clue"),
            "get_quest_scene_clue endpoint is missing",
        )
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={"scene_id": "chapter_2"})
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        user = SimpleNamespace(user_id=1)

        with patch("src.api.quests.QuestLoader.get_scene") as mock_get_scene:
            mock_get_scene.return_value = {"has_clue": True, "clue": "Используйте JOIN по id"}
            res = await quests_api.get_quest_scene_clue("hope", "chapter_2", user, mock_repo)
            self.assertEqual(res, {"scene_id": "chapter_2", "clue": "Используйте JOIN по id"})

            mock_get_scene.return_value = {"has_clue": False, "clue": None}
            with self.assertRaises(HTTPException) as ctx:
                await quests_api.get_quest_scene_clue("hope", "chapter_2", user, mock_repo)
            self.assertEqual(ctx.exception.status_code, 404)

        mock_repo.get_user_current_scene = AsyncMock(return_value={"scene_id": "chapter_1"})
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        with patch("src.api.quests.QuestLoader.get_scene") as mock_get_scene:
            mock_get_scene.return_value = {"has_clue": True, "clue": "secret"}
            with self.assertRaises(HTTPException) as ctx_forbid:
                await quests_api.get_quest_scene_clue("hope", "chapter_2", user, mock_repo)
            self.assertEqual(ctx_forbid.exception.status_code, 403)

    async def test_get_quest_history_enriches_solved_scenes_and_strips_order_required(self):
        h1 = SimpleNamespace(
            scene_id="chapter_2",
            user_query="SELECT ...",
            created_at="2026-12-10T10:00:00+00:00",
        )
        mock_repo = MagicMock()
        mock_repo.get_history = AsyncMock(return_value=[h1])
        user = SimpleNamespace(user_id=7)

        with patch("src.api.quests.QuestLoader.get_scene") as mock_get_scene:
            mock_get_scene.return_value = {
                "legend": "Легенда T2",
                "task": "Задание T2",
                "is_branching": False,
                "expected_result": {
                    "columns": ["id"],
                    "data": [[1]],
                    "row_count": 1,
                    "order_required": True,
                },
            }
            res = await get_quest_history("hope", user, mock_repo)

        self.assertEqual(len(res["history"]), 1)
        item = res["history"][0]
        self.assertEqual(item["scene_id"], "chapter_2")
        self.assertEqual(item["legend"], "Легенда T2")
        self.assertEqual(item["task"], "Задание T2")
        self.assertEqual(item["expected_result"], {"columns": ["id"], "data": [[1]], "row_count": 1})
        self.assertNotIn("order_required", item["expected_result"])
        mock_repo.get_history.assert_awaited_once_with(7, "hope")

    async def test_get_all_quests_returns_progress_metadata(self):
        mock_repo = MagicMock()
        mock_repo.get_user_completed_quests = AsyncMock(return_value=set())
        mock_repo.get_user_quests_progress = AsyncMock(
            return_value={
                "hope": SimpleNamespace(
                    quest_id="hope",
                    current_scene_id="chapter_3",
                    completed_at=None,
                )
            }
        )
        mock_repo.get_solved_counts_by_quest = AsyncMock(return_value={"hope": 2})
        user = SimpleNamespace(user_id=5)

        with (
            patch("src.api.quests.QuestLoader.get_all_quests") as mock_all,
            patch("src.api.quests.QuestLoader.get_quest") as mock_get,
        ):
            mock_all.return_value = [{"id": "hope", "title": "Надежда", "description": "desc"}]
            mock_get.return_value = {"scenes": {f"s{i}": {} for i in range(10)}}
            res = await get_all_quests(user, mock_repo)

        item = res["quests"][0]
        self.assertTrue(item["is_started"])
        self.assertFalse(item["is_completed"])
        self.assertEqual(item["current_scene_id"], "chapter_3")
        self.assertEqual(item["completed_scenes"], 2)
        self.assertEqual(item["total_scenes"], 10)
        self.assertEqual(item["percent_completed"], 20)

    async def test_get_quest_progress_deduplicates_completed_scenes(self):
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_2",
            "legend": "L2",
            "task": "T2",
            "has_clue": True,
        })
        mock_repo.get_history = AsyncMock(return_value=[
            SimpleNamespace(scene_id="chapter_1"),
            SimpleNamespace(scene_id="chapter_1"),
        ])
        user = SimpleNamespace(user_id=5)

        with patch("src.api.quests.QuestLoader.get_quest") as mock_get:
            mock_get.return_value = {"scenes": {f"s{i}": {} for i in range(4)}}
            res = await get_quest_progress("hope", user, mock_repo)

        self.assertTrue(res["has_clue"])
        self.assertEqual(res["total_scenes"], 4)
        self.assertEqual(res["completed_scenes"], 1)
        self.assertEqual(res["percent_completed"], 25)

    @patch("src.api.quests.sql_executor")
    @patch("src.api.quests.ScoringService")
    async def test_submit_quest_solution_rejects_mismatched_scene_id_without_penalty(
        self, mock_scoring_cls, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo.get_user_current_scene = AsyncMock(return_value={
            "scene_id": "chapter_2",
            "is_branching": False,
            "expected_result": {"columns": ["id"], "data": [[1]], "row_count": 1},
        })
        mock_repo.is_task_solved = AsyncMock(return_value=False)
        mock_scoring = MagicMock()
        mock_scoring.deduct_points = AsyncMock()
        mock_scoring.add_points = AsyncMock()
        mock_scoring_cls.return_value = mock_scoring
        mock_sql_executor.execute_sql = AsyncMock()

        user = SimpleNamespace(user_id=1)
        db_mock = AsyncMock()
        db_mock.add = MagicMock()
        req = QuestSubmitRequest(scene_id="chapter_1", sql_query="SELECT id FROM map")

        with self.assertRaises(HTTPException) as ctx:
            await submit_quest_solution(
                "hope", req, user, mock_repo, db_mock, achievement_repo_mock()
            )

        self.assertEqual(ctx.exception.status_code, 400)
        self.assertEqual(ctx.exception.detail, "Неверная сцена для отправки")
        mock_sql_executor.execute_sql.assert_not_awaited()
        mock_scoring.deduct_points.assert_not_awaited()
        mock_scoring.add_points.assert_not_awaited()
        db_mock.add.assert_not_called()


def _get_test_quest_db_url() -> str:
    override = os.getenv("TEST_QUEST_DB_URL")
    if override:
        return override
    candidates = [
        "postgresql+asyncpg://sql_runner:secret@localhost:5430/quest_db",
        "postgresql+asyncpg://sql_runner:secret@localhost:5432/quest_db",
        settings.QUEST_DATABASE_URL,
    ]
    for url in candidates:
        dsn = url.replace("postgresql+asyncpg://", "postgresql://")
        try:
            async def _check():
                conn = await asyncio.wait_for(asyncpg.connect(dsn), timeout=1.5)
                await conn.close()

            asyncio.run(_check())
            return url
        except Exception:
            continue
    return "postgresql+asyncpg://sql_runner:secret@localhost:5430/quest_db"


class TestQuestHopeE2E(unittest.IsolatedAsyncioTestCase):
    @classmethod
    def setUpClass(cls):
        cls.db_url = _get_test_quest_db_url()
        dsn = cls.db_url.replace("postgresql+asyncpg://", "postgresql://")
        try:
            async def _check():
                conn = await asyncio.wait_for(asyncpg.connect(dsn), timeout=2.0)
                await conn.close()

            asyncio.run(_check())
            cls.db_available = True
        except Exception:
            cls.db_available = False

    def setUp(self):
        if not self.db_available:
            self.skipTest(f"quest_db not available at {self.db_url}")
        self.executor = SQLExecutor(self.db_url)
        hope_path = Path(__file__).resolve().parent.parent / "content" / "quests" / "hope.json"
        self.scenes = json.loads(hope_path.read_text(encoding="utf-8"))["scenes"]

    async def test_data_hygiene_live_quest_db(self):
        sens_cnt = await self.executor.execute_sql("SELECT count(*) FROM is_sensitive", allow_star=False)
        self.assertEqual(sens_cnt["data"], [[100]])

        uniq_coords = await self.executor.execute_sql("SELECT count(DISTINCT coordinates) FROM map", allow_star=False)
        self.assertEqual(uniq_coords["data"], [[100]])

        mismatch = await self.executor.execute_sql(
            "SELECT count(*) FROM map m JOIN critical_objects c ON m.id = c.id "
            "WHERE c.description NOT LIKE m.name || '%'",
            allow_star=False,
        )
        self.assertEqual(mismatch["data"], [[0]])

        names = await self.executor.execute_sql("SELECT name FROM map", allow_star=False)
        for (name,) in names["data"]:
            self.assertIsNone(re.search(r"[A-Za-z]", name))

        # Q-07: no anachronisms
        anachronisms = [
            "Ракетная шахта",
            "Пусковая установка",
            "Супермаркет",
            "Гольф-клуб",
            "Парк Победы",
            "Торговый центр",
        ]
        all_names = " ".join(name for (name,) in names["data"])
        crits = await self.executor.execute_sql("SELECT description FROM critical_objects", allow_star=False)
        all_crits = " ".join(desc for (desc,) in crits["data"])
        for term in anachronisms:
            self.assertNotIn(term, all_names)
            self.assertNotIn(term, all_crits)

        # Q-17: coordinates shifted to 53.xxx N 30.xxx E
        coords = await self.executor.execute_sql("SELECT coordinates FROM map", allow_star=False)
        for (coord,) in coords["data"]:
            self.assertRegex(coord, r"^53\.\d{3} N 30\.\d{3} E$")

        # Q-18: status consistency
        statuses = await self.executor.execute_sql("SELECT id, status FROM map ORDER BY id", allow_star=False)
        status_by_id = {mid: st for mid, st in statuses["data"]}
        for mid in (30, 66, 68, 69, 70, 76, 96, 98):
            self.assertEqual(status_by_id[mid], "military")
        for mid in (35, 36, 86):
            self.assertEqual(status_by_id[mid], "civilian")

    async def test_all_hope_branches_and_q01_q02_q13_q21_regressions(self):
        # T1
        t1 = await self.executor.execute_sql(
            "SELECT id, name, description, coordinates FROM map WHERE status = 'military' ORDER BY id",
            allow_star=True,
        )
        self.assertEqual(t1["data"], self.scenes["chapter_1"]["expected_result"]["data"])

        # T2 (Q-02 order_required)
        t2_ok = await self.executor.execute_sql(
            "SELECT m.id, m.name, m.description, m.coordinates, s.importance "
            "FROM map m JOIN is_sensitive s ON m.id = s.id "
            "ORDER BY s.importance DESC, m.id ASC LIMIT 5",
            allow_star=True,
        )
        t2_wrong_desc = await self.executor.execute_sql(
            "SELECT m.id, m.name, m.description, m.coordinates, s.importance "
            "FROM map m JOIN is_sensitive s ON m.id = s.id "
            "ORDER BY s.importance DESC, m.id DESC LIMIT 5",
            allow_star=True,
        )
        t2_wrong_id_only = await self.executor.execute_sql(
            "SELECT m.id, m.name, m.description, m.coordinates, s.importance "
            "FROM map m JOIN is_sensitive s ON m.id = s.id "
            "ORDER BY m.id ASC LIMIT 5",
            allow_star=True,
        )
        self.assertEqual(t2_ok["data"], self.scenes["chapter_2"]["expected_result"]["data"])
        self.assertNotEqual(t2_wrong_desc["data"], self.scenes["chapter_2"]["expected_result"]["data"])
        self.assertNotEqual(t2_wrong_id_only["data"], self.scenes["chapter_2"]["expected_result"]["data"])

        # T3
        t3 = await self.executor.execute_sql(
            "SELECT m.id, m.name, c.description FROM map m "
            "JOIN critical_objects c ON m.id = c.id WHERE m.id IN (1, 2) ORDER BY m.id",
            allow_star=True,
        )
        self.assertEqual(t3["data"], self.scenes["chapter_3"]["expected_result"]["data"])

        # T4 (Q-01, Q-13, Q-21)
        await self.executor.simulate_update("UPDATE decision SET result = 1", allowed_tables=["decision"])
        await self.executor.simulate_update("UPDATE decision SET result = 2", allowed_tables=["decision"])
        d_sel = await self.executor.execute_sql("SELECT result FROM decision", allow_star=True)
        self.assertEqual(d_sel["data"], [[0]])
        d_star = await self.executor.execute_sql("SELECT * FROM decision", allow_star=True)
        self.assertEqual(d_star["columns"], ["result"])

        # Branch 1 -> 10 / 20
        await self.executor.simulate_update("UPDATE decision_factory SET result = 10", allowed_tables=["decision_factory"])
        await self.executor.simulate_update("UPDATE decision_factory SET result = 20", allowed_tables=["decision_factory"])
        s10_1 = await self.executor.execute_sql(
            "SELECT s.shift_id, COUNT(g.guard_id) AS guard_count "
            "FROM shifts s JOIN guards g ON s.shift_id = g.shift_id "
            "WHERE s.status = 'active' AND s.start_time = '22:00' AND s.sector = 'D' "
            "GROUP BY s.shift_id",
            allow_star=True,
        )
        self.assertEqual(sorted(s10_1["data"]), sorted(self.scenes["chapter_5_1_10_1"]["expected_result"]["data"]))
        s10_2 = await self.executor.execute_sql(
            "SELECT e.item_id, e.name, e.weight FROM explosives e "
            "JOIN storages st ON e.storage_id = st.storage_id "
            "WHERE e.name ILIKE '%thermite%' AND e.weight < 1.5 "
            "AND st.sector = 'D' AND st.security_level IN ('high', 'critical')",
            allow_star=True,
        )
        self.assertEqual(sorted(s10_2["data"]), sorted(self.scenes["chapter_5_1_10_2"]["expected_result"]["data"]))
        s10_3 = await self.executor.execute_sql(
            "SELECT r.route_id, r.start_sector, r.distance_km FROM routes r "
            "WHERE r.end_sector = 'D' AND r.risk_level = 'low' "
            "AND r.start_sector NOT IN (SELECT sector FROM checkpoints WHERE status = 'active') "
            "ORDER BY r.distance_km ASC LIMIT 1",
            allow_star=True,
        )
        self.assertEqual(s10_3["data"], self.scenes["chapter_5_1_10_3"]["expected_result"]["data"])
        s10_5 = await self.executor.execute_sql(
            "SELECT dt.template_id, dt.name, d.activation_date::text "
            "FROM disguise_templates dt JOIN disguises d ON dt.template_id = d.template_id "
            "WHERE dt.origin_country = 'Germany' AND dt.uniform_type ILIKE '%officer%' AND d.status = 'approved'",
            allow_star=True,
        )
        self.assertEqual(sorted(s10_5["data"]), sorted(self.scenes["chapter_5_1_10_5"]["expected_result"]["data"]))
        items_res = await self.executor.simulate_update(
            "UPDATE items SET assigned_to = 'Sasha' WHERE weight <= 2; "
            "UPDATE items SET assigned_to = 'Grisha' WHERE weight > 2",
            allowed_tables=["items"],
        )
        self.assertGreater(items_res.get("affected_rows", 0), 0)

        # Branch 2
        s2_1 = await self.executor.execute_sql(
            "SELECT train_id, arrival_time FROM train_schedule "
            "WHERE cargo_type = 'tanks' AND arrival_time > '1944-09-19 06:00' "
            "ORDER BY arrival_time ASC LIMIT 1",
            allow_star=True,
        )
        self.assertEqual(s2_1["data"], self.scenes["chapter_5_2_1"]["expected_result"]["data"])
        tracks_res = await self.executor.simulate_update(
            "UPDATE track_segments SET status = 'damaged' WHERE bridge = 'NorthBridge' AND km_marker BETWEEN 120 AND 122",
            allowed_tables=["track_segments"],
        )
        self.assertGreater(tracks_res.get("affected_rows", 0), 0)


if __name__ == "__main__":
    unittest.main()
