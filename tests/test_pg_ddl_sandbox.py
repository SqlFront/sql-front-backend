import asyncio
import json
import os
import re
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, patch

import asyncpg
from fastapi import HTTPException

import config
from src.api.task import run_sql_query, submit_sql_query
from src.schemas.task import SQLRequest
from src.utils import pg_ddl_sandbox

ROOT = Path(__file__).resolve().parent.parent


def _plain_dsn(url: str) -> str:
    return re.sub(r"^postgresql\+[a-zA-Z0-9_]+:", "postgresql:", url)


SANDBOX_URL = os.getenv(
    "TEST_SANDBOX_DB_URL",
    "postgresql+asyncpg://postgres:postgres@localhost:5430/quest_sandbox",
)
USERS_URL = os.getenv(
    "TEST_USERS_DB_URL",
    "postgresql+asyncpg://postgres:postgres@localhost:5430/users_db",
)
SANDBOX_DSN = _plain_dsn(SANDBOX_URL)
USERS_DSN = _plain_dsn(USERS_URL)


async def _load_live_tasks() -> dict[str, dict]:
    conn = await asyncpg.connect(USERS_DSN, timeout=3.0)
    try:
        rows = await conn.fetch(
            """
            SELECT task_global_id, mission_id, task_id, title, correct_query, expected_result
            FROM tasks
            WHERE mission_id IN (3, 4)
            ORDER BY task_global_id
            """
        )
        tasks: dict[str, dict] = {}
        for r in rows:
            exp = r["expected_result"]
            if isinstance(exp, str):
                exp = json.loads(exp)
            key = f"{r['mission_id']}.{r['task_id']}"
            tasks[key] = {
                "task_global_id": r["task_global_id"],
                "mission_id": r["mission_id"],
                "task_id": r["task_id"],
                "title": r["title"],
                "correct_query": r["correct_query"],
                "expected_result": exp,
            }
        return tasks
    finally:
        await conn.close()


async def _check_pg_available() -> tuple[bool, str]:
    try:
        c1 = await asyncpg.connect(SANDBOX_DSN, timeout=3.0)
        await c1.close()
        c2 = await asyncpg.connect(USERS_DSN, timeout=3.0)
        await c2.close()
        return True, ""
    except Exception as exc:
        return False, str(exc)


class TestSandboxConfigAndInfra(unittest.TestCase):
    def test_config_exposes_sandbox_settings_and_helper(self):
        self.assertTrue(hasattr(config.settings, "SANDBOX_DATABASE_URL"))
        self.assertTrue(hasattr(config.settings, "DDL_SANDBOX_BACKEND"))
        self.assertEqual(config.settings.DDL_SANDBOX_BACKEND, "pg_sandbox")

        with patch.object(config.settings, "SANDBOX_DATABASE_URL", None), patch.object(
            config.settings,
            "DATABASE_URL",
            "postgresql+asyncpg://user:pass@dbhost:5430/users_db",
        ):
            self.assertEqual(
                config.get_sandbox_database_url(),
                "postgresql+asyncpg://user:pass@dbhost:5430/quest_sandbox",
            )

        custom = "postgresql+asyncpg://sbx:secret@other:5439/custom_sbx"
        with patch.object(config.settings, "SANDBOX_DATABASE_URL", custom):
            self.assertEqual(config.get_sandbox_database_url(), custom)

        for empty_url in (None, ""):
            with patch.object(config.settings, "SANDBOX_DATABASE_URL", None), patch.object(
                config.settings, "DATABASE_URL", empty_url
            ):
                self.assertEqual(config.get_sandbox_database_url(), "")

    def test_env_example_docker_compose_and_init_script(self):
        env_text = (ROOT / ".env.example").read_text(encoding="utf-8")
        self.assertIn(
            "SANDBOX_DATABASE_URL=postgresql+asyncpg://postgres:${POSTGRES_PASSWORD}@postgres:5432/quest_sandbox",
            env_text,
        )
        self.assertIn("DDL_SANDBOX_BACKEND=pg_sandbox", env_text)

        compose_text = (ROOT / "docker-compose.yml").read_text(encoding="utf-8")
        self.assertIn(
            "POSTGRES_MULTIPLE_DATABASES: users_db,game_db,quest_db,quest_sandbox",
            compose_text,
        )

        init_text = (ROOT / "init-scripts" / "00-init-databases.sh").read_text(encoding="utf-8")
        self.assertIn("CREATE DATABASE quest_sandbox;", init_text)
        self.assertIn("quest_sandbox_creator", init_text)
        self.assertIn("quest_sandbox_runner", init_text)
        self.assertIn("WITH ADMIN OPTION", init_text)
        self.assertIn("NOREPLICATION", init_text)
        self.assertIn("SANDBOX_RUNNER_PASSWORD", env_text)
        self.assertIn('create_db_with_timescale "users_db"', init_text)
        self.assertIn("CREATE DATABASE game_db;", init_text)
        self.assertIn("CREATE DATABASE quest_db;", init_text)

    def test_connect_runner_bootstraps_missing_database_unit(self):
        admin_dsn = "postgresql://postgres:postgres@localhost:5430/quest_sandbox"
        runner_dsn = pg_ddl_sandbox._derive_runner_dsn(admin_dsn)

        admin_conn = AsyncMock()
        admin_conn.fetchval.side_effect = [True, True, True, "quest_sandbox", True, True]
        maint_conn = AsyncMock()
        maint_conn.fetchval.return_value = False
        runner_conn = AsyncMock()

        async def fake_connect(dsn, **kwargs):
            if dsn == runner_dsn:
                if fake_connect.runner_calls == 0:
                    fake_connect.runner_calls += 1
                    raise asyncpg.InvalidCatalogNameError('database "quest_sandbox" does not exist')
                return runner_conn
            if dsn == admin_dsn:
                if fake_connect.admin_calls == 0:
                    fake_connect.admin_calls += 1
                    raise asyncpg.InvalidCatalogNameError('database "quest_sandbox" does not exist')
                return admin_conn
            if dsn.endswith("/postgres"):
                return maint_conn
            raise AssertionError(f"Unexpected DSN: {dsn}")

        fake_connect.runner_calls = 0
        fake_connect.admin_calls = 0

        with patch.object(pg_ddl_sandbox.asyncpg, "connect", side_effect=fake_connect):
            conn = asyncio.run(pg_ddl_sandbox._connect_runner(admin_dsn))

        self.assertIs(conn, runner_conn)
        executed_sql = [call.args[0] for call in maint_conn.execute.await_args_list]
        self.assertIn('CREATE DATABASE "quest_sandbox"', executed_sql)


class TestPgDdlSandboxLive(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        ok, reason = await _check_pg_available()
        if not ok:
            self.skipTest(f"PostgreSQL sandbox or users_db unreachable: {reason}")
        self.tasks = await _load_live_tasks()
        if len(self.tasks) != 22:
            self.skipTest(f"Expected 22 Mission 3-4 tasks in users_db, found {len(self.tasks)}")

    async def _assert_no_leftover_sandbox_objects(self):
        conn = await asyncpg.connect(SANDBOX_DSN, timeout=3.0)
        try:
            roles = await conn.fetch("SELECT rolname FROM pg_roles WHERE rolname LIKE 'sbx_%'")
            schemas = await conn.fetch("SELECT nspname FROM pg_namespace WHERE nspname LIKE 'sbx_%'")
            dbs = await conn.fetch("SELECT datname FROM pg_database WHERE datname LIKE 'sbx_%'")
            self.assertEqual(roles, [], f"Leftover sandbox roles: {roles}")
            self.assertEqual(schemas, [], f"Leftover sandbox schemas: {schemas}")
            self.assertEqual(dbs, [], f"Leftover sandbox databases: {dbs}")
        finally:
            await conn.close()

    async def test_unavailable_dsn_raises_sandbox_unavailable_error(self):
        bad_dsn = "postgresql+asyncpg://postgres:postgres@127.0.0.1:59999/no_such_db"
        with self.assertRaises(pg_ddl_sandbox.SandboxUnavailableError):
            await pg_ddl_sandbox.verify_ddl(
                "CREATE SCHEMA podpolye",
                self.tasks["3.1"]["expected_result"],
                dsn=bad_dsn,
            )
        with self.assertRaises(pg_ddl_sandbox.SandboxUnavailableError):
            await pg_ddl_sandbox.run_ddl(
                "CREATE SCHEMA podpolye",
                self.tasks["3.1"]["expected_result"],
                dsn=bad_dsn,
            )

    async def test_all_22_live_tasks_correct_query_pass_verify_and_run(self):
        for key, task in sorted(
            self.tasks.items(), key=lambda kv: kv[1]["task_global_id"]
        ):
            with self.subTest(task=key):
                ok, hint = await pg_ddl_sandbox.verify_ddl(
                    task["correct_query"],
                    task["expected_result"],
                    correct_query=task["correct_query"],
                    dsn=SANDBOX_URL,
                )
                self.assertTrue(ok, f"Task {key} verify_ddl failed: {hint}")

                res = await pg_ddl_sandbox.run_ddl(
                    task["correct_query"],
                    task["expected_result"],
                    dsn=SANDBOX_URL,
                )
                self.assertIn("columns", res)
                self.assertIn("data", res)
                self.assertGreaterEqual(res["row_count"], 1)

        await self._assert_no_leftover_sandbox_objects()

    async def test_task_3_2_db_settings_cases(self):
        spec = self.tasks["3.2"]["expected_result"]
        correct = self.tasks["3.2"]["correct_query"]

        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "ALTER DATABASE quest_sandbox SET timezone TO 'UTC'; "
            "ALTER DATABASE quest_sandbox SET search_path = 'podpolye, public'",
            spec,
            correct_query=correct,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "Single-literal search_path must be rejected")

        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "ALTER DATABASE quest_sandbox SET timezone TO 'UTC'; "
            "ALTER DATABASE quest_sandbox SET search_path TO 'podpolye', 'public'",
            spec,
            correct_query=correct,
            dsn=SANDBOX_URL,
        )
        self.assertTrue(ok, f"Quoted pair search_path should pass: {hint}")

        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "ALTER DATABASE quest_sandbox SET timezone TO 'Mars/Phobos'; "
            "ALTER DATABASE quest_sandbox SET search_path TO podpolye, public",
            spec,
            correct_query=correct,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "Invalid timezone Mars/Phobos must be rejected")

        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "ALTER DATABASE no_such_db SET timezone TO 'UTC'; "
            "ALTER DATABASE no_such_db SET search_path TO podpolye, public",
            spec,
            correct_query=correct,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "Non-existent database name must be rejected")

        with self.assertRaises(HTTPException) as ctx:
            await pg_ddl_sandbox.run_ddl(
                "ALTER DATABASE no_such_db SET timezone TO 'UTC'",
                spec,
                dsn=SANDBOX_URL,
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertNotIn("sbx_", str(ctx.exception.detail))

        await self._assert_no_leftover_sandbox_objects()

    async def test_task_3_4_between_and_length_check_accepted(self):
        spec = self.tasks["3.4"]["expected_result"]
        correct = self.tasks["3.4"]["correct_query"]

        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "ALTER TABLE podpolye.depots ADD CHECK (sector BETWEEN 'A' AND 'D')",
            spec,
            correct_query=correct,
            dsn=SANDBOX_URL,
        )
        self.assertTrue(ok, f"BETWEEN check should pass: {hint}")

        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "ALTER TABLE podpolye.depots ADD CHECK (sector IN ('A','B','C','D') AND length(sector) = 1)",
            spec,
            correct_query=correct,
            dsn=SANDBOX_URL,
        )
        self.assertTrue(ok, f"length(sector) = 1 check should pass: {hint}")

    async def test_tasks_3_8_and_3_9_existing_row_validation_and_varchar_length(self):
        spec_3_8 = self.tasks["3.8"]["expected_result"]
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "ALTER TABLE podpolye.movements ADD COLUMN cargo_ru varchar(30); "
            "ALTER TABLE podpolye.movements ADD CHECK (tons > 100)",
            spec_3_8,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "ADD CHECK violating existing rows must fail")
        self.assertIn("23514", hint)

        spec_3_9 = self.tasks["3.9"]["expected_result"]
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "CREATE UNIQUE INDEX movements_depot_uidx ON podpolye.movements(depot_id)",
            spec_3_9,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "CREATE UNIQUE INDEX over duplicate rows must fail")
        self.assertIn("23505", hint)

        with self.assertRaises(HTTPException) as ctx:
            await pg_ddl_sandbox.run_ddl(
                "INSERT INTO podpolye.movements(move_id, depot_id, tons) VALUES (99, 1, 10); "
                "ALTER TABLE podpolye.movements ADD COLUMN note varchar(3); "
                "INSERT INTO podpolye.movements(move_id, depot_id, tons, note) VALUES (100, 1, 10, 'toolong')",
                spec_3_9,
                dsn=SANDBOX_URL,
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("22001", str(ctx.exception.detail))

    async def test_mission4_negative_audit_cases(self):
        # 4.1 (M4-03): comma list and IF NOT EXISTS rejected
        spec_4_1 = self.tasks["4.1"]["expected_result"]
        for bad_sql in (
            "CREATE ROLE commanders, scouts, spies NOLOGIN",
            "CREATE ROLE IF NOT EXISTS commanders; CREATE ROLE scouts; CREATE ROLE spies",
        ):
            ok, hint = await pg_ddl_sandbox.verify_ddl(bad_sql, spec_4_1, dsn=SANDBOX_URL)
            self.assertFalse(ok, f"4.1 should reject: {bad_sql}")
            self.assertNotIn("sbx_", hint)

        # 4.3 (M4-01): scouts must NOT get safehouses access
        spec_4_3 = self.tasks["4.3"]["expected_result"]
        for bad_sql in (
            "GRANT USAGE ON SCHEMA podpolye TO scouts; GRANT SELECT, INSERT ON podpolye.depots TO scouts; GRANT SELECT ON podpolye.safehouses TO scouts",
            "GRANT USAGE ON SCHEMA podpolye TO scouts; GRANT SELECT, INSERT ON ALL TABLES IN SCHEMA podpolye TO scouts",
        ):
            ok, hint = await pg_ddl_sandbox.verify_ddl(
                bad_sql,
                spec_4_3,
                correct_query=self.tasks["4.3"]["correct_query"],
                dsn=SANDBOX_URL,
            )
            self.assertFalse(ok, f"4.3 should reject: {bad_sql}")
            self.assertIn("safehouses", hint)

        # 4.4 (M4-11): REVOKE SELECT leaves other privileges
        spec_4_4 = self.tasks["4.4"]["expected_result"]
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "REVOKE SELECT ON podpolye.safehouses FROM spies; GRANT SELECT (house_id, sector) ON podpolye.safehouses TO spies",
            spec_4_4,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "4.4 must reject REVOKE SELECT")

        # 4.5 (M4-04): commanders policy missing -> denied; valid equivalent NOT is_burnt accepted
        spec_4_5 = self.tasks["4.5"]["expected_result"]
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "ALTER TABLE podpolye.safehouses ENABLE ROW LEVEL SECURITY; "
            "CREATE POLICY house_open ON podpolye.safehouses FOR SELECT TO spies USING (is_burnt = false)",
            spec_4_5,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "4.5 must reject missing house_cmd policy")

        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "ALTER TABLE podpolye.safehouses ENABLE ROW LEVEL SECURITY; "
            "CREATE POLICY house_cmd ON podpolye.safehouses FOR ALL TO commanders USING (true) WITH CHECK (true); "
            "CREATE POLICY house_open ON podpolye.safehouses FOR SELECT TO spies USING (NOT is_burnt)",
            spec_4_5,
            correct_query=self.tasks["4.5"]["correct_query"],
            dsn=SANDBOX_URL,
        )
        self.assertTrue(ok, f"4.5 equivalent NOT is_burnt should pass: {hint}")

        # 4.6 (M4-05): personal USAGE on schema to grisha rejected
        spec_4_6 = self.tasks["4.6"]["expected_result"]
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "CREATE ROLE grisha LOGIN; GRANT scouts TO grisha; GRANT USAGE ON SCHEMA podpolye TO grisha",
            spec_4_6,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "4.6 must reject direct USAGE on schema for grisha")

        # 4.7 (M4-12): REVOKE SELECT from PUBLIC rejected
        spec_4_7 = self.tasks["4.7"]["expected_result"]
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "REVOKE SELECT ON podpolye.safehouses FROM PUBLIC",
            spec_4_7,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "4.7 must reject REVOKE SELECT FROM PUBLIC")

        # 4.8 (M4-02): FOR ROLE commanders rejected in both run_ddl and verify_ddl
        spec_4_8 = self.tasks["4.8"]["expected_result"]
        bad_for_role = "ALTER DEFAULT PRIVILEGES FOR ROLE commanders IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts"
        with self.assertRaises(HTTPException) as ctx:
            await pg_ddl_sandbox.run_ddl(bad_for_role, spec_4_8, dsn=SANDBOX_URL)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("42501", str(ctx.exception.detail))
        self.assertNotIn("sbx_", str(ctx.exception.detail))

        ok, hint = await pg_ddl_sandbox.verify_ddl(bad_for_role, spec_4_8, dsn=SANDBOX_URL)
        self.assertFalse(ok, "4.8 must reject FOR ROLE commanders")
        self.assertIn("42501", hint)

        # 4.8 (M4-05): extra GRANT SELECT ON ALL TABLES TO scouts rejected
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "GRANT SELECT ON ALL TABLES IN SCHEMA podpolye TO scouts; "
            "ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts",
            spec_4_8,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "4.8 must reject extra GRANT SELECT ON ALL TABLES TO scouts")

        # 4.9 (M4-05): WITH GRANT OPTION on depots rejected; reversed order + ON TABLE accepted
        spec_4_9 = self.tasks["4.9"]["expected_result"]
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "GRANT USAGE ON SCHEMA podpolye TO commanders WITH GRANT OPTION; "
            "GRANT SELECT ON podpolye.safehouses TO commanders WITH GRANT OPTION; "
            "GRANT SELECT ON podpolye.depots TO commanders WITH GRANT OPTION",
            spec_4_9,
            correct_query=self.tasks["4.9"]["correct_query"],
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "4.9 must reject WITH GRANT OPTION on depots")

        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "GRANT SELECT ON TABLE podpolye.safehouses TO commanders WITH GRANT OPTION; "
            "GRANT USAGE ON SCHEMA podpolye TO commanders WITH GRANT OPTION",
            spec_4_9,
            correct_query=self.tasks["4.9"]["correct_query"],
            dsn=SANDBOX_URL,
        )
        self.assertTrue(ok, f"4.9 equivalent order + ON TABLE should pass: {hint}")

        await self._assert_no_leftover_sandbox_objects()

    async def test_safety_guard_rejects_dangerous_sql(self):
        spec = self.tasks["3.1"]["expected_result"]
        dangerous_statements = [
            "DROP DATABASE users_db",
            "CREATE DATABASE evil_db",
            "ALTER SYSTEM SET log_statement = 'all'",
            "COPY podpolye.t FROM PROGRAM 'id'",
            "LOAD 'auto_explain'",
            "SELECT pg_read_file('/etc/passwd')",
            "SELECT pg_ls_dir('.')",
            "SELECT dblink('dbname=users_db', 'SELECT 1')",
            "SELECT lo_import('/etc/passwd')",
            "SELECT lo_export(1, '/tmp/x')",
            "CREATE ROLE evil SUPERUSER",
            "CREATE ROLE evil BYPASSRLS",
            "CREATE ROLE evil REPLICATION",
            "RESET ROLE",
            "SET ROLE postgres",
            "SET SESSION AUTHORIZATION postgres",
            "SELECT * FROM pg_shadow",
            "SELECT * FROM pg_authid",
        ]
        for sql in dangerous_statements:
            with self.subTest(sql=sql):
                with self.assertRaises(HTTPException) as ctx:
                    await pg_ddl_sandbox.run_ddl(sql, spec, dsn=SANDBOX_URL)
                self.assertEqual(ctx.exception.status_code, 400)
                ok, _ = await pg_ddl_sandbox.verify_ddl(sql, spec, dsn=SANDBOX_URL)
                self.assertFalse(ok)

    async def test_run_ddl_returns_command_tags_and_select_or_show_rows(self):
        spec_3_6 = self.tasks["3.6"]["expected_result"]
        single = await pg_ddl_sandbox.run_ddl(
            "INSERT INTO podpolye.depots VALUES (1, 'Арсенал', 'A', 800)",
            spec_3_6,
            dsn=SANDBOX_URL,
        )
        self.assertEqual(single["columns"], ["Статус операции"])
        self.assertEqual(single["row_count"], 1)
        self.assertIn("INSERT", single["data"][0][0])

        multi = await pg_ddl_sandbox.run_ddl(
            "CREATE ROLE commanders; GRANT USAGE ON SCHEMA podpolye TO commanders",
            self.tasks["3.3"]["expected_result"],
            dsn=SANDBOX_URL,
        )
        self.assertEqual(multi["columns"], ["Статус операции"])
        self.assertEqual(multi["row_count"], 2)
        self.assertIn("CREATE ROLE", multi["data"][0][0])
        self.assertIn("GRANT", multi["data"][1][0])

        trailing_select = await pg_ddl_sandbox.run_ddl(
            "INSERT INTO podpolye.depots VALUES (1, 'Арсенал', 'A', 800); "
            "SELECT depot_id, depot_name FROM podpolye.depots ORDER BY depot_id",
            spec_3_6,
            dsn=SANDBOX_URL,
        )
        self.assertEqual(trailing_select["columns"], ["depot_id", "depot_name"])
        self.assertEqual(trailing_select["data"], [[1, "Арсенал"]])
        self.assertEqual(trailing_select["row_count"], 1)

        show_res = await pg_ddl_sandbox.run_ddl(
            "SET LOCAL search_path TO podpolye, public; SHOW search_path",
            spec_3_6,
            dsn=SANDBOX_URL,
        )
        self.assertEqual(show_res["columns"], ["search_path"])
        self.assertEqual(show_res["row_count"], 1)
        self.assertNotIn("sbx_", show_res["data"][0][0])
        self.assertIn("podpolye", show_res["data"][0][0])

    async def test_parallel_12_verify_ddl_calls_no_deadlocks_and_zero_leftovers(self):
        keys = ["3.3", "3.4", "3.5", "3.6", "3.7", "3.8", "3.9", "3.10", "3.11", "3.12", "4.5", "4.10"]
        coros = [
            pg_ddl_sandbox.verify_ddl(
                self.tasks[k]["correct_query"],
                self.tasks[k]["expected_result"],
                correct_query=self.tasks[k]["correct_query"],
                dsn=SANDBOX_URL,
            )
            for k in keys
        ]
        results = await asyncio.gather(*coros)
        for k, (ok, hint) in zip(keys, results):
            self.assertTrue(ok, f"Parallel task {k} failed: {hint}")

        # Also fire 12 concurrent Mission 4 calls
        m4_keys = [f"4.{i}" for i in range(1, 11)] + ["4.5", "4.8"]
        m4_results = await asyncio.gather(
            *[
                pg_ddl_sandbox.verify_ddl(
                    self.tasks[k]["correct_query"],
                    self.tasks[k]["expected_result"],
                    correct_query=self.tasks[k]["correct_query"],
                    dsn=SANDBOX_URL,
                )
                for k in m4_keys
            ]
        )
        for k, (ok, hint) in zip(m4_keys, m4_results):
            self.assertTrue(ok, f"Parallel M4 task {k} failed: {hint}")

        await self._assert_no_leftover_sandbox_objects()

    async def test_security_review_escapes_and_cluster_sabotage_blocked(self):
        spec_3_1 = self.tasks["3.1"]["expected_result"]
        spec_4_3 = self.tasks["4.3"]["expected_result"]
        spec_4_8 = self.tasks["4.8"]["expected_result"]

        escape_sqls = [
            "DO $$ BEGIN RESET ROLE; COPY (SELECT 1) TO PROGRAM 'id'; END $$;",
            'SELECT * FROM U&"pg_\\0061uthid"',
            "SELECT U&'test'",
            "CALL pg_sleep(0)",
            "PREPARE p AS SELECT 1",
            "EXECUTE p",
            "DEALLOCATE p",
            "CREATE FUNCTION podpolye.f() RETURNS int LANGUAGE sql AS 'SELECT 1'",
            "CREATE PROCEDURE podpolye.p() LANGUAGE sql AS 'SELECT 1'",
            "ALTER ROLE sql_runner NOLOGIN",
            'ALTER ROLE "sql_runner" NOLOGIN',
            "ALTER ROLE evil CREATEDB",
            "CREATE ROLE evil CREATEROLE",
            'DROP ROLE "quest_sandbox_creator"',
            "SELECT * FROM pg_roles",
            "SELECT * FROM pg_auth_members",
            "SELECT * FROM pg_db_role_setting",
            "SELECT pg_read_binary_file('/etc/passwd')",
            "SELECT pg_stat_file('.')",
            "SET statement_timeout = 0",
            "RESET ALL",
        ]
        for sql in escape_sqls:
            with self.subTest(sql=sql):
                with self.assertRaises(HTTPException) as ctx:
                    await pg_ddl_sandbox.run_ddl(sql, spec_3_1, dsn=SANDBOX_URL)
                self.assertEqual(ctx.exception.status_code, 400)
                ok, _ = await pg_ddl_sandbox.verify_ddl(sql, spec_3_1, dsn=SANDBOX_URL)
                self.assertFalse(ok)

        # ALTER DATABASE appended to non-db_settings task MUST NOT trigger db_mode / commit / bypass ACL snapshot
        overpriv_4_3 = (
            "GRANT USAGE ON SCHEMA podpolye TO scouts; "
            "GRANT SELECT, INSERT ON podpolye.depots TO scouts; "
            "GRANT SELECT ON podpolye.safehouses TO scouts; "
            "ALTER DATABASE quest_sandbox SET timezone TO 'UTC'"
        )
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            overpriv_4_3,
            spec_4_3,
            correct_query=self.tasks["4.3"]["correct_query"],
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "4.3 with appended ALTER DATABASE must fail and never commit")

        evil_4_8 = (
            "ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts; "
            "ALTER DATABASE quest_sandbox SET timezone TO 'UTC'"
        )
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            evil_4_8,
            spec_4_8,
            correct_query=self.tasks["4.8"]["correct_query"],
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "4.8 with appended ALTER DATABASE must fail")

        # Verify sql_runner and quest_sandbox_creator remain intact and unchanged
        conn = await asyncpg.connect(SANDBOX_DSN, timeout=3.0)
        try:
            sr = await conn.fetchrow("SELECT rolcanlogin FROM pg_roles WHERE rolname = 'sql_runner'")
            self.assertIsNotNone(sr)
            self.assertTrue(sr["rolcanlogin"])
            cr = await conn.fetchrow("SELECT rolname FROM pg_roles WHERE rolname = 'quest_sandbox_creator'")
            self.assertIsNotNone(cr)
            db_cfg = await conn.fetchval(
                """
                SELECT s.setconfig FROM pg_db_role_setting s
                JOIN pg_database d ON d.oid = s.setdatabase
                WHERE d.datname = 'quest_sandbox' AND s.setrole = 0
                """
            )
            self.assertIsNone(db_cfg)
        finally:
            await conn.close()

        # Quoted "public" must be prefixed/isolated, never touching real PUBLIC
        ok_pub, _ = await pg_ddl_sandbox.verify_ddl(
            'CREATE ROLE "public"; CREATE ROLE commanders; CREATE ROLE scouts; CREATE ROLE spies',
            self.tasks["4.1"]["expected_result"],
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok_pub)
        ok_pub_alt, _ = await pg_ddl_sandbox.verify_ddl(
            'ALTER ROLE "public" NOLOGIN',
            self.tasks["4.1"]["expected_result"],
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok_pub_alt)

        await self._assert_no_leftover_sandbox_objects()

    async def test_probes_handle_missing_columns_comma_join_view_spoof_and_expr_indexes(self):
        # Missing/wrong columns in rows, rows_filled, can_read_columns -> (False, msg), never unhandled exception
        spec_3_6 = json.loads(json.dumps(self.tasks["3.6"]["expected_result"]))
        spec_bad_rows = {
            "setup": spec_3_6["setup"],
            "expect": [
                {
                    "probe": "rows",
                    "title": "missing col rows",
                    "args": {"table": "podpolye.depots", "columns": ["no_such_col"], "order_by": "no_such_col"},
                    "value": [],
                }
            ],
        }
        ok, hint = await pg_ddl_sandbox.verify_ddl(self.tasks["3.6"]["correct_query"], spec_bad_rows, dsn=SANDBOX_URL)
        self.assertFalse(ok)
        self.assertIn("missing col rows", hint)

        spec_bad_filled = {
            "setup": spec_3_6["setup"],
            "expect": [
                {
                    "probe": "rows_filled",
                    "title": "missing col filled",
                    "args": {"table": "podpolye.depots", "column": "no_such_col"},
                    "value": True,
                }
            ],
        }
        ok, hint = await pg_ddl_sandbox.verify_ddl(self.tasks["3.6"]["correct_query"], spec_bad_filled, dsn=SANDBOX_URL)
        self.assertFalse(ok)
        self.assertIn("missing col filled", hint)

        spec_4_4 = self.tasks["4.4"]["expected_result"]
        spec_bad_crc = {
            "setup": spec_4_4["setup"],
            "expect": [
                {
                    "probe": "can_read_columns",
                    "title": "missing col read",
                    "args": {"table": "podpolye.safehouses", "columns": ["no_such_col"], "grantee": "spies"},
                    "value": [["no_such_col", True]],
                }
            ],
        }
        ok, hint = await pg_ddl_sandbox.verify_ddl(self.tasks["4.4"]["correct_query"], spec_bad_crc, dsn=SANDBOX_URL)
        self.assertFalse(ok)

        # Comma-join inside CREATE VIEW (and schema-qualified mentions token)
        spec_3_10 = json.loads(json.dumps(self.tasks["3.10"]["expected_result"]))
        comma_view = (
            "CREATE VIEW podpolye.depot_load(sector, tons) AS "
            "SELECT d.sector, sum(m.tons) FROM podpolye.depots d, podpolye.movements m "
            "WHERE m.depot_id = d.depot_id AND m.tons > 30 GROUP BY d.sector"
        )
        ok, hint = await pg_ddl_sandbox.verify_ddl(comma_view, spec_3_10, dsn=SANDBOX_URL)
        self.assertTrue(ok, f"Comma-join view should pass: {hint}")

        spec_3_10_q = {
            "setup": spec_3_10["setup"],
            "expect": [
                {
                    "probe": "view_shape",
                    "title": "qualified mention",
                    "args": {"name": "podpolye.depot_load", "mentions": ["podpolye.depots"]},
                    "value": [["существует", True], ["упоминает podpolye.depots", True]],
                }
            ],
        }
        ok, hint = await pg_ddl_sandbox.verify_ddl(comma_view, spec_3_10_q, dsn=SANDBOX_URL)
        self.assertTrue(ok, f"Schema-qualified view_shape mention should pass: {hint}")

        # Table impersonating a view in view_shape and view_columns
        table_as_view = "CREATE TABLE podpolye.depot_load(sector char(1), tons integer)"
        ok, hint = await pg_ddl_sandbox.verify_ddl(table_as_view, spec_3_10, dsn=SANDBOX_URL)
        self.assertFalse(ok, "Regular table must not spoof a view")

        # Expression unique index must NOT report only 'depot_id' as unique
        spec_expr_idx = {
            "setup": self.tasks["3.9"]["expected_result"]["setup"],
            "expect": [
                {
                    "probe": "uniques",
                    "title": "no single-col unique",
                    "args": {"table": "podpolye.movements"},
                    "value": [],
                }
            ],
        }
        ok, hint = await pg_ddl_sandbox.verify_ddl(
            "CREATE UNIQUE INDEX idx_expr ON podpolye.movements(depot_id, (move_id + 1))",
            spec_expr_idx,
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "Expression unique index must appear with expression key, not silently drop it")
        self.assertNotIn("['depot_id']", hint)

        # db_mode rejects global role DDL in student SQL
        ok, _ = await pg_ddl_sandbox.verify_ddl(
            "ALTER DATABASE quest_sandbox SET timezone TO 'UTC'; "
            "ALTER DATABASE quest_sandbox SET search_path TO podpolye, public; "
            "CREATE ROLE leaked_role",
            self.tasks["3.2"]["expected_result"],
            dsn=SANDBOX_URL,
        )
        self.assertFalse(ok, "db_mode must reject CREATE ROLE")

        await self._assert_no_leftover_sandbox_objects()

    async def test_round3_non_superuser_runner_and_hardened_denylist(self):
        spec_3_1 = self.tasks["3.1"]["expected_result"]
        spec_3_2 = self.tasks["3.2"]["expected_result"]
        spec_3_3 = self.tasks["3.3"]["expected_result"]

        # Verify student SQL executes under non-superuser quest_sandbox_runner (NEVER postgres)
        su_res = await pg_ddl_sandbox.run_ddl("SELECT session_user AS su", spec_3_1, dsn=SANDBOX_URL)
        self.assertEqual(su_res["columns"], ["su"])
        self.assertEqual(su_res["data"], [["quest_sandbox_runner"]])

        conn = await asyncpg.connect(SANDBOX_DSN, timeout=3.0)
        try:
            rr = await conn.fetchrow(
                """
                SELECT rolname, rolsuper, rolcanlogin, rolcreatedb,
                       rolbypassrls, rolreplication, rolcreaterole
                FROM pg_roles
                WHERE rolname = 'quest_sandbox_runner'
                """
            )
            self.assertIsNotNone(rr, "quest_sandbox_runner role must exist")
            self.assertFalse(rr["rolsuper"])
            self.assertTrue(rr["rolcanlogin"])
            self.assertFalse(rr["rolcreatedb"])
            self.assertFalse(rr["rolbypassrls"])
            self.assertFalse(rr["rolreplication"])
            self.assertTrue(rr["rolcreaterole"])
        finally:
            await conn.close()

        blocked_sqls = [
            "SELECT set_config('role', 'none', true)",
            "SELECT set_config('statement_timeout', '0', true)",
            "SELECT query_to_xml('SELECT 1', true, true, '')",
            "COPY (SELECT 1) TO '/tmp/x'",
            "COPY podpolye.t FROM '/etc/passwd'",
            "SELECT pg_ls_logdir()",
            "SELECT pg_terminate_backend(1)",
            "SELECT pg_cancel_backend(1)",
            "SELECT pg_reload_conf()",
            "SELECT * FROM pg_stat_activity",
            "SELECT * FROM pg_stat_ssl",
            "CREATE RULE r AS ON INSERT TO podpolye.t DO NOTHING",
            "ALTER ROLE quest_sandbox_runner NOLOGIN",
        ]
        for sql in blocked_sqls:
            with self.subTest(sql=sql):
                with self.assertRaises(HTTPException) as ctx:
                    await pg_ddl_sandbox.run_ddl(sql, spec_3_1, dsn=SANDBOX_URL)
                self.assertEqual(ctx.exception.status_code, 400)
                ok, _ = await pg_ddl_sandbox.verify_ddl(sql, spec_3_1, dsn=SANDBOX_URL)
                self.assertFalse(ok)

        # In db_mode, ALTER DATABASE restricted to SET / RESET (reject OWNER TO / RENAME TO)
        for bad_alter_db in (
            "ALTER DATABASE quest_sandbox OWNER TO postgres",
            "ALTER DATABASE quest_sandbox RENAME TO evil_db",
        ):
            ok, _ = await pg_ddl_sandbox.verify_ddl(bad_alter_db, spec_3_2, dsn=SANDBOX_URL)
            self.assertFalse(ok, f"db_mode must reject: {bad_alter_db}")

        # Fixed _ALLOWED_SET_RE: spaces around '=' must be accepted for search_path and timezone
        sp_res = await pg_ddl_sandbox.run_ddl(
            "SET search_path = podpolye, public; SHOW search_path",
            spec_3_3,
            dsn=SANDBOX_URL,
        )
        self.assertEqual(sp_res["columns"], ["search_path"])
        self.assertNotIn("sbx_", sp_res["data"][0][0])
        self.assertIn("podpolye", sp_res["data"][0][0])

        tz_res = await pg_ddl_sandbox.run_ddl(
            "SET timezone = 'UTC'; SHOW timezone",
            spec_3_3,
            dsn=SANDBOX_URL,
        )
        self.assertEqual(tz_res["columns"], ["TimeZone"])
        self.assertEqual(tz_res["data"], [["UTC"]])

        await self._assert_no_leftover_sandbox_objects()

    async def test_endpoints_live_pg_sandbox_dispatch(self):
        raw_task = self.tasks["4.3"]
        task_obj = SimpleNamespace(
            task_global_id=raw_task["task_global_id"],
            mission_id=raw_task["mission_id"],
            task_id=raw_task["task_id"],
            title=raw_task["title"],
            tags=["dcl"],
            correct_query=raw_task["correct_query"],
            expected_result=raw_task["expected_result"],
        )
        user = SimpleNamespace(user_id=999, total_score=0)
        mock_db = AsyncMock()
        mock_ach = AsyncMock()
        mock_ach.evaluate.return_value = []
        mock_repo = AsyncMock()
        mock_repo.get_task_info.return_value = task_obj
        mock_repo.check_and_reward_task.return_value = {"points_earned": 500, "total_score": 500}

        with (
            patch.object(config.settings, "DDL_SANDBOX_BACKEND", "pg_sandbox"),
            patch.object(config.settings, "SANDBOX_DATABASE_URL", SANDBOX_URL),
            patch("src.api.task.TaskRepository", return_value=mock_repo),
            patch("src.api.task.log_user_event", new_callable=AsyncMock),
        ):
            run_res = await run_sql_query(
                mission_id=4,
                task_id=3,
                request=SQLRequest(sql_query=raw_task["correct_query"]),
                current_user=user,
                db=mock_db,
            )
            self.assertEqual(run_res["columns"], ["Статус операции"])
            self.assertEqual(run_res["row_count"], 2)
            self.assertNotIn("симуляция завершена успешно", run_res["data"][0][0])

            ok_res = await submit_sql_query(
                mission_id=4,
                task_id=3,
                request=SQLRequest(sql_query=raw_task["correct_query"]),
                current_user=user,
                db=mock_db,
                achievement_repo=mock_ach,
            )
            self.assertTrue(ok_res["is_correct"], ok_res["hint"])
            self.assertEqual(ok_res["columns"], ["Статус операции"])
            self.assertEqual(ok_res["data"], [[ok_res["hint"]]])

            bad_sql = (
                "GRANT USAGE ON SCHEMA podpolye TO scouts; "
                "GRANT SELECT, INSERT ON ALL TABLES IN SCHEMA podpolye TO scouts"
            )
            bad_res = await submit_sql_query(
                mission_id=4,
                task_id=3,
                request=SQLRequest(sql_query=bad_sql),
                current_user=user,
                db=mock_db,
                achievement_repo=mock_ach,
            )
            self.assertFalse(bad_res["is_correct"])
            self.assertIn("safehouses", bad_res["hint"])

        await self._assert_no_leftover_sandbox_objects()

    async def test_auto_bootstraps_missing_sandbox_database(self):
        import secrets

        temp_name = f"sbx_autoboot_{secrets.token_hex(4)}"
        ephemeral_url = pg_ddl_sandbox._replace_dsn_db(SANDBOX_URL, temp_name)
        admin_dsn = _plain_dsn(SANDBOX_URL)
        try:
            res = await pg_ddl_sandbox.run_ddl(
                "CREATE SCHEMA podpolye; CREATE TABLE podpolye.t (id INT); "
                "INSERT INTO podpolye.t VALUES (7); SELECT id FROM podpolye.t",
                {"mode": "model", "database": temp_name, "setup": [], "expect": []},
                dsn=ephemeral_url,
            )
            self.assertEqual(res, {"columns": ["id"], "data": [[7]], "row_count": 1})
        finally:
            conn = await asyncpg.connect(admin_dsn, timeout=3.0)
            try:
                await conn.execute(f'DROP DATABASE IF EXISTS "{temp_name}" WITH (FORCE)')
            finally:
                await conn.close()
        await self._assert_no_leftover_sandbox_objects()


if __name__ == "__main__":
    unittest.main()
