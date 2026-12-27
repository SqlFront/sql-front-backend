from datetime import date
from decimal import Decimal
import unittest
from unittest.mock import AsyncMock, MagicMock

import asyncpg
from fastapi import HTTPException
from sqlalchemy.exc import StatementError

from src.utils import dml_checker
from src.utils.sql_executor import SQLExecutor, SelectStarNotAllowedError


class TestSQLExecutorSecurity(unittest.TestCase):
    def setUp(self):
        # We don't need a live DB connection to test _validate_sql AST validation
        self.executor = SQLExecutor.__new__(SQLExecutor)

    def test_cte_delete_blocked(self):
        """CTE with DELETE statement must be blocked with 400."""
        query = "WITH pwned AS (DELETE FROM soldier RETURNING id) SELECT id FROM pwned;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_update=False)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("DELETE", ctx.exception.detail)

    def test_cte_update_blocked_when_allow_update_false(self):
        """CTE with UPDATE statement must be blocked when allow_update=False."""
        query = "WITH pwned AS (UPDATE soldier SET full_name = 'x' RETURNING id) SELECT id FROM pwned;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_update=False)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("UPDATE", ctx.exception.detail)

    def test_cte_insert_blocked(self):
        """CTE with INSERT statement must be blocked with 400."""
        query = "WITH pwned AS (INSERT INTO soldier (full_name) VALUES ('x') RETURNING id) SELECT id FROM pwned;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_update=False)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("INSERT", ctx.exception.detail)

    def test_system_func_pg_read_file_blocked(self):
        """Calling pg_read_file must be blocked with 400."""
        query = "SELECT pg_read_file('/etc/passwd');"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("pg_read_file", ctx.exception.detail)

    def test_system_func_current_setting_blocked(self):
        """Calling current_setting must be blocked with 400."""
        query = "SELECT current_setting('config_file');"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("current_setting", ctx.exception.detail)

    def test_system_func_query_to_xml_blocked(self):
        """Calling query_to_xml must be blocked with 400."""
        query = "SELECT query_to_xml('SELECT 1', true, false, '');"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("query_to_xml", ctx.exception.detail)

    def test_system_func_dblink_blocked(self):
        """Calling dblink must be blocked with 400."""
        query = "SELECT dblink('dbname=postgres', 'SELECT 1');"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("dblink", ctx.exception.detail)

    def test_system_func_pg_sleep_allowed(self):
        """Calling pg_sleep is permitted as a safe utility function."""
        query = "SELECT pg_sleep(0.1);"
        # Should not raise exception
        self.executor._validate_sql(query)

    def test_system_func_qualified_name_blocked(self):
        """Calling pg_catalog.pg_read_file must also be blocked."""
        query = "SELECT pg_catalog.pg_read_file('/etc/passwd');"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query)
        self.assertEqual(ctx.exception.status_code, 400)

    def test_legitimate_curriculum_queries_pass(self):
        """Verify that standard safe curriculum queries pass validation."""
        queries = [
            "SELECT unit_name FROM military_unit WHERE unit_name NOT LIKE '%стрелков%';",
            "SELECT item_name FROM equipment WHERE item_name LIKE '____';",
            """SELECT mu.unit_name, COUNT(ms.soldier_id)::int AS total_soldiers
               FROM military_unit mu
               JOIN military_service ms ON mu.id = ms.unit_id
               GROUP BY mu.unit_name
               ORDER BY mu.unit_name;""",
            """WITH stalingrad_artillery AS (
                   SELECT e.equipment_type, SUM(e.quantity) AS total_qty
                   FROM military_unit mu
                   JOIN equipment e ON mu.id = e.unit_id
                   WHERE mu.location = 'Сталинград' AND e.equipment_type = 'артиллерия'
                   GROUP BY e.equipment_type
               )
               SELECT equipment_type, total_qty FROM stalingrad_artillery;""",
            """SELECT s.full_name,
                      COUNT(DISTINCT b.id) AS battles_participated,
                      DENSE_RANK() OVER (ORDER BY COUNT(DISTINCT b.id) DESC, s.full_name) AS hero_rank
               FROM soldier s
               JOIN military_service ms ON s.id = ms.soldier_id
               JOIN battle_military_unit bmu ON ms.unit_id = bmu.unit_id
               JOIN battle b ON bmu.battle_id = b.id
               WHERE ms.start_date <= b.end_date AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)
               GROUP BY s.full_name
               ORDER BY hero_rank
               LIMIT 20;""",
        ]
        for query in queries:
            try:
                self.executor._validate_sql(query)
            except HTTPException as e:
                self.fail(f"Legitimate query failed validation: {query}\nError: {e.detail}")

    def test_allow_update_flag(self):
        """When allow_update=True, UPDATE query without CTE should be accepted."""
        query = "UPDATE soldier SET full_name = 'Иванов Иван' WHERE id = 1;"
        # Should not raise exception when allow_update=True
        self.executor._validate_sql(query, allow_update=True)

    def test_alias_users_column_allowed(self):
        """E3: Alias named 'users' must not trigger forbidden table false positive."""
        self.executor._validate_sql("SELECT count(*) AS users FROM soldier")

    def test_forbidden_table_neutral_message_without_name_leak(self):
        """SEC2: Forbidden table error must not disclose internal table names."""
        cases = [
            ("SELECT * FROM users", False),
            ("SELECT id FROM public.users", False),
            ("CREATE TABLE leak AS SELECT * FROM users;", True),
            ("GRANT SELECT ON TABLE public.users TO scout", True),
            ("REVOKE SELECT ON users FROM scout", True),
            (
                "CREATE OR REPLACE FUNCTION leak() RETURNS text AS $$ "
                "BEGIN RETURN (SELECT login FROM users LIMIT 1); END; $$ LANGUAGE plpgsql;",
                True,
            ),
        ]
        for query, allow_ddl in cases:
            with self.subTest(query=query, allow_ddl=allow_ddl):
                with self.assertRaises(HTTPException) as ctx:
                    self.executor._validate_sql(query, allow_ddl=allow_ddl, allow_star=True)
                self.assertEqual(ctx.exception.status_code, 400)
                self.assertEqual(
                    ctx.exception.detail,
                    "Доступ к системной или запрещенной таблице запрещен",
                )
                self.assertNotIn("users", ctx.exception.detail.lower())

    def test_comment_mentioning_users_in_literal_allowed_in_ddl(self):
        """String literal mentioning 'on users' in COMMENT must pass DDL validation."""
        self.executor._validate_sql(
            "COMMENT ON TABLE podpolye.depots IS 'note on users'", allow_ddl=True
        )

    def test_explain_set_show_give_friendly_russian_messages(self):
        """M0-77 / E4: EXPLAIN, SET, SHOW must not expose technical 'COMMAND' token."""
        cases = [
            (
                "EXPLAIN SELECT equipment_type, SUM(quantity) FROM equipment GROUP BY equipment_type",
                "Команда EXPLAIN в тренажере не поддерживается",
            ),
            ("SET search_path = public", "Команда SET в тренажере не поддерживается"),
            ("SHOW search_path", "Команда SHOW в тренажере не поддерживается"),
        ]
        for query, expected_detail in cases:
            with self.subTest(query=query):
                with self.assertRaises(HTTPException) as ctx:
                    self.executor._validate_sql(query)
                self.assertEqual(ctx.exception.status_code, 400)
                self.assertEqual(ctx.exception.detail, expected_detail)
                self.assertNotIn("COMMAND", ctx.exception.detail)

    def test_forbidden_info_functions_blocked(self):
        """SEC1: Information-disclosing PostgreSQL functions/keywords must be blocked."""
        for query in (
            "SELECT version()",
            "SELECT pg_catalog.version()",
            "SELECT current_user",
            "SELECT current_user()",
            "SELECT session_user",
            "SELECT session_user()",
            "SELECT inet_server_addr()",
            "SELECT inet_server_port()",
        ):
            with self.subTest(query=query):
                with self.assertRaises(HTTPException) as ctx:
                    self.executor._validate_sql(query)
                self.assertEqual(ctx.exception.status_code, 400)
                self.assertIn("Вызов системной функции", ctx.exception.detail)

    def test_alias_session_user_and_current_user_allowed(self):
        """Aliases named session_user or current_user must not be falsely blocked."""
        self.executor._validate_sql("SELECT 1 AS session_user")
        self.executor._validate_sql("SELECT 1 AS current_user")

    def test_select_star_raises_specialized_exception_when_disallowed(self):
        """M1-22 / M1-59: Disallowed SELECT * (including VALUES) raises SelectStarNotAllowedError."""
        for query in (
            "SELECT * FROM soldier",
            "SELECT * FROM (VALUES (1, 'a')) AS t(id, name)",
        ):
            with self.subTest(query=query):
                with self.assertRaises(SelectStarNotAllowedError) as ctx:
                    self.executor._validate_sql(query, allow_star=False)
                self.assertEqual(ctx.exception.status_code, 400)
                self.assertIn("Баллы не списаны", ctx.exception.detail)

    def test_select_star_allowed_when_flag_true(self):
        self.executor._validate_sql("SELECT * FROM soldier", allow_star=True)

    def test_count_star_allowed_when_star_disallowed(self):
        self.executor._validate_sql("SELECT COUNT(*) FROM soldier", allow_star=False)

    def test_game_hidden_references_blocked(self):
        cases = [
            ("SELECT id FROM game_hidden.soldier", False),
            ('SELECT id FROM "game_hidden"."soldier"', False),
            ("SELECT id FROM soldier JOIN game_hidden.military_unit u ON true", False),
            (
                "CREATE OR REPLACE FUNCTION leak() RETURNS int AS $$ "
                "BEGIN RETURN (SELECT id FROM game_hidden.soldier LIMIT 1); END; $$ LANGUAGE plpgsql;",
                True,
            ),
        ]
        for query, allow_ddl in cases:
            with self.subTest(query=query, allow_ddl=allow_ddl):
                with self.assertRaises(HTTPException) as ctx:
                    self.executor._validate_sql(query, allow_ddl=allow_ddl, allow_star=True)
                self.assertEqual(ctx.exception.status_code, 400)
                self.assertNotIn("game_hidden", ctx.exception.detail.lower())

    def test_serialize_sql_value_reexported(self):
        from src.utils.sql_executor import serialize_sql_value

        self.assertIs(serialize_sql_value, dml_checker.serialize_sql_value)


class _FakeAsyncpgError(Exception):
    def __init__(self, message: str, sqlstate: str | None = None):
        super().__init__(message)
        self.message = message
        if sqlstate is not None:
            self.sqlstate = sqlstate


class _FakeWrappedError(Exception):
    def __init__(self, text: str, sqlstate: str | None = None, cause: BaseException | None = None):
        super().__init__(text)
        if sqlstate is not None:
            self.sqlstate = sqlstate
        if cause is not None:
            self.__cause__ = cause


class _AsyncContextManager:
    def __init__(self, conn):
        self._conn = conn

    async def __aenter__(self):
        return self._conn

    async def __aexit__(self, exc_type, exc, tb):
        return False


class TestSQLExecutorErrorSanitization(unittest.IsolatedAsyncioTestCase):
    async def test_execute_sql_sanitizes_insufficient_privilege_error(self):
        cause = _FakeAsyncpgError("permission denied for table decision", sqlstate="42501")
        orig = _FakeWrappedError(
            "<class 'asyncpg.exceptions.InsufficientPrivilegeError'>: permission denied for table decision",
            sqlstate="42501",
            cause=cause,
        )
        stmt_err = StatementError("err", "SELECT * FROM decision", {}, orig)

        conn = AsyncMock()
        conn.execute = AsyncMock(side_effect=[None, None, stmt_err])

        executor = SQLExecutor.__new__(SQLExecutor)
        executor.transaction_engine = MagicMock()
        executor.transaction_engine.begin.return_value = _AsyncContextManager(conn)

        with self.assertRaises(HTTPException) as ctx:
            await executor.execute_sql("SELECT * FROM decision", allow_star=True)

        self.assertEqual(ctx.exception.status_code, 400)
        self.assertEqual(ctx.exception.detail, "Недостаточно прав для выполнения операции")
        self.assertNotIn("asyncpg", ctx.exception.detail.lower())
        self.assertNotIn("<class", ctx.exception.detail.lower())
        executed_sql = [str(call.args[0]) for call in conn.execute.await_args_list]
        self.assertEqual(executed_sql[0], "SET TRANSACTION READ ONLY")
        self.assertEqual(executed_sql[1], "SET LOCAL statement_timeout TO 5000")

    async def test_execute_sql_uses_readonly_transaction_and_search_path(self):
        fake_result = MagicMock()
        fake_result.returns_rows = True
        fake_result.keys.return_value = ["d", "eff"]
        fake_result.fetchall.return_value = [(date(1941, 6, 22), Decimal("85.5"))]

        conn = AsyncMock()
        conn.execute = AsyncMock(side_effect=[None, None, None, fake_result])

        executor = SQLExecutor.__new__(SQLExecutor)
        executor.transaction_engine = MagicMock()
        executor.transaction_engine.begin.return_value = _AsyncContextManager(conn)

        res = await executor.execute_sql("SELECT d, eff FROM soldier", schema="game_hidden")
        self.assertEqual(
            res,
            {
                "columns": ["d", "eff"],
                "data": [["1941-06-22", 85.5]],
                "display_data": [["1941-06-22", "85.5"]],
                "row_count": 1,
            },
        )
        executed_sql = [str(call.args[0]) for call in conn.execute.await_args_list]
        self.assertEqual(
            executed_sql[:3],
            [
                "SET TRANSACTION READ ONLY",
                "SET LOCAL statement_timeout TO 5000",
                "SET LOCAL search_path TO game_hidden",
            ],
        )

    async def test_execute_sql_rejects_disallowed_schema(self):
        executor = SQLExecutor.__new__(SQLExecutor)
        for bad_schema in ("pg_catalog", "information_schema", "public; DROP TABLE soldier"):
            with self.subTest(schema=bad_schema):
                with self.assertRaises(ValueError):
                    await executor.execute_sql("SELECT id FROM soldier", schema=bad_schema)

    async def test_execute_reference_sql_readonly_and_allows_star(self):
        fake_result = MagicMock()
        fake_result.returns_rows = True
        fake_result.keys.return_value = ["id", "eff"]
        fake_result.fetchall.return_value = [(1, Decimal("90.0"))]

        conn = AsyncMock()
        conn.execute = AsyncMock(side_effect=[None, None, None, fake_result])

        executor = SQLExecutor.__new__(SQLExecutor)
        executor.transaction_engine = MagicMock()
        executor.transaction_engine.begin.return_value = _AsyncContextManager(conn)

        res = await executor.execute_reference_sql(
            "WITH t AS (SELECT id, eff FROM soldier) SELECT * FROM t",
            schema="game_hidden",
        )
        self.assertEqual(
            res,
            {
                "columns": ["id", "eff"],
                "data": [[1, 90.0]],
                "display_data": [["1", "90.0"]],
                "row_count": 1,
            },
        )
        executed_sql = [str(call.args[0]) for call in conn.execute.await_args_list]
        self.assertEqual(
            executed_sql[:3],
            [
                "SET TRANSACTION READ ONLY",
                "SET LOCAL statement_timeout TO 5000",
                "SET LOCAL search_path TO game_hidden",
            ],
        )
        with self.assertRaises(ValueError):
            await executor.execute_reference_sql("SELECT 1", schema="evil_schema")

    async def test_has_schema_caches_and_handles_errors_gracefully(self):
        conn_missing = AsyncMock()
        res_missing = MagicMock()
        res_missing.scalar.return_value = None
        conn_missing.execute = AsyncMock(side_effect=[None, None, res_missing])

        executor = SQLExecutor.__new__(SQLExecutor)
        executor.transaction_engine = MagicMock()
        executor.transaction_engine.begin.return_value = _AsyncContextManager(conn_missing)

        self.assertFalse(await executor.has_schema("game_hidden"))
        self.assertFalse(await executor.has_schema("game_hidden"))
        self.assertEqual(executor.transaction_engine.begin.call_count, 1)

        # DB failure returns False without poisoning cache
        executor._schema_cache.clear()
        executor.transaction_engine.begin.side_effect = RuntimeError("db down")
        self.assertFalse(await executor.has_schema("game_hidden"))
        self.assertNotIn("game_hidden", executor._schema_cache)

        # Positive result is cached
        executor.transaction_engine.begin.side_effect = None
        conn_ok = AsyncMock()
        res_ok = MagicMock()
        res_ok.scalar.return_value = 1
        conn_ok.execute = AsyncMock(side_effect=[None, None, res_ok])
        executor.transaction_engine.begin.return_value = _AsyncContextManager(conn_ok)
        self.assertTrue(await executor.has_schema("game_hidden"))
        self.assertTrue(await executor.has_schema("game_hidden"))
        self.assertEqual(executor.transaction_engine.begin.call_count, 3)

    async def test_simulate_ddl_preserves_prefix_and_cleans_raise_error(self):
        # Phase 1 error preserves "Ошибка выполнения DDL:" and cleans stack
        div_zero_cause = _FakeAsyncpgError("division by zero", sqlstate="22012")
        div_zero_orig = _FakeWrappedError(
            "<class 'asyncpg.exceptions.DivisionByZeroError'>: division by zero",
            sqlstate="22012",
            cause=div_zero_cause,
        )
        stmt_err_p1 = StatementError("err", "SELECT 1/0", {}, div_zero_orig)

        conn_p1 = AsyncMock()
        raw_conn_p1 = MagicMock()
        raw_conn_p1.driver_connection = MagicMock()
        raw_conn_p1.driver_connection.execute = AsyncMock(side_effect=stmt_err_p1)
        conn_p1.get_raw_connection = AsyncMock(return_value=raw_conn_p1)

        executor = SQLExecutor.__new__(SQLExecutor)
        executor.transaction_engine = MagicMock()
        executor.transaction_engine.begin.return_value = _AsyncContextManager(conn_p1)

        with self.assertRaises(HTTPException) as ctx:
            await executor.simulate_ddl("SELECT 1/0", "SELECT 1", expect_error=True)

        self.assertEqual(ctx.exception.status_code, 400)
        self.assertTrue(ctx.exception.detail.startswith("Ошибка выполнения DDL:"))
        self.assertIn("division by zero", ctx.exception.detail)
        self.assertNotIn("asyncpg", ctx.exception.detail.lower())
        self.assertNotIn("<class", ctx.exception.detail.lower())

        # Phase 2 P0001 RaiseError returns error_caught=True without class leak
        raise_cause = asyncpg.exceptions.RaiseError("Возраст призывника не может быть меньше 16 лет")
        raise_orig = _FakeWrappedError(
            "<class 'asyncpg.exceptions.RaiseError'>: Возраст призывника не может быть меньше 16 лет",
            sqlstate="P0001",
            cause=raise_cause,
        )
        stmt_err_p2 = StatementError("err", "INSERT INTO soldier ...", {}, raise_orig)

        conn_p2 = AsyncMock()
        raw_conn_p2 = MagicMock()
        raw_conn_p2.driver_connection = MagicMock()
        raw_conn_p2.driver_connection.execute = AsyncMock(return_value=None)
        conn_p2.get_raw_connection = AsyncMock(return_value=raw_conn_p2)
        conn_p2.execute = AsyncMock(side_effect=[None, stmt_err_p2])
        executor.transaction_engine.begin.return_value = _AsyncContextManager(conn_p2)

        res = await executor.simulate_ddl(
            "CREATE OR REPLACE FUNCTION f() RETURNS trigger AS $$ BEGIN END; $$ LANGUAGE plpgsql;",
            "INSERT INTO soldier VALUES (1);",
            expect_error=True,
        )
        self.assertTrue(res["error_caught"])
        self.assertEqual(
            res["data"][0][0],
            "Исключение успешно перехвачено: Возраст призывника не может быть меньше 16 лет",
        )
        self.assertNotIn("asyncpg", res["data"][0][0].lower())
        self.assertNotIn("<class", res["data"][0][0].lower())


if __name__ == "__main__":
    unittest.main()
