import unittest
from fastapi import HTTPException
from src.utils.sql_executor import SQLExecutor


class TestSQLExecutorDDLValidation(unittest.TestCase):
    def setUp(self):
        # We don't connect to the DB in unit test for _validate_sql
        self.executor = SQLExecutor.__new__(SQLExecutor)

    def test_ddl_disallowed_by_default(self):
        query = "CREATE OR REPLACE FUNCTION test_func() RETURNS INT AS $$ BEGIN RETURN 1; END; $$ LANGUAGE plpgsql;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_ddl=False)
        self.assertEqual(ctx.exception.status_code, 400)

    def test_ddl_allowed_function(self):
        query = "CREATE OR REPLACE FUNCTION get_enlistment_age(p_soldier_id INT) RETURNS INT AS $$ BEGIN RETURN 18; END; $$ LANGUAGE plpgsql;"
        # Should not raise exception
        self.executor._validate_sql(query, allow_ddl=True)

    def test_ddl_allowed_procedure(self):
        query = "CREATE OR REPLACE PROCEDURE transfer_soldier(p_soldier_id INT, p_new_unit_id INT) AS $$ BEGIN UPDATE military_service SET unit_id = p_new_unit_id WHERE soldier_id = p_soldier_id; END; $$ LANGUAGE plpgsql;"
        # Should not raise exception
        self.executor._validate_sql(query, allow_ddl=True)

    def test_ddl_allowed_trigger(self):
        query = "CREATE TRIGGER after_equipment_insert AFTER INSERT ON equipment FOR EACH ROW EXECUTE FUNCTION log_equipment();"
        # Should not raise exception
        self.executor._validate_sql(query, allow_ddl=True)

    def test_ddl_forbidden_system_table(self):
        query = "CREATE OR REPLACE FUNCTION leak() RETURNS INT AS $$ BEGIN SELECT * FROM pg_shadow; RETURN 1; END; $$ LANGUAGE plpgsql;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_ddl=True)
        self.assertEqual(ctx.exception.status_code, 400)

    def test_ddl_forbidden_drop_database(self):
        query = "DROP DATABASE game_db;"
        with self.assertRaises(HTTPException) as ctx:
            self.executor._validate_sql(query, allow_ddl=True)
        self.assertEqual(ctx.exception.status_code, 400)

    def test_reveal_expected_ddl(self):
        from src.api.task import _reveal_expected
        from types import SimpleNamespace
        task = SimpleNamespace(expected_result={
            "mode": "ddl",
            "columns": ["age"],
            "data": [[18]],
            "test_query": "SELECT 18;"
        })
        revealed = _reveal_expected(task)
        self.assertEqual(revealed["columns"], ["age"])
        self.assertEqual(revealed["data"], [[18]])

    def test_reveal_expected_ddl_expect_error_no_placeholder(self):
        from src.api.task import _reveal_expected
        from types import SimpleNamespace
        task = SimpleNamespace(expected_result={
            "mode": "ddl",
            "expect_error": True,
            "test_query": "INSERT INTO soldier VALUES (1);"
        })
        revealed = _reveal_expected(task)
        self.assertEqual(revealed["columns"], ["Результат"])
        self.assertIn("Исключение успешно перехвачено", revealed["data"][0][0])

    def test_validate_debug_statement_blocks_forbidden_targets(self):
        for stmt in (
            "SELECT * FROM pg_shadow",
            "SELECT * FROM users",
            "SELECT version()",
            "DROP DATABASE game_db",
            "CALL dblink('host=x', 'SELECT 1')",
            "INSERT INTO users (id) VALUES (1)",
        ):
            with self.assertRaises(HTTPException, msg=stmt):
                self.executor._validate_debug_statement(stmt)

        # Allowed game debug statements
        for ok_stmt in (
            "SELECT * FROM soldier WHERE id = 1",
            "SELECT * FROM equipment_audit",
            "CALL transfer_soldier(1, 2)",
            "INSERT INTO equipment (id, unit_id, equipment_type, item_name, quantity, last_replenishment) VALUES (9999, 1, 't', 'x', 1, CURRENT_DATE)",
        ):
            self.executor._validate_debug_statement(ok_stmt)

    def test_set_config_blocked_across_dql_debug_and_ddl(self):
        # DQL
        with self.assertRaises(HTTPException) as ctx1:
            self.executor._validate_sql("SELECT set_config('statement_timeout', '0', false)")
        self.assertEqual(ctx1.exception.status_code, 400)

        # Debug CALL
        with self.assertRaises(HTTPException) as ctx2:
            self.executor._validate_debug_statement(
                "CALL p(set_config('statement_timeout', '0', true))"
            )
        self.assertEqual(ctx2.exception.status_code, 400)

        # Dollar-quoted PL/pgSQL DDL body
        ddl = (
            "CREATE OR REPLACE FUNCTION f() RETURNS VOID AS $$ "
            "BEGIN PERFORM set_config('statement_timeout', '0', true); END; "
            "$$ LANGUAGE plpgsql;"
        )
        with self.assertRaises(HTTPException) as ctx3:
            self.executor._validate_sql(ddl, allow_ddl=True)
        self.assertEqual(ctx3.exception.status_code, 400)

    def test_call_blocks_quoted_schema_forbidden_tables(self):
        for stmt in (
            'CALL p((SELECT 1 FROM "public"."users"))',
            'CALL p((SELECT 1 FROM "public"."user_events"))',
        ):
            with self.assertRaises(HTTPException, msg=stmt) as ctx:
                self.executor._validate_debug_statement(stmt)
            self.assertEqual(ctx.exception.status_code, 400)

    def test_is_plpgsql_raise_exception_does_not_match_function_named_raise(self):
        import asyncpg

        class _FakePgError(asyncpg.exceptions.PostgresError):
            def __init__(self):
                self.message = "Возраст призывника не может быть меньше 16 лет"
                self.context = "PL/pgSQL function raise_bad_check() line 3 at assignment"
                self.sqlstate = "23514"

            def as_dict(self):
                return {"server_source_function": "ExecEval"}

        fake = _FakePgError()
        is_raise, _ = self.executor._is_plpgsql_raise_exception(
            fake, expected_substring="Возраст призывника не может быть меньше 16 лет"
        )
        self.assertFalse(is_raise)




class TestCatalogModelMultilineDDL(unittest.TestCase):
    def test_split_statements_alter_database_without_semicolon(self):
        from src.utils.catalog_model import split_statements
        sql = (
            "alter database quest_sandbox set timezone to 'UTC'\n"
            "alter database quest_sandbox set search_path to podpolye, public"
        )
        stmts = split_statements(sql)
        self.assertEqual(len(stmts), 2)
        self.assertEqual(stmts[0], "alter database quest_sandbox set timezone to 'UTC'")
        self.assertEqual(stmts[1], "alter database quest_sandbox set search_path to podpolye, public")

    def test_verify_multiline_ddl_without_semicolon(self):
        from src.utils.catalog_model import verify
        spec = {
            "mode": "model",
            "setup": ["CREATE SCHEMA podpolye"],
            "expect": [
                {
                    "args": {"db": "quest_sandbox"},
                    "probe": "db_settings",
                    "title": "настройки базы",
                    "value": [["search_path", "podpolye,public"], ["timezone", "UTC"]],
                },
                {
                    "args": {"name": "podpolye"},
                    "probe": "schema_exists",
                    "title": "схема на месте",
                    "value": True,
                },
            ],
            "reveal": "Что проверяется: настройки базы; схема на месте.",
        }
        student_sql = (
            "alter database quest_sandbox set timezone to 'UTC'\n"
            "alter database quest_sandbox set search_path to podpolye, public"
        )
        ok, msg = verify(student_sql, spec)
        self.assertTrue(ok, f"Expected verify() to succeed, got: {msg}")

    def test_split_preserves_parentheses_and_literals(self):
        from src.utils.catalog_model import split_statements
        # Parentheses with newlines inside should not split
        table_sql = (
            "CREATE TABLE podpolye.depots (\n"
            "    depot_id integer PRIMARY KEY,\n"
            "    depot_name varchar(50) NOT NULL\n"
            ")\n"
            "CREATE TABLE podpolye.items (\n"
            "    item_id integer PRIMARY KEY\n"
            ")"
        )
        stmts = split_statements(table_sql)
        self.assertEqual(len(stmts), 2)
        self.assertIn("depot_id integer PRIMARY KEY", stmts[0])
        self.assertIn("item_id integer PRIMARY KEY", stmts[1])

        # String literals with newlines and statement keywords should not split
        comment_sql = (
            "COMMENT ON TABLE podpolye.depots IS 'Line 1\n"
            "CREATE TABLE fake_inside_string (id int)\n"
            "Line 3';"
        )
        stmts = split_statements(comment_sql)
        self.assertEqual(len(stmts), 1)

        # Dollar quoted body with newlines should not split
        func_sql = (
            "CREATE FUNCTION test_fn() RETURNS void AS $$\n"
            "BEGIN\n"
            "    ALTER TABLE t ADD COLUMN c int;\n"
            "END;\n"
            "$$ LANGUAGE plpgsql;"
        )
        stmts = split_statements(func_sql)
        self.assertEqual(len(stmts), 1)

        # Multi-line ALTER TABLE subclauses (ALTER COLUMN / DROP CONSTRAINT) should not split
        alter_sql = (
            "ALTER TABLE podpolye.depots\n"
            "    ALTER COLUMN depot_name DROP NOT NULL"
        )
        stmts = split_statements(alter_sql)
        self.assertEqual(len(stmts), 1)




class TestCatalogModelTypeEquivalenceAndSerial(unittest.TestCase):
    def setUp(self):
        self.spec = {
            "mode": "model",
            "setup": ["CREATE SCHEMA podpolye"],
            "expect": [
                {
                    "args": {"table": "podpolye.depots"},
                    "probe": "columns",
                    "title": "столбцы таблицы складов",
                    "value": [
                        ["depot_id", "integer", None, True, False],
                        ["depot_name", "character varying", 40, True, False],
                        ["sector", "character", 1, True, False],
                        ["capacity_t", "integer", None, False, False],
                    ],
                },
                {
                    "args": {"table": "podpolye.depots"},
                    "probe": "primary_key",
                    "title": "первичный ключ складов",
                    "value": ["depot_id"],
                },
            ],
            "reveal": "Что проверяется: столбцы таблицы складов; первичный ключ складов.",
        }

    def test_verify_integer_primary_key(self):
        from src.utils.catalog_model import verify
        sql = (
            "CREATE TABLE podpolye.depots(\n"
            "    depot_id integer PRIMARY KEY,\n"
            "    depot_name varchar(40) NOT NULL,\n"
            "    sector char(1) NOT NULL,\n"
            "    capacity_t integer\n"
            ");"
        )
        ok, msg = verify(sql, self.spec)
        self.assertTrue(ok, f"Expected verify() with INTEGER PRIMARY KEY to pass, got: {msg}")

    def test_verify_serial_primary_key(self):
        from src.utils.catalog_model import verify
        sql = (
            "CREATE TABLE podpolye.depots(\n"
            "    depot_id serial PRIMARY KEY,\n"
            "    depot_name varchar(40) NOT NULL,\n"
            "    sector char(1) NOT NULL,\n"
            "    capacity_t integer\n"
            ");"
        )
        ok, msg = verify(sql, self.spec)
        self.assertTrue(ok, f"Expected verify() with SERIAL PRIMARY KEY to pass, got: {msg}")

    def test_verify_int_and_int4_primary_key(self):
        from src.utils.catalog_model import verify
        for type_name in ("int", "int4"):
            sql = (
                f"CREATE TABLE podpolye.depots(\n"
                f"    depot_id {type_name} PRIMARY KEY,\n"
                f"    depot_name varchar(40) NOT NULL,\n"
                f"    sector char(1) NOT NULL,\n"
                f"    capacity_t integer\n"
                f");"
            )
            ok, msg = verify(sql, self.spec)
            self.assertTrue(ok, f"Expected verify() with {type_name} PRIMARY KEY to pass, got: {msg}")

    def test_verify_smallserial_and_smallint_primary_key(self):
        from src.utils.catalog_model import verify
        for type_name in ("smallserial", "smallint"):
            sql = (
                f"CREATE TABLE podpolye.depots(\n"
                f"    depot_id {type_name} PRIMARY KEY,\n"
                f"    depot_name varchar(40) NOT NULL,\n"
                f"    sector char(1) NOT NULL,\n"
                f"    capacity_t integer\n"
                f");"
            )
            ok, msg = verify(sql, self.spec)
            self.assertTrue(ok, f"Expected verify() with {type_name} PRIMARY KEY to pass, got: {msg}")

    def test_verify_bigint_spec_equivalences(self):
        from src.utils.catalog_model import verify
        bigint_spec = {
            "mode": "model",
            "setup": ["CREATE SCHEMA podpolye"],
            "expect": [
                {
                    "args": {"table": "podpolye.events"},
                    "probe": "columns",
                    "title": "столбцы таблицы событий",
                    "value": [
                        ["id", "bigint", None, True, False],
                        ["title", "text", None, True, False],
                    ],
                },
                {
                    "args": {"table": "podpolye.events"},
                    "probe": "primary_key",
                    "title": "первичный ключ",
                    "value": ["id"],
                },
            ],
        }
        for type_name in ("bigint", "bigserial", "int8"):
            sql = f"CREATE TABLE podpolye.events(id {type_name} PRIMARY KEY, title text NOT NULL);"
            ok, msg = verify(sql, bigint_spec)
            self.assertTrue(ok, f"Expected verify() with {type_name} to pass for bigint spec, got: {msg}")

    def test_verify_incompatible_type_rejected(self):
        from src.utils.catalog_model import verify
        sql = (
            "CREATE TABLE podpolye.depots(\n"
            "    depot_id text PRIMARY KEY,\n"
            "    depot_name varchar(40) NOT NULL,\n"
            "    sector char(1) NOT NULL,\n"
            "    capacity_t integer\n"
            ");"
        )
        ok, msg = verify(sql, self.spec)
        self.assertFalse(ok, "Expected verify() with text PRIMARY KEY to fail when integer is expected")

    def test_verify_explicit_default_without_serial_rejected(self):
        from src.utils.catalog_model import verify
        sql = (
            "CREATE TABLE podpolye.depots(\n"
            "    depot_id integer DEFAULT 42 PRIMARY KEY,\n"
            "    depot_name varchar(40) NOT NULL,\n"
            "    sector char(1) NOT NULL,\n"
            "    capacity_t integer\n"
            ");"
        )
        ok, msg = verify(sql, self.spec)
        self.assertFalse(ok, "Expected verify() with unexpected explicit DEFAULT to fail")

    def test_types_compatible_helper(self):
        from src.utils.catalog_model import types_compatible
        # Integer group
        for t in ("integer", "int", "serial", "int4", "smallserial", "smallint", "int2"):
            self.assertTrue(types_compatible(t, "integer"))
            self.assertTrue(types_compatible(t, "int"))
        # Bigint group
        for t in ("bigint", "bigserial", "int8"):
            self.assertTrue(types_compatible(t, "bigint"))
            self.assertTrue(types_compatible(t, "int8"))
        # Incompatibilities
        self.assertFalse(types_compatible("bigint", "integer"))
        self.assertFalse(types_compatible("integer", "bigint"))
        self.assertFalse(types_compatible("text", "integer"))


class TestCatalogModelPhaseAFixes(unittest.TestCase):
    def test_search_path_quoted_single_string_rejected_M3_01(self):
        from src.utils.catalog_model import Model, ModelError, verify

        spec = {
            "mode": "model",
            "setup": ["CREATE SCHEMA podpolye"],
            "expect": [
                {
                    "args": {"db": "quest_sandbox"},
                    "probe": "db_settings",
                    "title": "настройки базы",
                    "value": [["search_path", "podpolye,public"], ["timezone", "UTC"]],
                },
            ],
        }
        bad_sql = (
            "ALTER DATABASE quest_sandbox SET timezone TO 'UTC'; "
            "ALTER DATABASE quest_sandbox SET search_path = 'podpolye, public';"
        )
        ok, msg = verify(bad_sql, spec)
        self.assertFalse(ok, "Quoted single string search_path must be rejected")
        self.assertIn("podpolye", msg)

        good_list = (
            "ALTER DATABASE quest_sandbox SET timezone TO 'UTC'; "
            "ALTER DATABASE quest_sandbox SET search_path TO podpolye, public;"
        )
        ok, msg = verify(good_list, spec)
        self.assertTrue(ok, msg)

        good_quoted_items = (
            "ALTER DATABASE quest_sandbox SET timezone TO 'UTC'; "
            "ALTER DATABASE quest_sandbox SET search_path TO 'podpolye', 'public';"
        )
        ok, msg = verify(good_quoted_items, spec)
        self.assertTrue(ok, msg)

        m = Model()
        m.execute("CREATE SCHEMA podpolye")
        m.execute("CREATE TABLE podpolye.depots (depot_id integer PRIMARY KEY)")
        m.execute("SET search_path = 'podpolye, public'")
        self.assertEqual(m.search_path, ["podpolye, public"])
        self.assertEqual(m.qualify("depots"), "podpolye, public.depots")

        m2 = Model()
        m2.execute("SET search_path TO 'podpolye', 'public'")
        self.assertEqual(m2.search_path, ["podpolye", "public"])

        with self.assertRaises(ModelError):
            m2.execute("SET search_path = podpolye public")

    def test_check_between_and_not_between_and_null_M3_02(self):
        from src.utils.catalog_model import Model

        m = Model()
        m.execute("CREATE SCHEMA podpolye")
        m.execute(
            "CREATE TABLE podpolye.depots ("
            "depot_id integer PRIMARY KEY, "
            "sector char(1) NOT NULL, "
            "cap integer, "
            "CHECK (sector BETWEEN 'A' AND 'D'), "
            "CHECK (cap NOT BETWEEN -10 AND -1)"
            ")"
        )
        t = m.tables["podpolye.depots"]
        self.assertTrue(m.would_accept(t, {"depot_id": 1, "sector": "A", "cap": 10})[0])
        self.assertTrue(m.would_accept(t, {"depot_id": 2, "sector": "D", "cap": None})[0])
        self.assertFalse(m.would_accept(t, {"depot_id": 3, "sector": "E", "cap": 10})[0])
        self.assertFalse(m.would_accept(t, {"depot_id": 4, "sector": "a", "cap": 10})[0])
        self.assertFalse(m.would_accept(t, {"depot_id": 5, "sector": "B", "cap": -5})[0])
        self.assertTrue(m.would_accept(t, {"depot_id": 6, "sector": "B", "cap": 0})[0])

    def test_check_scalar_functions_M3_02(self):
        from src.utils.catalog_model import Model, ModelError

        m = Model()
        m.execute("CREATE SCHEMA podpolye")
        m.execute(
            "CREATE TABLE podpolye.depots ("
            "depot_id integer PRIMARY KEY, "
            "sector text NOT NULL CHECK (sector IN ('A','B','C','D') AND length(sector) = 1), "
            "code text CHECK (upper(trim(code)) = code AND char_length(code) >= 2)"
            ")"
        )
        t = m.tables["podpolye.depots"]
        self.assertTrue(m.would_accept(t, {"depot_id": 1, "sector": "A", "code": "AB"})[0])
        self.assertFalse(m.would_accept(t, {"depot_id": 2, "sector": "AA", "code": "AB"})[0])
        self.assertFalse(m.would_accept(t, {"depot_id": 3, "sector": "A", "code": "ab"})[0])
        self.assertFalse(m.would_accept(t, {"depot_id": 4, "sector": "A", "code": "A"})[0])
        self.assertFalse(m.would_accept(t, {"depot_id": 5, "sector": "A", "code": " AB "})[0])

        with self.assertRaises(ModelError):
            m.execute("ALTER TABLE podpolye.depots ADD CHECK (length(no_such_col) = 1)")

        m2 = Model()
        m2.execute(
            "CREATE TABLE t (id int PRIMARY KEY, s text CHECK ("
            "character_length(s) > 0 AND octet_length(s) >= 2 "
            "AND lower(btrim(ltrim(rtrim(s)))) = 'ok'))"
        )
        t2 = m2.tables["public.t"]
        self.assertTrue(m2.would_accept(t2, {"id": 1, "s": "OK"})[0])
        self.assertFalse(m2.would_accept(t2, {"id": 2, "s": "X"})[0])

    def test_alter_database_validates_db_name_and_timezone_M3_02(self):
        from src.utils.catalog_model import Model, ModelError

        m = Model("quest_sandbox")
        with self.assertRaises(ModelError):
            m.execute("ALTER DATABASE no_such_db SET timezone TO 'UTC'")
        with self.assertRaises(ModelError):
            m.execute("ALTER DATABASE quest_sandbox SET timezone TO 'Mars/Phobos'")
        m.execute("ALTER DATABASE quest_sandbox SET timezone TO 'UTC'")
        m.execute("ALTER DATABASE quest_sandbox SET timezone TO 'Europe/Moscow'")
        m.execute("ALTER DATABASE quest_sandbox SET timezone TO '+03:00'")
        self.assertEqual(m.db_settings["quest_sandbox"]["timezone"], "+03:00")

    def test_references_validates_table_columns_and_uniqueness_M3_02(self):
        from src.utils.catalog_model import Model, ModelError

        m = Model()
        m.execute("CREATE SCHEMA podpolye")
        m.execute("CREATE TABLE podpolye.sectors (sector char(1) PRIMARY KEY, title varchar(30) NOT NULL)")
        with self.assertRaises(ModelError):
            m.execute("CREATE TABLE podpolye.d1 (id int PRIMARY KEY, s char(1) REFERENCES podpolye.missing(sector))")
        with self.assertRaises(ModelError):
            m.execute("CREATE TABLE podpolye.d2 (id int PRIMARY KEY, s char(1) REFERENCES podpolye.sectors(nope))")
        with self.assertRaises(ModelError):
            m.execute("CREATE TABLE podpolye.d3 (id int PRIMARY KEY, t varchar(30) REFERENCES podpolye.sectors(title))")

    def test_existing_rows_validated_on_add_check_fk_unique_and_unique_index_M3_08(self):
        from src.utils.catalog_model import Model, ModelError

        m = Model()
        m.execute("CREATE SCHEMA podpolye")
        m.execute("CREATE TABLE podpolye.sectors (sector char(1) PRIMARY KEY)")
        m.execute("INSERT INTO podpolye.sectors VALUES ('A')")
        m.execute("CREATE TABLE podpolye.movements (move_id int PRIMARY KEY, depot_id int, sector char(1), tons int)")
        m.execute("INSERT INTO podpolye.movements VALUES (1, 10, 'Z', -5), (2, 10, 'A', 20)")

        with self.assertRaises(ModelError):
            m.execute("ALTER TABLE podpolye.movements ADD CONSTRAINT chk_pos CHECK (tons > 0)")
        m.execute("ALTER TABLE podpolye.movements ADD CONSTRAINT chk_pos CHECK (tons > 0) NOT VALID")

        with self.assertRaises(ModelError):
            m.execute("ALTER TABLE podpolye.movements ADD CONSTRAINT fk_sec FOREIGN KEY (sector) REFERENCES podpolye.sectors(sector)")
        m.execute("ALTER TABLE podpolye.movements ADD CONSTRAINT fk_sec FOREIGN KEY (sector) REFERENCES podpolye.sectors(sector) NOT VALID")

        with self.assertRaises(ModelError):
            m.execute("ALTER TABLE podpolye.movements ADD CONSTRAINT uq_dep UNIQUE (depot_id)")

        with self.assertRaises(ModelError):
            m.execute("CREATE UNIQUE INDEX idx_dep ON podpolye.movements(depot_id)")

        # Partial unique index does not validate all rows blindly in our model
        m.execute("CREATE UNIQUE INDEX idx_dep_partial ON podpolye.movements(depot_id) WHERE tons > 0")

    def test_varchar_and_char_length_enforced_M3_08(self):
        from src.utils.catalog_model import Model, ModelError

        m = Model()
        m.execute("CREATE TABLE t (id int PRIMARY KEY, code char(1), name varchar(5))")
        with self.assertRaises(ModelError):
            m.execute("INSERT INTO t VALUES (1, 'AB', 'ok')")
        with self.assertRaises(ModelError):
            m.execute("INSERT INTO t VALUES (2, 'A', 'toolong')")
        # Trailing spaces in char(n) are allowed in PostgreSQL
        m.execute("INSERT INTO t VALUES (3, 'A  ', 'hello')")
        self.assertEqual(len(m.tables["public.t"].rows), 1)

    def test_allow_dml_inspection_mode_and_split_view_M3_07(self):
        from src.utils.catalog_model import Model, ModelError, split_statements

        view_sql = (
            "CREATE VIEW podpolye.depot_load(sector, tons) AS\n"
            "SELECT d.sector, sum(m.tons) FROM podpolye.depots d JOIN podpolye.movements m ON m.depot_id = d.depot_id GROUP BY d.sector"
        )
        self.assertEqual(len(split_statements(view_sql)), 1)

        strict = Model()
        strict.execute("CREATE TABLE t (id int PRIMARY KEY)")
        for stmt in ("SELECT * FROM t", "DELETE FROM t", "UPDATE t SET id = 2"):
            with self.assertRaises(ModelError):
                strict.execute(stmt)

        m = Model(allow_dml_inspection=True)
        m.execute("CREATE SCHEMA podpolye")
        m.execute("ALTER DATABASE quest_sandbox SET timezone TO 'UTC'")
        m.execute("SET search_path TO podpolye, public")
        m.execute("CREATE TABLE podpolye.sectors (sector char(1) PRIMARY KEY)")
        m.execute("INSERT INTO podpolye.sectors VALUES ('A'), ('B')")
        m.execute("CREATE TABLE podpolye.depots (depot_id int PRIMARY KEY, sector char(1) REFERENCES podpolye.sectors(sector) ON DELETE RESTRICT, cap int CHECK (cap > 0))")
        m.execute("INSERT INTO podpolye.depots VALUES (1, 'A', 100)")
        m.execute("CREATE TABLE podpolye.movements (move_id int PRIMARY KEY, depot_id int REFERENCES podpolye.depots(depot_id) ON DELETE CASCADE)")
        m.execute("INSERT INTO podpolye.movements VALUES (10, 1)")

        with self.assertRaises(ModelError):
            m.execute("DELETE FROM podpolye.sectors WHERE sector = 'A'")

        with self.assertRaises(ModelError):
            m.execute("UPDATE podpolye.depots SET cap = -1 WHERE depot_id = 1")

        m.execute("UPDATE podpolye.depots SET cap = 200 WHERE depot_id = 1")
        m.execute("SELECT depot_id, cap FROM podpolye.depots WHERE depot_id = 1")
        self.assertEqual(m.last_select_result["columns"], ["depot_id", "cap"])
        self.assertEqual(m.last_select_result["data"], [[1, 200]])

        m.execute("DELETE FROM podpolye.depots WHERE depot_id = 1")
        self.assertEqual(m.tables["podpolye.depots"].rows, [])
        self.assertEqual(m.tables["podpolye.movements"].rows, [])

        m.execute("SHOW search_path")
        self.assertEqual(m.last_select_result["data"], [["podpolye, public"]])
        m.execute("SHOW timezone")
        self.assertEqual(m.last_select_result["data"], [["UTC"]])

        # SHOW search_path / SHOW all must preserve single quoted invalid element distinctly
        m_bad_sp = Model(allow_dml_inspection=True)
        m_bad_sp.execute("SET search_path = 'podpolye, public'")
        m_bad_sp.execute("SHOW search_path")
        self.assertEqual(m_bad_sp.last_select_result["data"], [['"podpolye, public"']])
        m_bad_sp.execute("SHOW all")
        all_map = dict(m_bad_sp.last_select_result["data"])
        self.assertEqual(all_map["search_path"], '"podpolye, public"')

    def test_update_validation_and_atomicity_M3_07(self):
        from src.utils.catalog_model import Model, ModelError

        m = Model(allow_dml_inspection=True)
        m.execute("CREATE TABLE t (id int PRIMARY KEY, cap int CHECK (cap > 0))")
        m.execute("INSERT INTO t VALUES (1, 10), (2, 20)")

        for bad_sql in (
            "UPDATE t SET cap =",
            "UPDATE t SET cap = cap + 10",
            "UPDATE t SET cap = 10 20",
            "UPDATE t SET cap = 5 WHERE no_such_col = 1",
        ):
            with self.assertRaises(ModelError, msg=bad_sql):
                m.execute(bad_sql)

        # Atomic rollback: second row violates PK uniqueness, so first row must remain unchanged
        with self.assertRaises(ModelError):
            m.execute("UPDATE t SET id = 99")
        m.execute("SELECT id, cap FROM t ORDER BY id")
        self.assertEqual(m.last_select_result["data"], [[1, 10], [2, 20]])

        # SELECT rejects unknown columns in projection, WHERE, and ORDER BY
        for bad_sel in (
            "SELECT ghost FROM t",
            "SELECT id FROM t WHERE ghost = 1",
            "SELECT id FROM t ORDER BY ghost",
        ):
            with self.assertRaises(ModelError, msg=bad_sel):
                m.execute(bad_sel)

    def test_delete_nullable_unique_fk_ignores_nulls_M3_07(self):
        from src.utils.catalog_model import Model

        m = Model(allow_dml_inspection=True)
        m.execute("CREATE TABLE p (id int PRIMARY KEY, code text UNIQUE)")
        m.execute("INSERT INTO p VALUES (1, NULL), (2, 'A')")
        m.execute("CREATE TABLE c (id int PRIMARY KEY, p_code text REFERENCES p(code) ON DELETE RESTRICT)")
        m.execute("INSERT INTO c VALUES (10, NULL), (11, 'A')")

        # Deleting parent with NULL unique key must NOT match child with NULL FK
        m.execute("DELETE FROM p WHERE id = 1")
        m.execute("SELECT id FROM p")
        self.assertEqual(m.last_select_result["data"], [[2]])

    def test_add_primary_key_failure_rolls_back_pk_and_not_null_M3_08(self):
        from src.utils.catalog_model import Model, ModelError

        m = Model()
        m.execute("CREATE TABLE t (a int, b int)")
        m.execute("INSERT INTO t VALUES (1, NULL), (1, 2)")
        t = m.tables["public.t"]
        self.assertEqual(t.pk, [])
        self.assertFalse(t.column("a").not_null)
        self.assertFalse(t.column("b").not_null)

        with self.assertRaises(ModelError):
            m.execute("ALTER TABLE t ADD PRIMARY KEY (a, b)")
        self.assertEqual(t.pk, [])
        self.assertFalse(t.column("a").not_null)
        self.assertFalse(t.column("b").not_null)

        with self.assertRaises(ModelError):
            m.execute("ALTER TABLE t ADD PRIMARY KEY (a)")
        self.assertEqual(t.pk, [])
        self.assertFalse(t.column("a").not_null)

    def test_split_statements_multiline_alter_default_privileges(self):
        from src.utils.catalog_model import split_statements

        sql = (
            "ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye\n"
            "GRANT SELECT ON TABLES TO scouts"
        )
        self.assertEqual(len(split_statements(sql)), 1)

        two_stmts = (
            "ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye\n"
            "GRANT SELECT ON TABLES TO scouts\n"
            "GRANT USAGE ON SCHEMA podpolye TO scouts"
        )
        self.assertEqual(len(split_statements(two_stmts)), 2)

    def test_verify_informative_diff_messages_M3_16(self):
        from src.utils.catalog_model import verify

        view_spec = {
            "mode": "model",
            "setup": [
                "CREATE SCHEMA podpolye",
                "CREATE TABLE podpolye.depots (depot_id int PRIMARY KEY, sector char(1))",
                "CREATE TABLE podpolye.movements (move_id int PRIMARY KEY, depot_id int, tons int)",
            ],
            "expect": [
                {
                    "args": {"name": "podpolye.depot_load"},
                    "probe": "view_columns",
                    "title": "столбцы представления",
                    "value": ["sector", "tons"],
                },
            ],
        }
        ok, msg = verify(
            "CREATE VIEW podpolye.depot_load AS SELECT d.sector, sum(m.tons) FROM podpolye.depots d JOIN podpolye.movements m ON m.depot_id = d.depot_id GROUP BY d.sector",
            view_spec,
        )
        self.assertFalse(ok)
        self.assertIn("скобках", msg)
        self.assertIn("sector", msg)

        pk_spec = {
            "mode": "model",
            "setup": ["CREATE SCHEMA podpolye"],
            "expect": [
                {
                    "args": {"table": "podpolye.watch"},
                    "probe": "primary_key",
                    "title": "состав первичного ключа наблюдения",
                    "value": ["spotter", "depot_id"],
                },
            ],
        }
        ok, msg = verify(
            "CREATE TABLE podpolye.watch(spotter varchar(20), depot_id integer, PRIMARY KEY (depot_id, spotter))",
            pk_spec,
        )
        self.assertFalse(ok)
        self.assertIn("порядок", msg)
        self.assertIn("spotter, depot_id", msg)
        self.assertIn("depot_id, spotter", msg)

        priv_spec = {
            "mode": "model",
            "setup": [
                "CREATE SCHEMA podpolye",
                "CREATE TABLE podpolye.safehouses (house_id int PRIMARY KEY)",
                "CREATE ROLE scouts",
            ],
            "expect": [
                {
                    "args": {"privs": ["SELECT", "INSERT"], "table": "podpolye.safehouses", "grantee": "scouts"},
                    "probe": "has_privs",
                    "title": "права разведки на явки",
                    "value": [["SELECT", False], ["INSERT", False]],
                },
            ],
        }
        ok, msg = verify("GRANT SELECT ON podpolye.safehouses TO scouts", priv_spec)
        self.assertFalse(ok)
        self.assertIn("SELECT", msg)
        self.assertIn("лишн", msg.lower())


if __name__ == "__main__":
    unittest.main()
