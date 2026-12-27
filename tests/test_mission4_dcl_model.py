import json
import re
import unittest
from pathlib import Path

from src.utils.catalog_model import Model, ModelError, probe, types_compatible, verify

ROOT = Path(__file__).resolve().parent.parent
BACKUP_USERS_DB = ROOT / "backups" / "users_db.sql"
MIGRATION_019 = ROOT / "migrations" / "users_db" / "019_qa_missions_3_4_checks.sql"

_COPY_UNESCAPE = {"n": "\n", "r": "\r", "t": "\t", "b": "\b", "f": "\f", "v": "\v", "\\": "\\"}


def _load_backup_tasks_84_105():
    text = BACKUP_USERS_DB.read_text(encoding="utf-8")
    m = re.search(r"COPY public\.tasks \((.*?)\) FROM stdin;\r?\n(.*?)\r?\n\\\.", text, re.S)
    assert m is not None, "COPY public.tasks not found in backups/users_db.sql"
    cols = [c.strip() for c in m.group(1).split(",")]
    tasks = {}
    for line in m.group(2).splitlines():
        parts = line.split("\t")
        if len(parts) != len(cols):
            continue
        raw = dict(zip(cols, parts))
        gid = int(raw["task_global_id"])
        if 84 <= gid <= 105:
            unesc = {
                k: re.sub(r"\\(.)", lambda mm: _COPY_UNESCAPE.get(mm.group(1), mm.group(1)), v).replace("\r\n", "\n")
                for k, v in raw.items()
            }
            unesc["mission_id"] = int(unesc["mission_id"])
            unesc["task_id"] = int(unesc["task_id"])
            unesc["task_global_id"] = gid
            unesc["expected_result"] = json.loads(unesc["expected_result"])
            tasks[f"{unesc['mission_id']}.{unesc['task_id']}"] = unesc
    return tasks


def _parse_sql_string_literal(src, idx):
    """Parse PostgreSQL single-quoted literal or $tag$...$tag$ literal starting at idx."""
    if src[idx] == "'":
        i = idx + 1
        out = []
        while i < len(src):
            if src[i] == "'":
                if i + 1 < len(src) and src[i + 1] == "'":
                    out.append("'")
                    i += 2
                    continue
                return "".join(out), i + 1
            out.append(src[i])
            i += 1
        raise ValueError("Unterminated single-quoted literal")
    if src[idx] == "$":
        end_tag = src.find("$", idx + 1)
        if end_tag == -1:
            raise ValueError("Unterminated dollar-quote tag")
        tag = src[idx : end_tag + 1]
        close = src.find(tag, end_tag + 1)
        if close == -1:
            raise ValueError(f"Unterminated dollar-quote literal {tag}")
        return src[end_tag + 1 : close], close + len(tag)
    raise ValueError(f"Expected SQL string literal at offset {idx}: {src[idx:idx+20]!r}")


def _apply_migration_019_to_tasks(base_tasks):
    """Parse UPDATE public.tasks statements from 019 migration and overlay on base_tasks."""
    merged = {k: dict(v, expected_result=json.loads(json.dumps(v["expected_result"]))) for k, v in base_tasks.items()}
    sql = MIGRATION_019.read_text(encoding="utf-8")
    # Remove single-line SQL comments
    cleaned = "\n".join(line for line in sql.splitlines() if not line.lstrip().startswith("--"))
    # Split UPDATE statements by WHERE ...;
    pattern = re.compile(
        r"UPDATE\s+public\.tasks\s+SET\s+(.*?)\s+WHERE\s+task_global_id\s*=\s*(\d+)\s+AND\s+mission_id\s*=\s*(\d+)\s+AND\s+task_id\s*=\s*(\d+)\s*;",
        re.S | re.I,
    )
    updates = list(pattern.finditer(cleaned))
    assert updates, "No UPDATE public.tasks statements parsed from 019 migration"
    touched = set()
    for match in updates:
        set_clause, gid, mid, tid = match.group(1), int(match.group(2)), int(match.group(3)), int(match.group(4))
        key = f"{mid}.{tid}"
        assert key in merged, f"Unknown task {key} in 019 migration"
        assert merged[key]["task_global_id"] == gid, f"Mismatched task_global_id for {key}"
        touched.add(key)

        i = 0
        n = len(set_clause)
        while i < n:
            while i < n and set_clause[i] in " \t\r\n,":
                i += 1
            if i >= n:
                break
            col_m = re.match(r"([a-z_]+)\s*=\s*", set_clause[i:])
            assert col_m is not None, f"Could not parse SET assignment near {set_clause[i:i+40]!r}"
            col = col_m.group(1)
            i += col_m.end()
            val, i = _parse_sql_string_literal(set_clause, i)
            if set_clause[i:].startswith("::jsonb"):
                i += len("::jsonb")
                merged[key][col] = json.loads(val)
            else:
                merged[key][col] = val
    return merged, touched


class TestPlausibleFindingsReproduction(unittest.TestCase):
    def setUp(self):
        self.base_tasks = _load_backup_tasks_84_105()

    def test_M3_05_alternative_types_rejected_against_baseline_spec(self):
        spec_3_3 = self.base_tasks["3.3"]["expected_result"]
        ok_varchar1, _ = verify(
            "CREATE TABLE podpolye.depots(depot_id integer PRIMARY KEY, depot_name varchar(40) NOT NULL, sector varchar(1) NOT NULL, capacity_t integer)",
            spec_3_3,
        )
        ok_bigint, _ = verify(
            "CREATE TABLE podpolye.depots(depot_id bigint PRIMARY KEY, depot_name varchar(40) NOT NULL, sector char(1) NOT NULL, capacity_t integer)",
            spec_3_3,
        )
        self.assertFalse(ok_varchar1)
        self.assertFalse(ok_bigint)
        self.assertFalse(types_compatible("character varying", "character"))
        self.assertFalse(types_compatible("bigint", "integer"))

    def test_M3_10_on_delete_cascade_rejected_against_baseline_spec(self):
        spec_3_11 = self.base_tasks["3.11"]["expected_result"]
        ok_cascade, msg = verify(
            "CREATE TABLE podpolye.watch(spotter varchar(20), depot_id integer REFERENCES podpolye.depots(depot_id) ON DELETE CASCADE, PRIMARY KEY (spotter, depot_id))",
            spec_3_11,
        )
        self.assertFalse(ok_cascade)
        self.assertIn("ссылка на склады", msg)

    def test_M4_09_grant_all_on_schema_rejected_against_baseline_spec(self):
        spec_4_2 = self.base_tasks["4.2"]["expected_result"]
        ok_all, msg = verify(
            "GRANT ALL ON SCHEMA podpolye TO commanders; GRANT ALL PRIVILEGES ON podpolye.depots, podpolye.safehouses TO commanders",
            spec_4_2,
        )
        self.assertFalse(ok_all)
        self.assertIn("права командования на схему", msg)


class TestCatalogModelDCLValidations(unittest.TestCase):
    def _base_model(self):
        m = Model()
        m.execute("CREATE SCHEMA podpolye")
        m.execute("CREATE TABLE podpolye.depots (depot_id integer PRIMARY KEY, sector char(1) NOT NULL)")
        m.execute(
            "CREATE TABLE podpolye.safehouses ("
            "house_id integer PRIMARY KEY, sector char(1) NOT NULL, is_burnt boolean NOT NULL DEFAULT false)"
        )
        return m

    def test_schema_owner_tracked(self):
        m = self._base_model()
        self.assertEqual(m.schema_owners["public"], "owner")
        self.assertEqual(m.schema_owners["podpolye"], "owner")

    def test_create_role_rejects_if_not_exists_duplicate_comma_and_missing_refs_M4_03_M4_06(self):
        m = self._base_model()
        with self.assertRaises(ModelError) as ctx:
            m.execute("CREATE ROLE IF NOT EXISTS commanders")
        self.assertIn("NOT", str(ctx.exception))

        with self.assertRaises(ModelError):
            m.execute("CREATE ROLE commanders, scouts, spies NOLOGIN")

        with self.assertRaises(ModelError):
            m.execute("CREATE ROLE r1 BOGUS_FLAG")

        m.execute("CREATE ROLE commanders")
        with self.assertRaises(ModelError):
            m.execute("CREATE ROLE commanders")

        with self.assertRaises(ModelError):
            m.execute("CREATE ROLE grisha IN ROLE missing_role")

        with self.assertRaises(ModelError):
            m.execute("CREATE ROLE scouts ROLE missing_child")

        m.execute("CREATE ROLE grisha IN ROLE commanders")
        self.assertIn("commanders", m.memberships["grisha"])
        # Non-reserved role literally named "if" is allowed; only IF NOT EXISTS is rejected
        m.execute('CREATE ROLE "if" LOGIN')
        self.assertIn("if", m.roles)

    def test_grant_validates_member_column_and_schema_M4_03_M4_06(self):
        m = self._base_model()
        m.execute("CREATE ROLE commanders")
        m.execute("CREATE ROLE scouts")

        with self.assertRaises(ModelError):
            m.execute("GRANT scouts TO missing_user")
        with self.assertRaises(ModelError):
            m.execute("GRANT scouts TO PUBLIC")
        with self.assertRaises(ModelError):
            m.execute("GRANT missing_role TO scouts")
        with self.assertRaises(ModelError):
            m.execute("GRANT SELECT (no_such_col) ON podpolye.safehouses TO scouts")
        with self.assertRaises(ModelError):
            m.execute("GRANT SELECT ON ALL TABLES IN SCHEMA no_such_schema TO scouts")

    def test_create_policy_keyed_by_table_and_name_and_validates_with_check_M4_03_M4_04(self):
        m = self._base_model()
        m.execute("CREATE ROLE commanders")
        m.execute("CREATE ROLE spies")

        # Same policy name on two different tables must succeed
        m.execute("CREATE POLICY p_shared ON podpolye.safehouses FOR SELECT TO spies USING (is_burnt = false)")
        m.execute("CREATE POLICY p_shared ON podpolye.depots FOR SELECT TO spies USING (sector = 'A')")
        self.assertEqual(probe(m, "policies", {"table": "podpolye.safehouses"}), [["p_shared", "SELECT", "spies"]])
        self.assertEqual(probe(m, "policies", {"table": "podpolye.depots"}), [["p_shared", "SELECT", "spies"]])

        # Duplicate on same table rejected
        with self.assertRaises(ModelError):
            m.execute("CREATE POLICY p_shared ON podpolye.safehouses FOR SELECT TO spies USING (true)")

        # Unknown role rejected
        with self.assertRaises(ModelError):
            m.execute("CREATE POLICY p_bad_role ON podpolye.safehouses FOR SELECT TO ghost USING (true)")

        # Unknown column in USING or WITH CHECK rejected
        with self.assertRaises(ModelError):
            m.execute("CREATE POLICY p_bad_using ON podpolye.safehouses FOR SELECT TO spies USING (ghost_col = 1)")
        with self.assertRaises(ModelError):
            m.execute(
                "CREATE POLICY p_bad_wc ON podpolye.safehouses FOR ALL TO commanders USING (true) WITH CHECK (ghost_col = 1)"
            )

        # WITH CHECK expression is stored, not discarded
        m.execute(
            "CREATE POLICY house_cmd ON podpolye.safehouses FOR ALL TO commanders USING (true) WITH CHECK (is_burnt = false)"
        )
        stored = m.policies[("podpolye.safehouses", "house_cmd")]
        self.assertIsNotNone(stored["with_check"])
        self.assertTrue(stored["with_check"].evaluate({"is_burnt": False}))
        self.assertFalse(stored["with_check"].evaluate({"is_burnt": True}))

        # DROP POLICY ... ON table removes only that table's policy
        m.execute("DROP POLICY p_shared ON podpolye.safehouses")
        self.assertEqual(
            probe(m, "policies", {"table": "podpolye.safehouses"}),
            [["house_cmd", "ALL", "commanders"]],
        )
        self.assertEqual(probe(m, "policies", {"table": "podpolye.depots"}), [["p_shared", "SELECT", "spies"]])

    def test_alter_default_privileges_validates_for_role_schema_and_grantee_M4_02_M4_06(self):
        m = self._base_model()
        m.execute("CREATE ROLE commanders")
        m.execute("CREATE ROLE scouts")

        with self.assertRaises(ModelError):
            m.execute("ALTER DEFAULT PRIVILEGES IN SCHEMA no_such_schema GRANT SELECT ON TABLES TO scouts")
        with self.assertRaises(ModelError):
            m.execute("ALTER DEFAULT PRIVILEGES FOR ROLE no_such_role IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts")
        with self.assertRaises(ModelError):
            m.execute("ALTER DEFAULT PRIVILEGES FOR ROLE PUBLIC IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts")
        with self.assertRaises(ModelError):
            m.execute("ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye GRANT SELECT ON TABLES TO no_such_role")
        with self.assertRaises(ModelError):
            m.execute("ALTER DEFAULT PRIVILEGES FOR ROLE commanders IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts")
        with self.assertRaises(ModelError):
            m.execute("ALTER DEFAULT PRIVILEGES FOR ROLE scouts IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts")

        # Explicitly FOR ROLE owner works
        m.execute("ALTER DEFAULT PRIVILEGES FOR ROLE owner IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts")
        m.execute("CREATE TABLE podpolye.trains (train_id int PRIMARY KEY)")
        self.assertTrue(m.has_table_priv("scouts", "podpolye.trains", "SELECT"))
        self.assertEqual(probe(m, "default_privs", {"schema": "podpolye"}), [["r", "scouts", "SELECT"]])
        self.assertEqual(probe(m, "default_privs", {"schema": "podpolye", "for_role": "commanders"}), [])

        # If a default privilege belongs to another role, owner-created tables must NOT inherit it
        m2 = self._base_model()
        m2.execute("CREATE ROLE commanders")
        m2.execute("CREATE ROLE scouts")
        m2.default_privs.append(
            {"for_role": "commanders", "schema": "podpolye", "objtype": "r", "grantee": "scouts", "privs": ["SELECT"]}
        )
        m2.execute("CREATE TABLE podpolye.trains (train_id int PRIMARY KEY)")
        self.assertFalse(m2.has_table_priv("scouts", "podpolye.trains", "SELECT"))
        self.assertEqual(probe(m2, "default_privs", {"schema": "podpolye"}), [])


class TestMigration019AndAllSolutions(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.base_tasks = _load_backup_tasks_84_105()
        assert MIGRATION_019.exists(), f"Missing migration file: {MIGRATION_019}"
        cls.tasks, cls.touched = _apply_migration_019_to_tasks(cls.base_tasks)

    def test_migration_019_covers_expected_tasks_and_valid_specs(self):
        expected_touched = {
            "3.1", "3.2", "3.3", "3.4", "3.5", "3.6", "3.8", "3.11", "3.12",
            "4.1", "4.2", "4.3", "4.4", "4.5", "4.6", "4.7", "4.8", "4.9", "4.10",
        }
        self.assertTrue(expected_touched.issubset(self.touched), f"Missing tasks: {expected_touched - self.touched}")
        for key, task in self.tasks.items():
            er = task["expected_result"]
            self.assertEqual(er["mode"], "model", key)
            for k in ("setup", "expect", "reveal"):
                self.assertIn(k, er, f"{key} missing {k}")
            self.assertTrue(
                set(er.keys()) <= {"mode", "setup", "expect", "reveal", "post"},
                f"Unexpected keys in {key}: {er.keys()}",
            )

    def test_all_reference_solutions_missions_3_and_4_pass(self):
        for key in sorted(self.tasks, key=lambda x: tuple(int(p) for p in x.split("."))):
            task = self.tasks[key]
            with self.subTest(task=key):
                ok, msg = verify(task["correct_query"], task["expected_result"])
                self.assertTrue(ok, f"Reference solution for {key} failed: {msg}")

    def test_M4_01_task_4_3_rejects_safehouses_access_for_scouts(self):
        spec = self.tasks["4.3"]["expected_result"]
        for bad_sql in (
            "GRANT USAGE ON SCHEMA podpolye TO scouts; GRANT SELECT, INSERT ON podpolye.depots TO scouts; GRANT SELECT ON podpolye.safehouses TO scouts",
            "GRANT USAGE ON SCHEMA podpolye TO scouts; GRANT SELECT, INSERT ON ALL TABLES IN SCHEMA podpolye TO scouts",
            "GRANT USAGE ON SCHEMA podpolye TO scouts; GRANT SELECT, INSERT ON podpolye.depots TO scouts; GRANT SELECT (house_id) ON podpolye.safehouses TO scouts",
        ):
            ok, msg = verify(bad_sql, spec)
            self.assertFalse(ok, f"Expected 4.3 to reject: {bad_sql}")
            self.assertIn("явк", msg.lower())

    def test_M4_02_task_4_8_rejects_for_role_commanders_and_scouts_and_missing(self):
        spec = self.tasks["4.8"]["expected_result"]
        for bad_role in ("commanders", "scouts", "no_such_role"):
            bad_sql = f"ALTER DEFAULT PRIVILEGES FOR ROLE {bad_role} IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts"
            ok, _ = verify(bad_sql, spec)
            self.assertFalse(ok, f"Expected 4.8 to reject FOR ROLE {bad_role}")

    def test_M4_04_and_M4_15_task_4_5_requires_commanders_policy(self):
        spec = self.tasks["4.5"]["expected_result"]
        only_spies = (
            "ALTER TABLE podpolye.safehouses ENABLE ROW LEVEL SECURITY; "
            "CREATE POLICY house_open ON podpolye.safehouses FOR SELECT TO spies USING (is_burnt = false)"
        )
        ok, msg = verify(only_spies, spec)
        self.assertFalse(ok, "4.5 must reject RLS without policy for commanders")
        self.assertIn("house_cmd", msg)

        for key in ("4.6", "4.7", "4.8", "4.9", "4.10"):
            setup = " ".join(self.tasks[key]["expected_result"]["setup"])
            self.assertIn("house_cmd", setup, f"Task {key} setup must include house_cmd policy")

    def test_M4_05_tasks_4_6_4_8_4_9_close_acl_gaps(self):
        # 4.6: personal USAGE / table / column grants to grisha rejected
        spec_4_6 = self.tasks["4.6"]["expected_result"]
        ok, msg = verify(
            "CREATE ROLE grisha LOGIN; GRANT scouts TO grisha; GRANT USAGE ON SCHEMA podpolye TO grisha",
            spec_4_6,
        )
        self.assertFalse(ok, "4.6 must reject personal USAGE on schema for grisha")
        self.assertIn("USAGE", msg)

        ok, _ = verify(
            "CREATE ROLE grisha LOGIN; GRANT scouts TO grisha; GRANT SELECT ON podpolye.safehouses TO grisha",
            spec_4_6,
        )
        self.assertFalse(ok, "4.6 must reject personal table grant on safehouses for grisha")

        # 4.8: extra grants on existing depots/safehouses rejected
        spec_4_8 = self.tasks["4.8"]["expected_result"]
        ok, _ = verify(
            "ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts; "
            "GRANT SELECT ON ALL TABLES IN SCHEMA podpolye TO scouts",
            spec_4_8,
        )
        self.assertFalse(ok, "4.8 must reject granting SELECT on existing safehouses to scouts")

        ok, _ = verify(
            "ALTER DEFAULT PRIVILEGES IN SCHEMA podpolye GRANT SELECT ON TABLES TO scouts; "
            "GRANT UPDATE ON podpolye.depots TO scouts",
            spec_4_8,
        )
        self.assertFalse(ok, "4.8 must reject modifying scouts privileges on depots")

        # 4.9: WITH GRANT OPTION on depots rejected
        spec_4_9 = self.tasks["4.9"]["expected_result"]
        ok, msg = verify(
            "GRANT USAGE ON SCHEMA podpolye TO commanders WITH GRANT OPTION; "
            "GRANT SELECT ON podpolye.safehouses, podpolye.depots TO commanders WITH GRANT OPTION",
            spec_4_9,
        )
        self.assertFalse(ok, "4.9 must reject WITH GRANT OPTION on depots")
        self.assertIn("SELECT", msg)

    def test_M4_11_M4_12_tasks_4_4_and_4_7_reject_revoke_select_only(self):
        spec_4_4 = self.tasks["4.4"]["expected_result"]
        ok, _ = verify(
            "REVOKE SELECT ON podpolye.safehouses FROM spies; GRANT SELECT (house_id, sector) ON podpolye.safehouses TO spies",
            spec_4_4,
        )
        self.assertFalse(ok, "4.4 must reject REVOKE SELECT when setup grants ALL PRIVILEGES")

        spec_4_7 = self.tasks["4.7"]["expected_result"]
        ok, _ = verify("REVOKE SELECT ON podpolye.safehouses FROM PUBLIC", spec_4_7)
        self.assertFalse(ok, "4.7 must reject REVOKE SELECT when setup grants ALL PRIVILEGES to PUBLIC")
        ok, _ = verify("REVOKE SELECT, INSERT, UPDATE, DELETE ON podpolye.safehouses FROM PUBLIC", spec_4_7)
        self.assertFalse(ok, "4.7 must reject partial REVOKE leaving TRUNCATE/REFERENCES/TRIGGER")

    def test_M4_07_M4_08_M4_09_M4_10_M4_13_M4_14_and_mission3_texts(self):
        # Mission 4 text checks
        self.assertIn("podpolye.safehouses", self.tasks["4.2"]["description"])
        self.assertIn("без CREATE", self.tasks["4.2"]["description"])
        self.assertIn("podpolye.depots", self.tasks["4.3"]["description"])
        self.assertNotIn("ни при каких условиях", self.tasks["4.4"]["description"])
        self.assertIn("PUBLIC", self.tasks["4.4"]["description"])
        self.assertIn("TRUNCATE", self.tasks["4.5"]["description"])
        self.assertIn("4.4", self.tasks["4.7"]["description"])
        self.assertIn("PUBLIC", self.tasks["4.7"]["description"])
        self.assertIn("GRANT USAGE ON SCHEMA podpolye TO commanders WITH GRANT OPTION", self.tasks["4.9"]["correct_query"])
        self.assertIn("RLS", self.tasks["4.9"]["description"])
        self.assertNotIn("доберётся до учётной записи узла", self.tasks["4.10"]["description"])
        self.assertIn("NOLOGIN", self.tasks["4.10"]["description"])

        # Mission 3 text checks
        self.assertNotIn("ни одного объекта", self.tasks["3.1"]["description"])
        self.assertIn("public", self.tasks["3.1"]["description"])
        self.assertIn("podpolye.", self.tasks["3.2"]["description"])
        self.assertIn("VARCHAR(40)", self.tasks["3.3"]["description"])
        self.assertIn("CHAR(1)", self.tasks["3.3"]["description"])
        self.assertIn("чуть не", self.tasks["3.4"]["description"])
        self.assertIn("podpolye.sectors(sector)", self.tasks["3.5"]["description"])
        self.assertIn("ON DELETE RESTRICT", self.tasks["3.5"]["description"])
        self.assertNotIn("база пуста", self.tasks["3.6"]["description"])
        self.assertIn("чуть не", self.tasks["3.8"]["description"])
        self.assertIn("NO ACTION", self.tasks["3.11"]["description"])
        self.assertIn("TIMESTAMP", self.tasks["3.12"]["description"])
        self.assertIn("TIMESTAMPTZ", self.tasks["3.12"]["description"])


if __name__ == "__main__":
    unittest.main()
