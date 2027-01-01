import asyncio
from datetime import date, datetime
from decimal import Decimal
import os
import unittest

from src.schemas.task import (
    DatabaseSchemaNodeColumn,
    DatabaseSchemaResponse,
    SQLQueryOutput,
    SQLResponse,
    TaskSubmissionResult,
    TaskWithStatusResponse,
)
from src.utils.schema_inspector import (
    ANCHOR_POSITIONS,
    DEFAULT_ALLOWED_VALUES,
    DEFAULT_COLUMN_DESCRIPTIONS,
    DEFAULT_TABLE_DESCRIPTIONS,
    SchemaInspector,
)
from src.utils.sql_executor import SQLExecutor, serialize_display_value


def get_game_db_dsn() -> str:
    url = os.getenv("TEST_GAME_DB_URL") or os.getenv("GAME_DATABASE_URL")
    if not url:
        return "postgresql+asyncpg://postgres:postgres@localhost:5430/game_db"
    if "postgres:5432" in url:
        return url.replace("postgres:5432", "localhost:5430")
    return url


class TestSchemaIntrospection(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.dsn = get_game_db_dsn()
        self.inspector = SchemaInspector(self.dsn)

    async def test_inspect_tables_contains_battle_military_unit(self):
        try:
            schema = await self.inspector.get_schema(refresh=True)
        except Exception as e:
            self.skipTest(f"game_db at {self.dsn} is not reachable ({e})")

        self.assertIn("nodes", schema)
        self.assertIn("edges", schema)

        nodes = schema["nodes"]
        edges = schema["edges"]

        node_ids = {n["id"] for n in nodes}
        expected_tables = {
            "battle",
            "battle_enemy_unit",
            "battle_military_unit",
            "enemy_unit",
            "equipment",
            "equipment_assignment",
            "medal",
            "military_service",
            "military_unit",
            "soldier",
            "soldier_medal",
        }
        for tbl in expected_tables:
            self.assertIn(tbl, node_ids, f"Table {tbl} must be present in schema nodes")

        # Verify battle_military_unit structure
        bmu_node = next((n for n in nodes if n["id"] == "battle_military_unit"), None)
        self.assertIsNotNone(bmu_node, "battle_military_unit node must exist")
        col_names = [c["title"] for c in bmu_node["data"]["columns"]]
        self.assertIn("battle_id", col_names)
        self.assertIn("unit_id", col_names)

        # Verify foreign keys for battle_military_unit
        bmu_edges = [
            e for e in edges
            if e["source"] == "battle_military_unit" or e["target"] == "battle_military_unit"
        ]
        self.assertGreaterEqual(len(bmu_edges), 2, "battle_military_unit must have edges to battle and military_unit")

        targets_or_sources = {
            e["target"] if e["source"] == "battle_military_unit" else e["source"]
            for e in bmu_edges
        }
        self.assertIn("battle", targets_or_sources)
        self.assertIn("military_unit", targets_or_sources)

    async def test_all_nodes_have_valid_coordinates(self):
        try:
            schema = await self.inspector.get_schema()
        except Exception as e:
            self.skipTest(f"game_db at {self.dsn} is not reachable ({e})")

        nodes = schema["nodes"]
        for node in nodes:
            pos = node["position"]
            self.assertIsInstance(pos["x"], (int, float))
            self.assertIsInstance(pos["y"], (int, float))

    async def test_cache_reuse(self):
        try:
            schema1 = await self.inspector.get_schema()
            schema2 = await self.inspector.get_schema(refresh=False)
        except Exception as e:
            self.skipTest(f"game_db at {self.dsn} is not reachable ({e})")

        self.assertIs(schema1, schema2, "Repeated call without refresh must return cached object")

    async def test_equipment_audit_gated_by_mission_id_and_include_audit(self):
        try:
            default_schema = await self.inspector.get_schema(refresh=True)
        except Exception as e:
            self.skipTest(f"game_db at {self.dsn} is not reachable ({e})")

        m0_schema = await self.inspector.get_schema(mission_id=0)
        m2_schema = await self.inspector.get_schema(mission_id=2)
        m5_schema = await self.inspector.get_schema(mission_id=5)
        audit_schema = await self.inspector.get_schema(include_audit=True)

        self.assertNotIn("equipment_audit", {n["id"] for n in default_schema["nodes"]})
        self.assertNotIn("equipment_audit", {n["id"] for n in m0_schema["nodes"]})
        self.assertNotIn("equipment_audit", {n["id"] for n in m2_schema["nodes"]})

        m5_nodes = {n["id"]: n for n in m5_schema["nodes"]}
        self.assertIn("equipment_audit", m5_nodes)
        self.assertIn("equipment_audit", {n["id"] for n in audit_schema["nodes"]})

        ea_node = m5_nodes["equipment_audit"]
        self.assertIn("журнал аудита", ea_node["data"]["description"])
        col_names = [c["title"] for c in ea_node["data"]["columns"]]
        self.assertEqual(col_names, ["id", "item_name", "added_at"])
        self.assertEqual(ea_node["position"], ANCHOR_POSITIONS["equipment_audit"])
        self.assertNotEqual(ea_node["position"], ANCHOR_POSITIONS["equipment"])

        # Re-checking default cache must not leak equipment_audit after mission_id=5 call
        default_again = await self.inspector.get_schema()
        self.assertNotIn("equipment_audit", {n["id"] for n in default_again["nodes"]})

        # refresh=True must clear all cached mission entries so no stale schemas linger
        refreshed = await self.inspector.get_schema(refresh=True)
        self.assertEqual(len(self.inspector._cache), 1)
        self.assertIs(refreshed, await self.inspector.get_schema(refresh=False))

    def test_d1_descriptions_fixed_and_audit_preserved(self):
        self.assertEqual(
            DEFAULT_TABLE_DESCRIPTIONS["battle_enemy_unit"],
            "участие вражеских подразделений в битвах",
        )
        self.assertEqual(
            DEFAULT_TABLE_DESCRIPTIONS["enemy_unit"],
            "вражеские подразделения",
        )
        self.assertIn("журнал аудита", DEFAULT_TABLE_DESCRIPTIONS["equipment_audit"])
        self.assertEqual(
            DEFAULT_COLUMN_DESCRIPTIONS["military_service"]["unit_id"],
            "ссылка на подразделение",
        )
        self.assertEqual(
            DEFAULT_COLUMN_DESCRIPTIONS["enemy_unit"]["commander"],
            "имя командира",
        )
        self.assertIn("id", DEFAULT_COLUMN_DESCRIPTIONS["equipment_audit"])
        self.assertNotIn(
            "противник",
            DEFAULT_ALLOWED_VALUES[("military_unit", "unit_type")],
        )

    def test_d2_anchor_positions_do_not_overlap(self):
        items = list(ANCHOR_POSITIONS.items())
        for i in range(len(items)):
            name_a, pos_a = items[i]
            for j in range(i + 1, len(items)):
                name_b, pos_b = items[j]
                dx = abs(pos_a["x"] - pos_b["x"])
                dy = abs(pos_a["y"] - pos_b["y"])
                self.assertTrue(
                    dx >= 380 or dy >= 320,
                    f"Nodes {name_a} {pos_a} and {name_b} {pos_b} are too close (dx={dx}, dy={dy})",
                )
        bmu = ANCHOR_POSITIONS["battle_military_unit"]
        soldier = ANCHOR_POSITIONS["soldier"]
        eq_assign = ANCHOR_POSITIONS["equipment_assignment"]
        eq = ANCHOR_POSITIONS["equipment"]
        ea = ANCHOR_POSITIONS["equipment_audit"]
        self.assertTrue(abs(bmu["x"] - soldier["x"]) >= 380 or abs(bmu["y"] - soldier["y"]) >= 320)
        self.assertTrue(abs(bmu["x"] - eq_assign["x"]) >= 380 or abs(bmu["y"] - eq_assign["y"]) >= 320)
        self.assertGreater(ea["x"], eq["x"])

    async def test_d2_edges_use_facing_handles(self):
        try:
            schema = await self.inspector.get_schema(refresh=True, mission_id=0)
        except Exception as e:
            self.skipTest(f"game_db at {self.dsn} is not reachable ({e})")

        pos_by_id = {n["id"]: n["position"] for n in schema["nodes"]}
        self.assertGreater(len(schema["edges"]), 0)
        saw_left = False
        saw_right = False
        for edge in schema["edges"]:
            src_x = pos_by_id[edge["source"]]["x"]
            tgt_x = pos_by_id[edge["target"]]["x"]
            if src_x > tgt_x + 40:
                saw_left = True
                self.assertTrue(
                    edge["sourceHandle"].startswith("source-left:"),
                    f"Expected source-left handle for {edge}",
                )
                self.assertTrue(
                    edge["targetHandle"].startswith("target-right:"),
                    f"Expected target-right handle for {edge}",
                )
            else:
                saw_right = True
                self.assertTrue(
                    edge["sourceHandle"].startswith("source:"),
                    f"Expected source handle for {edge}",
                )
                self.assertTrue(
                    edge["targetHandle"].startswith("target:"),
                    f"Expected target handle for {edge}",
                )
        self.assertTrue(saw_left, "Expected at least one right-to-left FK edge using facing handles")
        self.assertTrue(saw_right, "Expected at least one left-to-right FK edge using facing handles")

    async def test_d3_mission_scoping_and_game_hidden_excluded(self):
        try:
            m1_schema = await self.inspector.get_schema(refresh=True, mission_id=1)
            m5_schema = await self.inspector.get_schema(mission_id=5)
        except Exception as e:
            self.skipTest(f"game_db at {self.dsn} is not reachable ({e})")

        m1_ids = {n["id"] for n in m1_schema["nodes"]}
        m5_ids = {n["id"] for n in m5_schema["nodes"]}
        self.assertNotIn("equipment_audit", m1_ids)
        self.assertNotIn("schema_migrations", m1_ids)
        self.assertIn("equipment_audit", m5_ids)
        self.assertNotIn("schema_migrations", m5_ids)
        for nid in m1_ids | m5_ids:
            self.assertNotIn("game_hidden", nid)

    async def test_d3_mission3_empty_and_populated_without_game_db(self):
        # Unreachable DSN proves mission 3/4 introspect catalog_model instead of game_db
        offline_inspector = SchemaInspector("postgresql+asyncpg://nobody:bad@127.0.0.1:1/none")

        empty = await offline_inspector.get_schema(mission_id=3, task_id=1, setup_statements=[])
        self.assertEqual(empty["nodes"], [])
        self.assertEqual(empty["edges"], [])
        self.assertIsNone(empty.get("sandbox_access"))

        setup_3_5 = [
            "CREATE SCHEMA podpolye",
            """CREATE TABLE podpolye.depots(
                depot_id integer PRIMARY KEY,
                depot_name varchar(40) NOT NULL,
                sector char(1) NOT NULL,
                capacity_t integer
            )""",
            "ALTER TABLE podpolye.depots ADD CONSTRAINT depots_sector_chk CHECK (sector IN ('A','B','C','D'))",
        ]
        m3_5 = await offline_inspector.get_schema(mission_id=3, task_id=5, setup_statements=setup_3_5)
        nodes = {n["id"]: n for n in m3_5["nodes"]}
        self.assertEqual(set(nodes.keys()), {"podpolye.depots"})
        cols = {c["title"]: c for c in nodes["podpolye.depots"]["data"]["columns"]}
        self.assertTrue(cols["depot_id"]["is_pk"])
        self.assertFalse(cols["depot_id"]["is_nullable"])
        self.assertTrue(cols["capacity_t"]["is_nullable"])
        self.assertEqual(cols["sector"]["allowed_values"], ["A", "B", "C", "D"])
        self.assertIn("varchar(40)", cols["depot_name"]["type"])
        self.assertIn("char(1)", cols["sector"]["type"])

        # Same mission_id & task_id=None with different setup_statements must not collide in cache
        setup_3_8 = setup_3_5 + [
            "CREATE TABLE podpolye.sectors(sector char(1) PRIMARY KEY, title varchar(30) NOT NULL)",
            "ALTER TABLE podpolye.depots ADD CONSTRAINT depots_sector_fk FOREIGN KEY (sector) REFERENCES podpolye.sectors(sector) ON DELETE RESTRICT",
            """CREATE TABLE podpolye.movements(
                move_id integer PRIMARY KEY,
                depot_id integer NOT NULL REFERENCES podpolye.depots(depot_id) ON DELETE CASCADE,
                at_date date NOT NULL DEFAULT current_date,
                tons integer
            )""",
        ]
        m3_a = await offline_inspector.get_schema(mission_id=3, setup_statements=setup_3_5)
        m3_b = await offline_inspector.get_schema(mission_id=3, setup_statements=setup_3_8)
        self.assertEqual(len(m3_a["nodes"]), 1)
        self.assertEqual(len(m3_b["nodes"]), 3)
        self.assertGreaterEqual(len(m3_b["edges"]), 2)
        b_nodes = {n["id"]: n for n in m3_b["nodes"]}
        move_cols = {c["title"]: c for c in b_nodes["podpolye.movements"]["data"]["columns"]}
        self.assertTrue(move_cols["depot_id"]["is_fk"])
        self.assertEqual(move_cols["at_date"]["default_value"], "current_date")
        validated = DatabaseSchemaResponse.model_validate(m3_b)
        self.assertEqual(len(validated.nodes), 3)

    async def test_d3_mission4_sandbox_access_without_game_db(self):
        offline_inspector = SchemaInspector("postgresql+asyncpg://nobody:bad@127.0.0.1:1/none")
        setup_4_5 = [
            "CREATE SCHEMA podpolye",
            """CREATE TABLE podpolye.depots(
                depot_id integer PRIMARY KEY,
                depot_name varchar(40) NOT NULL,
                sector char(1) NOT NULL,
                capacity_t integer
            )""",
            """CREATE TABLE podpolye.safehouses(
                house_id integer PRIMARY KEY,
                code_name varchar(20) NOT NULL,
                street varchar(40) NOT NULL,
                keeper varchar(20) NOT NULL,
                sector char(1) NOT NULL,
                is_burnt boolean NOT NULL DEFAULT false
            )""",
            "CREATE ROLE commanders",
            "CREATE ROLE scouts",
            "CREATE ROLE spies",
            "CREATE ROLE grisha LOGIN",
            "GRANT scouts TO grisha WITH ADMIN OPTION",
            "GRANT USAGE ON SCHEMA podpolye TO commanders, scouts, spies",
            "GRANT SELECT, INSERT ON podpolye.depots TO scouts",
            "GRANT SELECT ON podpolye.safehouses TO commanders WITH GRANT OPTION",
            "GRANT SELECT (house_id, sector) ON podpolye.safehouses TO spies",
            "ALTER TABLE podpolye.safehouses ENABLE ROW LEVEL SECURITY",
            "CREATE POLICY house_cmd ON podpolye.safehouses FOR ALL TO commanders USING (true) WITH CHECK (true)",
            "CREATE POLICY house_open ON podpolye.safehouses FOR SELECT TO spies USING (is_burnt = false)",
            "ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts",
        ]
        schema = await offline_inspector.get_schema(mission_id=4, task_id=5, setup_statements=setup_4_5)
        nodes = {n["id"]: n for n in schema["nodes"]}
        self.assertEqual(set(nodes.keys()), {"podpolye.depots", "podpolye.safehouses"})
        self.assertIn("RLS", nodes["podpolye.safehouses"]["data"]["description"])

        access = schema.get("sandbox_access")
        self.assertIsNotNone(access)
        roles = {r["name"]: r for r in access["roles"]}
        self.assertEqual(set(roles.keys()), {"commanders", "scouts", "spies", "grisha"})
        self.assertTrue(roles["grisha"]["login"])
        self.assertFalse(roles["scouts"]["login"])
        self.assertIn(
            {"member": "grisha", "role": "scouts", "admin_option": True},
            access["memberships"],
        )
        self.assertTrue(
            any(
                g["schema"] == "podpolye" and g["grantee"] == "scouts" and "USAGE" in g["privileges"]
                for g in access["schema_grants"]
            )
        )
        self.assertTrue(
            any(
                g["table"] == "podpolye.safehouses"
                and g["grantee"] == "commanders"
                and "SELECT" in g["privileges"]
                and "SELECT" in g["grantable"]
                for g in access["table_grants"]
            )
        )
        self.assertIn(
            {
                "table": "podpolye.safehouses",
                "column": "house_id",
                "grantee": "spies",
                "privilege": "SELECT",
            },
            access["column_grants"],
        )
        self.assertTrue(
            any(
                dp["schema"] == "podpolye"
                and dp["object_type"] == "TABLES"
                and dp["grantee"] == "scouts"
                and dp["privilege"] == "SELECT"
                for dp in access["default_privs"]
            )
        )
        policies = {p["name"]: p for p in access["policies"]}
        self.assertIn("house_open", policies)
        self.assertEqual(policies["house_open"]["command"], "SELECT")
        self.assertEqual(policies["house_open"]["roles"], ["spies"])
        self.assertIn("is_burnt", policies["house_open"]["using"])
        self.assertEqual(policies["house_cmd"]["with_check"], "true")

        validated = DatabaseSchemaResponse.model_validate(schema)
        self.assertIsNotNone(validated.sandbox_access)

    async def test_d4_constraints_defaults_and_allowed_values(self):
        try:
            schema = await self.inspector.get_schema(refresh=True, mission_id=5)
        except Exception as e:
            self.skipTest(f"game_db at {self.dsn} is not reachable ({e})")

        nodes = {n["id"]: n for n in schema["nodes"]}
        soldier_cols = {c["title"]: c for c in nodes["soldier"]["data"]["columns"]}
        self.assertTrue(soldier_cols["id"]["is_pk"])
        self.assertFalse(soldier_cols["id"]["is_fk"])
        self.assertFalse(soldier_cols["id"]["is_nullable"])
        self.assertTrue(soldier_cols["gender"]["is_nullable"])
        self.assertEqual(set(soldier_cols["gender"]["allowed_values"]), {"мужской", "женский"})
        self.assertEqual(
            set(soldier_cols["status"]["allowed_values"]),
            {"жив", "убит", "пропал без вести", "ранен"},
        )

        ms_cols = {c["title"]: c for c in nodes["military_service"]["data"]["columns"]}
        self.assertTrue(ms_cols["id"]["is_pk"])
        self.assertTrue(ms_cols["soldier_id"]["is_fk"])
        self.assertTrue(ms_cols["unit_id"]["is_fk"])
        self.assertIn("nextval", ms_cols["id"]["default_value"])

        ea_cols = {c["title"]: c for c in nodes["equipment_audit"]["data"]["columns"]}
        self.assertEqual(ea_cols["added_at"]["default_value"], "CURRENT_DATE")

        mu_cols = {c["title"]: c for c in nodes["military_unit"]["data"]["columns"]}
        self.assertIn("пехота", mu_cols["unit_type"]["allowed_values"])
        self.assertIn("танковые войска", mu_cols["unit_type"]["allowed_values"])

        eq_cols = {c["title"]: c for c in nodes["equipment"]["data"]["columns"]}
        self.assertIn("танки", eq_cols["equipment_type"]["allowed_values"])
        self.assertIn("оружие", eq_cols["equipment_type"]["allowed_values"])

        battle_cols = {c["title"]: c for c in nodes["battle"]["data"]["columns"]}
        self.assertEqual(
            set(battle_cols["importance_level"]["allowed_values"]),
            {"стратегическая", "фронтовая", "тактическая"},
        )

        enemy_cols = {c["title"]: c for c in nodes["enemy_unit"]["data"]["columns"]}
        self.assertIn("танковая", enemy_cols["unit_type"]["allowed_values"])
        self.assertIn("пехотная", enemy_cols["unit_type"]["allowed_values"])

        validated = DatabaseSchemaResponse.model_validate(schema)
        self.assertEqual(len(validated.nodes), len(schema["nodes"]))

    def test_u5_serialize_display_value_and_pydantic_schemas(self):
        self.assertIsNone(serialize_display_value(None))
        self.assertEqual(serialize_display_value(True), "true")
        self.assertEqual(serialize_display_value(False), "false")
        self.assertEqual(serialize_display_value(Decimal("1.50")), "1.50")
        self.assertEqual(serialize_display_value(Decimal("24.00")), "24.00")
        self.assertEqual(serialize_display_value(date(1943, 1, 12)), "1943-01-12")
        self.assertEqual(
            serialize_display_value(datetime(1943, 1, 12, 9, 30, 0)),
            "1943-01-12T09:30:00",
        )
        self.assertEqual(serialize_display_value(42), "42")
        self.assertEqual(serialize_display_value("Привет "), "Привет ")

        task_resp = TaskWithStatusResponse(
            task_id=1,
            mission_id=0,
            title="t",
            description="d",
            is_solved=False,
            has_clue1=False,
            has_clue2=False,
            previous={},
            next={},
        )
        self.assertEqual(task_resp.clue_cost, 0)
        self.assertEqual(task_resp.expected_result_cost, 0)

        out = SQLQueryOutput(columns=["a"], data=[[1.5]], row_count=1, display_data=[["1.50"]])
        self.assertFalse(out.is_status)
        self.assertEqual(out.display_data, [["1.50"]])

        resp = SQLResponse(columns=["Статус операции"], data=[["OK"]], row_count=1, is_status=True)
        self.assertTrue(resp.is_status)

        sub = TaskSubmissionResult(
            was_solved_before=False,
            points_earned=10,
            points_penalty=0,
            message="ok",
            is_correct=True,
            awarded_achievements=[],
            current_points=10,
            columns=["a"],
            data=[[1.5]],
            display_data=[["1.50"]],
            is_status=False,
        )
        self.assertEqual(sub.display_data, [["1.50"]])
        self.assertFalse(sub.is_status)

        col = DatabaseSchemaNodeColumn(
            title="id",
            type="bigint",
            is_pk=True,
            is_fk=False,
            is_nullable=False,
            default_value=None,
            allowed_values=None,
        )
        self.assertTrue(col.is_pk)

    async def test_u5_u6_sql_executor_display_data_and_is_status_live(self):
        executor = SQLExecutor(self.dsn)
        try:
            res = await executor.execute_sql(
                "SELECT 1.50::numeric(10,2) AS a, 24.00::numeric(10,2) AS b, "
                "NULL::text AS c, TRUE AS d, FALSE AS e, DATE '1943-01-12' AS f"
            )
        except Exception as e:
            await executor.engine.dispose()
            await executor.transaction_engine.dispose()
            self.skipTest(f"game_db at {self.dsn} is not reachable ({e})")

        try:
            self.assertEqual(res["data"], [[1.5, 24.0, None, True, False, "1943-01-12"]])
            self.assertEqual(
                res["display_data"],
                [["1.50", "24.00", None, "true", "false", "1943-01-12"]],
            )
            self.assertFalse(res.get("is_status", False))

            ref = await executor.execute_reference_sql(
                "SELECT 1.50::numeric(10,2) AS a", schema="public"
            )
            self.assertEqual(ref["data"], [[1.5]])
            self.assertEqual(ref["display_data"], [["1.50"]])
            self.assertFalse(ref.get("is_status", False))

            ddl_sim = await executor.execute_sql(
                "CREATE OR REPLACE FUNCTION qa_tmp_noop() RETURNS INT AS $$ BEGIN RETURN 1; END; $$ LANGUAGE plpgsql;",
                allow_ddl_simulation=True,
            )
            self.assertTrue(ddl_sim["is_status"])
            self.assertEqual(len(ddl_sim["display_data"]), 1)

            upd = await executor.simulate_update(
                "UPDATE soldier SET status = status WHERE id = -999999"
            )
            self.assertTrue(upd["is_status"])
            self.assertEqual(upd["display_data"], [["Симуляция UPDATE успешно выполнена", "0"]])

            ddl_rows = await executor.simulate_ddl(
                "CREATE OR REPLACE FUNCTION qa_tmp_num() RETURNS NUMERIC(10,2) AS $$ BEGIN RETURN 1.50; END; $$ LANGUAGE plpgsql;",
                test_query="SELECT qa_tmp_num() AS val;",
                preview_user_queries=True,
            )
            self.assertEqual(ddl_rows["data"], [[1.5]])
            self.assertEqual(ddl_rows["display_data"], [["1.50"]])
            self.assertFalse(ddl_rows.get("is_status", False))
            self.assertEqual(ddl_rows["test_output"]["display_data"], [["1.50"]])
            self.assertFalse(ddl_rows["test_output"].get("is_status", False))

            ddl_err = await executor.simulate_ddl(
                "CREATE OR REPLACE FUNCTION qa_tmp_err() RETURNS VOID AS $$ BEGIN RAISE EXCEPTION 'boom'; END; $$ LANGUAGE plpgsql;",
                test_cases=[{"name": "err", "sql": "SELECT qa_tmp_err();", "expect_error": True}],
                preview_user_queries=True,
            )
            self.assertTrue(ddl_err["is_status"])
            self.assertTrue(ddl_err["test_output"]["is_status"])
            self.assertEqual(len(ddl_err["test_output"]["display_data"]), 1)
        finally:
            await executor.engine.dispose()
            await executor.transaction_engine.dispose()

    async def test_api_get_database_schema_mission_scoping_and_sandbox_setup(self):
        from types import SimpleNamespace
        from unittest.mock import AsyncMock, MagicMock, patch
        from src.api.task import get_database_schema

        offline_inspector = SchemaInspector("postgresql+asyncpg://nobody:bad@127.0.0.1:1/none")
        mock_repo = MagicMock()

        with (
            patch("src.api.task.TaskRepository", return_value=mock_repo),
            patch("src.api.task.schema_inspector", offline_inspector),
        ):
            # Mission 3.1: empty setup -> empty nodes/edges without touching game_db
            mock_repo.get_task_info = AsyncMock(
                return_value=SimpleNamespace(expected_result={"mode": "model", "setup": []})
            )
            m3_1 = await get_database_schema(refresh=False, mission_id=3, task_id=1, db=AsyncMock())
            self.assertEqual(m3_1["nodes"], [])
            self.assertEqual(m3_1["edges"], [])
            mock_repo.get_task_info.assert_awaited_once_with(3, 1)

            # Mission 4.5: loads setup statements & returns sandbox_access without touching game_db
            setup_4 = [
                "CREATE SCHEMA podpolye",
                "CREATE TABLE podpolye.depots (depot_id integer PRIMARY KEY, sector char(1) NOT NULL)",
                "CREATE ROLE scouts",
                "GRANT USAGE ON SCHEMA podpolye TO scouts",
                "GRANT SELECT ON podpolye.depots TO scouts",
            ]
            mock_repo.get_task_info = AsyncMock(
                return_value=SimpleNamespace(expected_result={"mode": "model", "setup": setup_4})
            )
            m4 = await get_database_schema(refresh=False, mission_id=4, task_id=5, db=AsyncMock())
            self.assertEqual({n["id"] for n in m4["nodes"]}, {"podpolye.depots"})
            self.assertIsNotNone(m4.get("sandbox_access"))
            self.assertEqual([r["name"] for r in m4["sandbox_access"]["roles"]], ["scouts"])

        # Missions 0 and 5 forward mission_id / task_id without calling TaskRepository
        spy_inspector = MagicMock()
        spy_inspector.get_schema = AsyncMock(return_value={"nodes": [], "edges": []})
        with (
            patch("src.api.task.TaskRepository") as mock_repo_cls,
            patch("src.api.task.schema_inspector", spy_inspector),
        ):
            await get_database_schema(refresh=True, mission_id=0, task_id=2, db=AsyncMock())
            spy_inspector.get_schema.assert_awaited_with(refresh=True, mission_id=0, task_id=2)
            await get_database_schema(refresh=False, mission_id=5, task_id=4, db=AsyncMock())
            spy_inspector.get_schema.assert_awaited_with(refresh=False, mission_id=5, task_id=4)
            mock_repo_cls.assert_not_called()

    async def test_game_hidden_excluded_from_live_inspector_and_readonly_for_sql_runner(self):
        import asyncpg

        try:
            schema = await self.inspector.get_schema(refresh=True)
        except Exception as e:
            self.skipTest(f"game_db at {self.dsn} is not reachable ({e})")

        node_ids = {n["id"] for n in schema["nodes"]}
        for nid in node_ids:
            self.assertNotIn("game_hidden", nid)

        # Verify sql_runner read-only access on game_hidden using configured GAME_DATABASE_URL
        dsn = self.dsn.replace("postgresql+asyncpg://", "postgresql://")
        conn = None
        try:
            conn = await asyncpg.connect(dsn, timeout=3)
        except Exception as e:
            self.skipTest(f"sql_runner DSN not reachable ({e})")
        try:
            cnt = await conn.fetchval("SELECT COUNT(*) FROM game_hidden.soldier")
            self.assertGreater(cnt, 1000)
            current_user = await conn.fetchval("SELECT current_user")
            if current_user == "sql_runner":
                with self.assertRaises(asyncpg.InsufficientPrivilegeError):
                    await conn.execute(
                        "INSERT INTO game_hidden.medal (id, medal_name, establishment_date) VALUES (99999, 'x', '1945-01-01')"
                    )
        finally:
            await conn.close()


if __name__ == "__main__":
    unittest.main()
