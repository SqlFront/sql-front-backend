import unittest
from unittest.mock import AsyncMock, MagicMock, patch
from types import SimpleNamespace
from fastapi import HTTPException

from src.api.quests import sanitize_quest_query, _extract_update_value, run_quest_sql, submit_quest_solution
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


if __name__ == "__main__":
    unittest.main()
