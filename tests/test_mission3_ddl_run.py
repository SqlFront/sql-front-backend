import unittest
from types import SimpleNamespace
from unittest.mock import AsyncMock, patch

from fastapi import HTTPException

from config import settings
from src.api.task import run_sql_query, submit_sql_query
from src.schemas.task import SQLRequest
from src.utils import pg_ddl_sandbox
from src.utils.sql_executor import SQLExecutor


class TestExtractOperationType(unittest.TestCase):
    def test_extract_ddl_operations(self):
        cases = [
            ("CREATE TABLE podpolye.depots (id int)", "CREATE TABLE"),
            ("create view podpolye.v as select 1", "CREATE VIEW"),
            ("alter table podpolye.depots add column c int", "ALTER TABLE"),
            ("ALTER DATABASE quest_sandbox SET timezone TO 'UTC'", "ALTER DATABASE"),
            ("create schema podpolye", "CREATE SCHEMA"),
            ("create unique index idx_depot on t(id)", "CREATE INDEX"),
            ("grant select on podpolye.depots to scout", "GRANT"),
            ("revoke select on podpolye.depots from scout", "REVOKE"),
            ("comment on table t is 'desc'", "COMMENT"),
            ("CREATE OR REPLACE FUNCTION f() RETURNS void AS $$ BEGIN END; $$ LANGUAGE plpgsql", "CREATE OR REPLACE FUNCTION"),
            ("ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts", "ALTER DEFAULT PRIVILEGES"),
            ("CREATE POLICY house_cmd ON podpolye.safehouses FOR ALL TO commanders USING (true)", "CREATE POLICY"),
            ("ALTER POLICY house_cmd ON podpolye.safehouses USING (true)", "ALTER POLICY"),
            ("DROP POLICY house_cmd ON podpolye.safehouses", "DROP POLICY"),
            ("CREATE USER grisha", "CREATE ROLE"),
            ("CREATE GROUP scouts", "CREATE ROLE"),
            ("ALTER USER grisha NOLOGIN", "ALTER ROLE"),
            ("ALTER GROUP scouts NOLOGIN", "ALTER ROLE"),
            ("DROP USER grisha", "DROP ROLE"),
            ("DROP GROUP scouts", "DROP ROLE"),
        ]
        for query, expected in cases:
            with self.subTest(query=query):
                self.assertEqual(SQLExecutor._extract_operation_type(query), expected)


class TestSQLExecutorDDLSecurity(unittest.TestCase):
    def setUp(self):
        self.executor = SQLExecutor.__new__(SQLExecutor)

    def test_ddl_allowed_create_table(self):
        query = "CREATE TABLE podpolye.depots (depot_id int);"
        # Should not raise exception
        self.executor._validate_sql(query, allow_ddl=True)

    def test_ddl_allowed_alter_table(self):
        query = "ALTER TABLE podpolye.depots ADD COLUMN notes text;"
        # Should not raise exception
        self.executor._validate_sql(query, allow_ddl=True)

    def test_ddl_disallowed_by_default(self):
        query = "CREATE TABLE podpolye.depots (depot_id int);"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_ddl=False)
        self.assertEqual(ctx.exception.status_code, 400)

    def test_forbidden_drop_database(self):
        query = "DROP DATABASE quest_sandbox;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_ddl=True)
        self.assertEqual(ctx.exception.status_code, 400)

    def test_forbidden_alter_system(self):
        query = "ALTER SYSTEM SET max_connections = 100;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_ddl=True)
        self.assertEqual(ctx.exception.status_code, 400)

    def test_forbidden_user_table_in_ddl(self):
        query = "CREATE TABLE leak AS SELECT * FROM users;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_ddl=True)
        self.assertEqual(ctx.exception.status_code, 400)


class TestMission3RunEndpoint(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.user = SimpleNamespace(user_id=1, total_score=100)
        self.mock_db = AsyncMock()
        backend_patch = patch.object(settings, "DDL_SANDBOX_BACKEND", "catalog_model")
        backend_patch.start()
        self.addCleanup(backend_patch.stop)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_create_schema_success(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=84,
            mission_id=3,
            task_id=1,
            title="Создание схемы",
            tags=["ddl", "schema"],
            expected_result={
                "mode": "model",
                "database": "quest_sandbox",
                "setup": [],
                "expect": [{"probe": "schema_exists", "args": {"name": "podpolye"}, "value": True}],
            },
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        req = SQLRequest(sql_query="CREATE SCHEMA podpolye")
        result = await run_sql_query(
            mission_id=3,
            task_id=1,
            request=req,
            current_user=self.user,
            db=self.mock_db,
        )

        self.assertEqual(result["columns"], ["Статус операции"])
        self.assertEqual(
            result["data"],
            [["Команда успешно выполнена: CREATE SCHEMA (симуляция завершена успешно)"]],
        )
        self.assertEqual(result["row_count"], 1)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_create_table_success(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=86,
            mission_id=3,
            task_id=3,
            title="Склады подполья",
            tags=["ddl", "table"],
            expected_result={
                "mode": "model",
                "database": "quest_sandbox",
                "setup": ["CREATE SCHEMA podpolye"],
                "expect": [],
            },
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        req = SQLRequest(
            sql_query="CREATE TABLE podpolye.depots (depot_id integer PRIMARY KEY, depot_name varchar(50) NOT NULL);"
        )
        result = await run_sql_query(
            mission_id=3,
            task_id=3,
            request=req,
            current_user=self.user,
            db=self.mock_db,
        )

        self.assertEqual(result["columns"], ["Статус операции"])
        self.assertEqual(
            result["data"],
            [["Команда успешно выполнена: CREATE TABLE (симуляция завершена успешно)"]],
        )
        self.assertEqual(result["row_count"], 1)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_multiline_alter_database_success(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=85,
            mission_id=3,
            task_id=2,
            title="Настройка базы",
            tags=["ddl", "config"],
            expected_result={
                "mode": "model",
                "database": "quest_sandbox",
                "setup": ["CREATE SCHEMA podpolye"],
                "expect": [],
            },
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        req = SQLRequest(
            sql_query="ALTER DATABASE quest_sandbox SET timezone TO 'UTC'; ALTER DATABASE quest_sandbox SET search_path TO podpolye, public"
        )
        result = await run_sql_query(
            mission_id=3,
            task_id=2,
            request=req,
            current_user=self.user,
            db=self.mock_db,
        )

        self.assertEqual(result["columns"], ["Статус операции"])
        self.assertEqual(result["row_count"], 2)
        self.assertEqual(len(result["data"]), 2)
        self.assertIn("ALTER DATABASE", result["data"][0][0])
        self.assertIn("ALTER DATABASE", result["data"][1][0])

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_batch_commands_reports_each_tag(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=100,
            mission_id=4,
            task_id=5,
            title="Явки по строкам",
            tags=["dcl", "rls"],
            expected_result={
                "mode": "model",
                "database": "quest_sandbox",
                "setup": [
                    "CREATE SCHEMA podpolye",
                    "CREATE TABLE podpolye.safehouses (house_id integer PRIMARY KEY, is_burnt boolean NOT NULL DEFAULT false)",
                    "CREATE ROLE commanders",
                    "CREATE ROLE spies",
                ],
                "expect": [],
            },
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        req = SQLRequest(
            sql_query=(
                "CREATE USER grisha; "
                "ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye GRANT SELECT ON TABLES TO spies; "
                "CREATE POLICY house_open ON podpolye.safehouses FOR SELECT TO spies USING (is_burnt = false)"
            )
        )
        result = await run_sql_query(
            mission_id=4, task_id=5, request=req, current_user=self.user, db=self.mock_db
        )
        self.assertEqual(result["columns"], ["Статус операции"])
        self.assertEqual(result["row_count"], 3)
        self.assertIn("CREATE ROLE", result["data"][0][0])
        self.assertIn("ALTER DEFAULT PRIVILEGES", result["data"][1][0])
        self.assertIn("CREATE POLICY", result["data"][2][0])

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_batch_ending_with_select_and_show(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=89,
            mission_id=3,
            task_id=6,
            title="Первые донесения",
            tags=["ddl"],
            expected_result={
                "mode": "model",
                "database": "quest_sandbox",
                "setup": [
                    "CREATE SCHEMA podpolye",
                    "CREATE TABLE podpolye.depots (depot_id integer PRIMARY KEY, sector char(1) NOT NULL)",
                ],
                "expect": [],
            },
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        req = SQLRequest(
            sql_query=(
                "INSERT INTO podpolye.depots VALUES (1, 'A'); "
                "SELECT depot_id, sector FROM podpolye.depots"
            )
        )
        result = await run_sql_query(
            mission_id=3, task_id=6, request=req, current_user=self.user, db=self.mock_db
        )
        self.assertEqual(result["columns"], ["depot_id", "sector"])
        self.assertEqual(result["data"], [[1, "A"]])
        self.assertEqual(result["row_count"], 1)

        show_req = SQLRequest(sql_query="SET search_path TO podpolye, public; SHOW search_path")
        show_res = await run_sql_query(
            mission_id=3, task_id=6, request=show_req, current_user=self.user, db=self.mock_db
        )
        self.assertEqual(show_res["columns"], ["search_path"])
        self.assertEqual(show_res["data"], [["podpolye, public"]])
        self.assertEqual(show_res["row_count"], 1)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_delete_respects_restrict_and_cascade_M3_07(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=88,
            mission_id=3,
            task_id=5,
            title="Справочник секторов",
            tags=["ddl"],
            expected_result={
                "mode": "model",
                "database": "quest_sandbox",
                "setup": [
                    "CREATE SCHEMA podpolye",
                    "CREATE TABLE podpolye.sectors (sector char(1) PRIMARY KEY)",
                    "INSERT INTO podpolye.sectors VALUES ('A'), ('B')",
                    "CREATE TABLE podpolye.depots (depot_id integer PRIMARY KEY, sector char(1) REFERENCES podpolye.sectors(sector) ON DELETE RESTRICT)",
                    "INSERT INTO podpolye.depots VALUES (1, 'A')",
                    "CREATE TABLE podpolye.movements (move_id integer PRIMARY KEY, depot_id integer REFERENCES podpolye.depots(depot_id) ON DELETE CASCADE)",
                    "INSERT INTO podpolye.movements VALUES (10, 1)",
                ],
                "expect": [],
            },
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        with self.assertRaises(HTTPException) as ctx:
            await run_sql_query(
                mission_id=3,
                task_id=5,
                request=SQLRequest(sql_query="DELETE FROM podpolye.sectors WHERE sector = 'A'"),
                current_user=self.user,
                db=self.mock_db,
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertNotIn("Runtime error", ctx.exception.detail)
        self.assertIn("Ошибка выполнения", ctx.exception.detail)

        res = await run_sql_query(
            mission_id=3,
            task_id=5,
            request=SQLRequest(
                sql_query="DELETE FROM podpolye.depots WHERE depot_id = 1; SELECT move_id FROM podpolye.movements"
            ),
            current_user=self.user,
            db=self.mock_db,
        )
        self.assertEqual(res["columns"], ["move_id"])
        self.assertEqual(res["data"], [])
        self.assertEqual(res["row_count"], 0)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_malformed_update_returns_400_not_500(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=89,
            mission_id=3,
            task_id=6,
            title="Первые донесения",
            tags=["ddl"],
            expected_result={
                "mode": "model",
                "database": "quest_sandbox",
                "setup": [
                    "CREATE SCHEMA podpolye",
                    "CREATE TABLE podpolye.depots (depot_id integer PRIMARY KEY, capacity_t integer)",
                    "INSERT INTO podpolye.depots VALUES (1, 100)",
                ],
                "expect": [],
            },
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        for bad_sql in ("UPDATE podpolye.depots SET capacity_t =", "UPDATE podpolye.depots SET capacity_t = capacity_t + 10"):
            with self.assertRaises(HTTPException) as ctx:
                await run_sql_query(
                    mission_id=3,
                    task_id=6,
                    request=SQLRequest(sql_query=bad_sql),
                    current_user=self.user,
                    db=self.mock_db,
                )
            self.assertEqual(ctx.exception.status_code, 400)
            self.assertNotIn("Runtime error", ctx.exception.detail)
            self.assertIn("Ошибка выполнения", ctx.exception.detail)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_invalid_syntax_raises_400(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=84,
            mission_id=3,
            task_id=1,
            title="Создание схемы",
            tags=["ddl", "schema"],
            expected_result={"mode": "model", "setup": []},
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        req = SQLRequest(sql_query="CREAT TABEL invalid_syntax")
        with self.assertRaises(HTTPException) as ctx:
            await run_sql_query(
                mission_id=3,
                task_id=1,
                request=req,
                current_user=self.user,
                db=self.mock_db,
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertNotIn("Runtime error", ctx.exception.detail)
        self.assertIn("Ошибка выполнения", ctx.exception.detail)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_forbidden_drop_database(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=84,
            mission_id=3,
            task_id=1,
            title="Создание схемы",
            tags=["ddl", "schema"],
            expected_result={"mode": "model", "setup": []},
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        req = SQLRequest(sql_query="DROP DATABASE quest_sandbox")
        with self.assertRaises(HTTPException) as ctx:
            await run_sql_query(
                mission_id=3,
                task_id=1,
                request=req,
                current_user=self.user,
                db=self.mock_db,
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("DROP DATABASE / ALTER SYSTEM запрещены", ctx.exception.detail)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_forbidden_alter_system(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=84,
            mission_id=3,
            task_id=1,
            title="Создание схемы",
            tags=["ddl", "schema"],
            expected_result={"mode": "model", "setup": []},
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        req = SQLRequest(sql_query="ALTER SYSTEM SET max_connections = 100")
        with self.assertRaises(HTTPException) as ctx:
            await run_sql_query(
                mission_id=3,
                task_id=1,
                request=req,
                current_user=self.user,
                db=self.mock_db,
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("DROP DATABASE / ALTER SYSTEM запрещены", ctx.exception.detail)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_run_empty_query(self, mock_repo_class, mock_log_event):
        task = SimpleNamespace(
            task_global_id=84,
            mission_id=3,
            task_id=1,
            title="Создание схемы",
            tags=["ddl", "schema"],
            expected_result={"mode": "model", "setup": []},
        )
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task
        mock_repo_class.return_value = mock_repo

        req = SQLRequest(sql_query="   ")
        with self.assertRaises(HTTPException) as ctx:
            await run_sql_query(
                mission_id=3,
                task_id=1,
                request=req,
                current_user=self.user,
                db=self.mock_db,
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("Пустой запрос", ctx.exception.detail)


class TestMission3And4SandboxDispatch(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.user = SimpleNamespace(user_id=7, total_score=200)
        self.mock_db = AsyncMock()
        self.mock_ach = AsyncMock()
        self.mock_ach.evaluate.return_value = []
        self.task = SimpleNamespace(
            task_global_id=84,
            mission_id=3,
            task_id=1,
            title="Создание схемы",
            tags=["ddl", "schema"],
            correct_query="CREATE SCHEMA podpolye",
            expected_result={
                "mode": "model",
                "database": "quest_sandbox",
                "setup": [],
                "expect": [{"probe": "schema_exists", "args": {"name": "podpolye"}, "value": True}],
            },
        )
        backend_patch = patch.object(settings, "DDL_SANDBOX_BACKEND", "pg_sandbox")
        backend_patch.start()
        self.addCleanup(backend_patch.stop)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.pg_ddl_sandbox.run_ddl", new_callable=AsyncMock)
    async def test_run_dispatches_to_pg_sandbox(self, mock_run_ddl, mock_repo_class, mock_log):
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = self.task
        mock_repo_class.return_value = mock_repo
        expected = {
            "columns": ["Статус операции"],
            "data": [["Команда успешно выполнена: CREATE SCHEMA"]],
            "row_count": 1,
        }
        mock_run_ddl.return_value = expected

        res = await run_sql_query(
            mission_id=3,
            task_id=1,
            request=SQLRequest(sql_query="CREATE SCHEMA podpolye"),
            current_user=self.user,
            db=self.mock_db,
        )
        self.assertEqual(res, {**expected, "is_status": True})
        mock_run_ddl.assert_awaited_once_with("CREATE SCHEMA podpolye", self.task.expected_result)

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.pg_ddl_sandbox.run_ddl", new_callable=AsyncMock)
    async def test_run_falls_back_to_catalog_model_on_unavailable(
        self, mock_run_ddl, mock_repo_class, mock_log
    ):
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = self.task
        mock_repo_class.return_value = mock_repo
        mock_run_ddl.side_effect = pg_ddl_sandbox.SandboxUnavailableError("connection refused")

        with self.assertLogs("api.task", level="WARNING") as cm:
            res = await run_sql_query(
                mission_id=3,
                task_id=1,
                request=SQLRequest(sql_query="CREATE SCHEMA podpolye"),
                current_user=self.user,
                db=self.mock_db,
            )
        self.assertEqual(res["columns"], ["Статус операции"])
        self.assertIn("симуляция завершена успешно", res["data"][0][0])
        self.assertTrue(any("falling back to catalog_model" in m for m in cm.output))

    @patch("src.api.task.catalog_model.Model")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.pg_ddl_sandbox.run_ddl", new_callable=AsyncMock)
    async def test_run_does_not_fall_back_on_http_400(
        self, mock_run_ddl, mock_repo_class, mock_log, mock_model
    ):
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = self.task
        mock_repo_class.return_value = mock_repo
        mock_run_ddl.side_effect = HTTPException(status_code=400, detail="Синтаксическая ошибка [42601]")

        with self.assertRaises(HTTPException) as ctx:
            await run_sql_query(
                mission_id=3,
                task_id=1,
                request=SQLRequest(sql_query="BAD SQL"),
                current_user=self.user,
                db=self.mock_db,
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertEqual(ctx.exception.detail, "Синтаксическая ошибка [42601]")
        mock_model.assert_not_called()

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.pg_ddl_sandbox.verify_ddl", new_callable=AsyncMock)
    async def test_submit_dispatches_to_pg_sandbox_with_correct_query(
        self, mock_verify_ddl, mock_repo_class, mock_log
    ):
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = self.task
        mock_repo.check_and_reward_task.return_value = {"points_earned": 300, "total_score": 500}
        mock_repo_class.return_value = mock_repo
        mock_verify_ddl.return_value = (True, "Проверка пройдена.")

        res = await submit_sql_query(
            mission_id=3,
            task_id=1,
            request=SQLRequest(sql_query="CREATE SCHEMA podpolye"),
            current_user=self.user,
            db=self.mock_db,
            achievement_repo=self.mock_ach,
        )
        mock_verify_ddl.assert_awaited_once_with(
            "CREATE SCHEMA podpolye",
            self.task.expected_result,
            correct_query="CREATE SCHEMA podpolye",
        )
        self.assertTrue(res["is_correct"])
        self.assertEqual(res["hint"], "Проверка пройдена.")
        self.assertEqual(res["columns"], ["Статус операции"])
        self.assertEqual(res["data"], [["Проверка пройдена."]])

    @patch("src.api.task.catalog_model.verify")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.pg_ddl_sandbox.verify_ddl", new_callable=AsyncMock)
    async def test_submit_falls_back_to_catalog_model_on_unavailable(
        self, mock_verify_ddl, mock_repo_class, mock_log, mock_cat_verify
    ):
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = self.task
        mock_repo.check_and_reward_task.return_value = {"points_earned": 300, "total_score": 500}
        mock_repo_class.return_value = mock_repo
        mock_verify_ddl.side_effect = pg_ddl_sandbox.SandboxUnavailableError("sandbox down")
        mock_cat_verify.return_value = (True, "Проверка пройдена.")

        with self.assertLogs("api.task", level="WARNING") as cm:
            res = await submit_sql_query(
                mission_id=3,
                task_id=1,
                request=SQLRequest(sql_query="CREATE SCHEMA podpolye"),
                current_user=self.user,
                db=self.mock_db,
                achievement_repo=self.mock_ach,
            )
        mock_cat_verify.assert_called_once_with("CREATE SCHEMA podpolye", self.task.expected_result)
        self.assertTrue(res["is_correct"])
        self.assertTrue(any("falling back to catalog_model" in m for m in cm.output))

    @patch("src.api.task.catalog_model.verify")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.pg_ddl_sandbox.verify_ddl", new_callable=AsyncMock)
    async def test_submit_does_not_fall_back_on_http_400(
        self, mock_verify_ddl, mock_repo_class, mock_log, mock_cat_verify
    ):
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = self.task
        mock_repo.check_and_reward_task.return_value = {"points_earned": 0, "total_score": 200}
        mock_repo_class.return_value = mock_repo
        mock_verify_ddl.side_effect = HTTPException(status_code=400, detail="Запрещённая операция")

        res = await submit_sql_query(
            mission_id=3,
            task_id=1,
            request=SQLRequest(sql_query="BAD SQL"),
            current_user=self.user,
            db=self.mock_db,
            achievement_repo=self.mock_ach,
        )
        self.assertFalse(res["is_correct"])
        self.assertEqual(res["hint"], "Запрещённая операция")
        mock_cat_verify.assert_not_called()


if __name__ == "__main__":
    unittest.main()
