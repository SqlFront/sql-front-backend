import pytest
import unittest
from unittest.mock import AsyncMock, MagicMock, patch
from types import SimpleNamespace
from datetime import datetime

from src.models.task import Task, TaskSolved
from src.schemas.task import TaskInfo, TaskWithStatusResponse, SQLRequest
from src.repositories.task import TaskRepository
from src.api.task import _reveal_expected, get_task_info, submit_sql_query


class TestTaskModelAndSchemas(unittest.TestCase):
    def test_task_solved_model_attributes(self):
        """Проверяем, что в модели TaskSolved есть атрибуты user_query и updated_at."""
        self.assertTrue(hasattr(TaskSolved, "user_query"))
        self.assertTrue(hasattr(TaskSolved, "updated_at"))
        self.assertTrue(hasattr(TaskSolved, "solved_at"))

    def test_task_schemas_user_solution_field(self):
        """Проверяем, что схемы TaskInfo и TaskWithStatusResponse содержат user_solution."""
        info = TaskInfo(
            mission_id=1,
            task_id=2,
            task_global_id=10,
            title="Тестовая задача",
            description="Описание",
            is_solved=True,
            user_solution="SELECT 42;",
        )
        self.assertEqual(info.user_solution, "SELECT 42;")

        response = TaskWithStatusResponse(
            task_id=2,
            mission_id=1,
            title="Тестовая задача",
            description="Описание",
            is_solved=True,
            has_clue1=False,
            has_clue2=False,
            previous={},
            next={},
            user_solution="SELECT 42;",
        )
        self.assertEqual(response.user_solution, "SELECT 42;")

    def test_task_schemas_clue_and_expected_result_fields(self):
        """Проверяем, что схема TaskWithStatusResponse содержит clue и expected_result."""
        response = TaskWithStatusResponse(
            task_id=2,
            mission_id=1,
            title="Тестовая задача",
            description="Описание",
            is_solved=True,
            has_clue1=True,
            has_clue2=True,
            clue="Подсказка к задаче",
            expected_result={"columns": ["col"], "data": [["val"]], "row_count": 1},
            previous={},
            next={},
        )
        self.assertEqual(response.clue, "Подсказка к задаче")
        self.assertEqual(response.expected_result, {"columns": ["col"], "data": [["val"]], "row_count": 1})


class TestTaskRepositorySolutionPersistence(unittest.IsolatedAsyncioTestCase):
    async def test_add_solved_task_insert_new(self):
        """Проверяем создание новой записи с user_query."""
        session = AsyncMock()
        session.add = MagicMock()
        execute_result = MagicMock()
        execute_result.scalars.return_value.first.return_value = None
        session.execute.return_value = execute_result

        repo = TaskRepository(session)
        result = await repo.add_solved_task(
            user_id=10, task_id=25, user_query="SELECT * FROM soldiers;"
        )

        session.add.assert_called_once()
        added_obj = session.add.call_args[0][0]
        self.assertIsInstance(added_obj, TaskSolved)
        self.assertEqual(added_obj.user_id, 10)
        self.assertEqual(added_obj.task_global_id, 25)
        self.assertEqual(added_obj.user_query, "SELECT * FROM soldiers;")
        self.assertIsNotNone(added_obj.updated_at)
        session.commit.assert_awaited_once()
        self.assertEqual(result, added_obj)

    async def test_add_solved_task_upsert_existing(self):
        """Проверяем обновление существующей записи (upsert) с обновлением user_query и updated_at."""
        session = AsyncMock()
        session.add = MagicMock()
        existing = TaskSolved(
            user_id=10,
            task_global_id=25,
            solved_at=datetime(2026, 1, 1),
            user_query="SELECT 1;",
            updated_at=datetime(2026, 1, 1),
        )
        execute_result = MagicMock()
        execute_result.scalars.return_value.first.return_value = existing
        session.execute.return_value = execute_result

        repo = TaskRepository(session)
        result = await repo.add_solved_task(
            user_id=10, task_id=25, user_query="SELECT 2;"
        )

        session.add.assert_not_called()
        self.assertEqual(existing.user_query, "SELECT 2;")
        self.assertGreater(existing.updated_at, datetime(2026, 1, 1))
        session.commit.assert_awaited_once()
        self.assertEqual(result, existing)

    async def test_get_task_info_with_status_solved(self):
        """Проверяем получение задачи с решением, когда задача решена."""
        session = AsyncMock()
        fake_task = Task(task_id=1, mission_id=0, task_global_id=5, title="T1")
        fake_solved = TaskSolved(
            user_id=1,
            task_global_id=5,
            user_query="SELECT title FROM missions;",
        )

        res1 = MagicMock()
        res1.scalars.return_value.first.return_value = fake_task
        res2 = MagicMock()
        res2.scalars.return_value.first.return_value = fake_solved
        session.execute.side_effect = [res1, res2]

        repo = TaskRepository(session)
        task, is_solved, user_solution = await repo.get_task_info_with_status(0, 1, 1)

        self.assertEqual(task, fake_task)
        self.assertTrue(is_solved)
        self.assertEqual(user_solution, "SELECT title FROM missions;")

    async def test_get_task_info_with_status_not_solved(self):
        """Проверяем получение задачи, когда задача еще не решена."""
        session = AsyncMock()
        fake_task = Task(task_id=1, mission_id=0, task_global_id=5, title="T1")

        res1 = MagicMock()
        res1.scalars.return_value.first.return_value = fake_task
        res2 = MagicMock()
        res2.scalars.return_value.first.return_value = None
        session.execute.side_effect = [res1, res2]

        repo = TaskRepository(session)
        task, is_solved, user_solution = await repo.get_task_info_with_status(0, 1, 1)

        self.assertEqual(task, fake_task)
        self.assertFalse(is_solved)
        self.assertIsNone(user_solution)

    async def test_get_task_by_id(self):
        """Проверяем метод get_task_by_id."""
        session = AsyncMock()
        fake_task = Task(task_id=1, mission_id=0, task_global_id=5, title="T1")
        fake_solved = TaskSolved(
            user_id=1,
            task_global_id=5,
            user_query="SELECT 100;",
        )

        res1 = MagicMock()
        res1.scalars.return_value.first.return_value = fake_task
        res2 = MagicMock()
        res2.scalars.return_value.first.return_value = fake_solved
        session.execute.side_effect = [res1, res2]

        repo = TaskRepository(session)
        task, is_solved, user_solution = await repo.get_task_by_id(5, user_id=1)

        self.assertEqual(task, fake_task)
        self.assertTrue(is_solved)
        self.assertEqual(user_solution, "SELECT 100;")


class TestTaskApiSolutionPersistence(unittest.IsolatedAsyncioTestCase):
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_get_task_info_endpoint_returns_user_solution(
        self, mock_repo_class, mock_log
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        fake_task = SimpleNamespace(
            task_id=3,
            mission_id=1,
            task_global_id=40,
            title="Задача 3",
            description="Описание задачи",
            tags=["medium"],
        )
        mock_repo.get_task_info_with_status = AsyncMock(
            return_value=(fake_task, True, "SELECT id FROM tank;")
        )
        mock_repo.session = MagicMock()
        clue_result = MagicMock()
        clue_result.scalar_one_or_none.return_value = None
        mock_repo.session.execute = AsyncMock(return_value=clue_result)
        mock_repo.find_prev_task_data = AsyncMock(return_value=(1, 2))
        mock_repo.find_next_task_data = AsyncMock(return_value=(1, 4))

        current_user = SimpleNamespace(user_id=42, total_score=200)
        db_session = AsyncMock()

        result = await get_task_info(
            mission_id=1,
            task_id=3,
            current_user=current_user,
            db=db_session,
        )

        self.assertEqual(result["user_solution"], "SELECT id FROM tank;")
        self.assertTrue(result["is_solved"])

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_get_task_info_endpoint_returns_purchased_clues(
        self, mock_repo_class, mock_log
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        fake_task = SimpleNamespace(
            task_id=3,
            mission_id=1,
            task_global_id=40,
            title="Задача 3",
            description="Описание задачи",
            tags=["medium"],
            clue="Секретная подсказка",
            expected_result={"columns": ["a"], "data": [[1]], "row_count": 1},
        )
        mock_repo.get_task_info_with_status = AsyncMock(
            return_value=(fake_task, False, None)
        )
        mock_repo.session = MagicMock()
        clue1_res = MagicMock()
        clue1_res.scalar_one_or_none.return_value = 1
        clue2_res = MagicMock()
        clue2_res.scalar_one_or_none.return_value = 2
        mock_repo.session.execute = AsyncMock(side_effect=[clue1_res, clue2_res])
        mock_repo.find_prev_task_data = AsyncMock(return_value=(1, 2))
        mock_repo.find_next_task_data = AsyncMock(return_value=(1, 4))

        current_user = SimpleNamespace(user_id=42, total_score=200)
        db_session = AsyncMock()

        result = await get_task_info(
            mission_id=1,
            task_id=3,
            current_user=current_user,
            db=db_session,
        )

        self.assertTrue(result["has_clue1"])
        self.assertTrue(result["has_clue2"])
        self.assertEqual(result["clue"], "Секретная подсказка")
        self.assertEqual(result["expected_result"], {"columns": ["a"], "data": [[1]], "row_count": 1})

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_get_task_info_endpoint_hides_unpurchased_clues(
        self, mock_repo_class, mock_log
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        fake_task = SimpleNamespace(
            task_id=3,
            mission_id=1,
            task_global_id=40,
            title="Задача 3",
            description="Описание задачи",
            tags=["medium"],
            clue="Секретная подсказка",
            expected_result={"columns": ["a"], "data": [[1]], "row_count": 1},
        )
        mock_repo.get_task_info_with_status = AsyncMock(
            return_value=(fake_task, False, None)
        )
        mock_repo.session = MagicMock()
        clue1_res = MagicMock()
        clue1_res.scalar_one_or_none.return_value = None
        clue2_res = MagicMock()
        clue2_res.scalar_one_or_none.return_value = None
        mock_repo.session.execute = AsyncMock(side_effect=[clue1_res, clue2_res])
        mock_repo.find_prev_task_data = AsyncMock(return_value=(1, 2))
        mock_repo.find_next_task_data = AsyncMock(return_value=(1, 4))

        current_user = SimpleNamespace(user_id=42, total_score=200)
        db_session = AsyncMock()

        result = await get_task_info(
            mission_id=1,
            task_id=3,
            current_user=current_user,
            db=db_session,
        )

        self.assertFalse(result["has_clue1"])
        self.assertFalse(result["has_clue2"])
        self.assertIsNone(result["clue"])
        self.assertIsNone(result["expected_result"])

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_sql_query_persists_user_solution_on_correct(
        self, mock_log, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=15,
                expected_result={"data": [["Alpha"]]},
            )
        )
        mock_sql_executor.execute_sql = AsyncMock(
            return_value={"columns": ["name"], "data": [["Alpha"]]}
        )
        mock_repo.check_and_reward_task = AsyncMock(
            return_value={
                "was_solved_before": False,
                "points_earned": 50,
                "points_penalty": 0,
                "message": "Правильно! Заработано 50 баллов",
                "awarded_achievements": [],
                "current_points": 250,
            }
        )
        mock_repo.add_solved_task = AsyncMock()

        current_user = SimpleNamespace(user_id=7, total_score=200)
        db_session = AsyncMock()

        submitted_query = "SELECT name FROM units WHERE id = 1;"
        result = await submit_sql_query(
            mission_id=0,
            task_id=5,
            request=SQLRequest(sql_query=submitted_query),
            current_user=current_user,
            db=db_session,
            achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
        )

        self.assertTrue(result["is_correct"])
        mock_repo.check_and_reward_task.assert_awaited_once_with(
            user_id=7,
            mission_id=0,
            task_id=5,
            is_correct=True,
            user_query=submitted_query,
        )

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_sql_query_does_not_persist_on_incorrect(
        self, mock_log, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=15,
                expected_result={"data": [["Alpha"]]},
            )
        )
        mock_sql_executor.execute_sql = AsyncMock(
            return_value={"columns": ["name"], "data": [["Beta"]]}
        )
        mock_repo.check_and_reward_task = AsyncMock(
            return_value={
                "was_solved_before": False,
                "points_earned": 0,
                "points_penalty": 10,
                "message": "Ответ неверный!",
                "awarded_achievements": [],
                "current_points": 190,
            }
        )
        mock_repo.add_solved_task = AsyncMock()

        current_user = SimpleNamespace(user_id=7, total_score=200)
        db_session = AsyncMock()

        result = await submit_sql_query(
            mission_id=0,
            task_id=5,
            request=SQLRequest(sql_query="SELECT name FROM units;"),
            current_user=current_user,
            db=db_session,
        )

        self.assertFalse(result["is_correct"])
        mock_repo.add_solved_task.assert_not_called()

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_get_task_info_clue_and_expected_result_costs(
        self, mock_repo_class, mock_log
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.session = MagicMock()
        mock_repo.find_prev_task_data = AsyncMock(return_value=(1, 1))
        mock_repo.find_next_task_data = AsyncMock(return_value=(1, 3))
        current_user = SimpleNamespace(user_id=42, total_score=500)

        def _clue_res(val):
            m = MagicMock()
            m.scalar_one_or_none.return_value = val
            return m

        # Unsolved, neither clue purchased (mission 1 -> 300 pts => 30 / 60)
        fake_task_m1 = SimpleNamespace(
            task_id=2, mission_id=1, task_global_id=51, title="T", description="D",
            tags=["medium"], clue="c", expected_result={"columns": ["a"], "data": [[1]], "row_count": 1},
        )
        mock_repo.get_task_info_with_status = AsyncMock(return_value=(fake_task_m1, False, None))
        mock_repo.session.execute = AsyncMock(side_effect=[_clue_res(None), _clue_res(None)])
        res = await get_task_info(1, 2, current_user=current_user, db=AsyncMock())
        self.assertEqual(res["clue_cost"], 30)
        self.assertEqual(res["expected_result_cost"], 60)

        # Already purchased clue1 only -> clue_cost=0, expected_result_cost=60
        mock_repo.session.execute = AsyncMock(side_effect=[_clue_res(1), _clue_res(None)])
        res = await get_task_info(1, 2, current_user=current_user, db=AsyncMock())
        self.assertEqual(res["clue_cost"], 0)
        self.assertEqual(res["expected_result_cost"], 60)

        # Already purchased clue2 only -> clue_cost=30, expected_result_cost=0
        mock_repo.session.execute = AsyncMock(side_effect=[_clue_res(None), _clue_res(2)])
        res = await get_task_info(1, 2, current_user=current_user, db=AsyncMock())
        self.assertEqual(res["clue_cost"], 30)
        self.assertEqual(res["expected_result_cost"], 0)

        # Solved task -> both costs 0 even without purchased clues
        mock_repo.get_task_info_with_status = AsyncMock(return_value=(fake_task_m1, True, "SELECT 1"))
        mock_repo.session.execute = AsyncMock(side_effect=[_clue_res(None), _clue_res(None)])
        res = await get_task_info(1, 2, current_user=current_user, db=AsyncMock())
        self.assertEqual(res["clue_cost"], 0)
        self.assertEqual(res["expected_result_cost"], 0)

        # Out-of-range mission_id -> safe 0 / 0
        fake_task_oor = SimpleNamespace(
            task_id=1, mission_id=99, task_global_id=999, title="T", description="D",
            tags=[], clue="c", expected_result={"columns": ["a"], "data": [[1]], "row_count": 1},
        )
        mock_repo.get_task_info_with_status = AsyncMock(return_value=(fake_task_oor, False, None))
        mock_repo.session.execute = AsyncMock(side_effect=[_clue_res(None), _clue_res(None)])
        res = await get_task_info(99, 1, current_user=current_user, db=AsyncMock())
        self.assertEqual(res["clue_cost"], 0)
        self.assertEqual(res["expected_result_cost"], 0)

    def test_reveal_expected_model_checklist_and_preserves_other_modes(self):
        # 1. From expect[*].title (ignores items without title)
        model_expect = SimpleNamespace(
            expected_result={
                "mode": "model",
                "expect": [
                    {"title": "таблица podpolye.depots создана"},
                    {"probe": "skip_me"},
                    {"title": "первичный ключ depot_id"},
                ],
                "reveal": "Что проверяется: устаревший текст.",
            }
        )
        self.assertEqual(
            _reveal_expected(model_expect),
            {
                "mode": "model",
                "checklist": ["таблица podpolye.depots создана", "первичный ключ depot_id"],
                "columns": ["Что проверяется:"],
                "data": [["таблица podpolye.depots создана"], ["первичный ключ depot_id"]],
                "row_count": 2,
            },
        )

        # 2. Fallback from reveal (strips leading "Что проверяется:" case-insensitively and trailing ".")
        model_fallback = SimpleNamespace(
            expected_result={
                "mode": "model",
                "reveal": "что проверяется: права USAGE на схему; права SELECT на depots.",
            }
        )
        self.assertEqual(
            _reveal_expected(model_fallback),
            {
                "mode": "model",
                "checklist": ["права USAGE на схему", "права SELECT на depots"],
                "columns": ["Что проверяется:"],
                "data": [["права USAGE на схему"], ["права SELECT на depots"]],
                "row_count": 2,
            },
        )

        # 3. Empty reveal
        model_empty = SimpleNamespace(expected_result={"mode": "model", "reveal": ""})
        self.assertEqual(
            _reveal_expected(model_empty),
            {
                "mode": "model",
                "checklist": [],
                "columns": ["Что проверяется:"],
                "data": [[""]],
                "row_count": 1,
            },
        )

        # 4. Preserves ddl / plpgsql and DML metadata stripping
        ddl_task = SimpleNamespace(
            expected_result={"mode": "ddl", "columns": ["res"], "data": [[42]]}
        )
        self.assertEqual(
            _reveal_expected(ddl_task),
            {"columns": ["res"], "data": [[42]], "row_count": 1},
        )
        dml_task = SimpleNamespace(
            expected_result={
                "columns": ["id"],
                "data": [[1]],
                "row_count": 1,
                "order_required": True,
                "required_constructs": ["cte"],
            }
        )
        self.assertEqual(
            _reveal_expected(dml_task),
            {"columns": ["id"], "data": [[1]], "row_count": 1},
        )
