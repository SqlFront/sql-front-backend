"""Unit tests for DML checker, AST validation, and recompute_dml_expected CLI helpers."""

from __future__ import annotations

from datetime import date, datetime
from decimal import Decimal
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import AsyncMock, MagicMock, patch

from fastapi import HTTPException

from scripts import recompute_dml_expected as recompute
from src.api.task import _reveal_expected, get_task_info, purchase_expected_result, submit_sql_query
from src.schemas.task import SQLRequest
from src.utils.dml_checker import (
    DEFAULT_NUMERIC_TOLERANCE,
    DMLCheckResult,
    check_dml_result,
    check_dml_submission,
    serialize_sql_value,
    strip_dml_metadata,
    validate_dml_ast,
)


class _FakeRecord:
    def __init__(self, columns: list[str], values: list[object]):
        self._columns = columns
        self._values = values

    def keys(self) -> list[str]:
        return list(self._columns)

    def __iter__(self):
        return iter(self._values)

    def __getitem__(self, key):
        if isinstance(key, int):
            return self._values[key]
        return self._values[self._columns.index(key)]


class _FakeAttr:
    def __init__(self, name: str):
        self.name = name


class _FakePreparedStatement:
    def __init__(self, columns: list[str]):
        self._columns = columns

    def get_attributes(self):
        return [_FakeAttr(c) for c in self._columns]


class _FakeTransaction:
    def __init__(self, conn: "_FakeConn", readonly: bool | None = None):
        self._conn = conn
        self._readonly = readonly

    async def __aenter__(self):
        self._conn.transactions.append({"readonly": self._readonly})
        return self

    async def __aexit__(self, exc_type, exc, tb):
        return False


class _FakeConn:
    """Minimal asyncpg-like fake connection for unit testing recompute_dml_expected."""

    def __init__(
        self,
        *,
        tasks: list[dict] | None = None,
        query_results: dict[tuple[str, str], tuple[list[str], list[list[object]]]] | None = None,
        query_errors: dict[tuple[str, str], Exception] | None = None,
        schemas: set[str] | None = None,
    ):
        self.tasks = tasks or []
        self.query_results = query_results or {}
        self.query_errors = query_errors or {}
        self.schemas = schemas if schemas is not None else {"public"}
        self.current_schema = "public"
        self.executed: list[tuple[str, tuple]] = []
        self.fetched: list[tuple[str, str]] = []
        self.transactions: list[dict] = []
        self.updates: list[tuple[int, dict]] = []

    def transaction(self, *, readonly: bool = False):
        return _FakeTransaction(self, readonly=readonly)

    async def execute(self, sql: str, *args):
        self.executed.append((sql, args))
        upper = sql.strip().upper()
        if upper.startswith("SET LOCAL SEARCH_PATH TO "):
            self.current_schema = sql.strip().split()[-1].strip()
        elif upper.startswith("UPDATE TASKS SET EXPECTED_RESULT"):
            payload = json.loads(args[0])
            task_global_id = int(args[1])
            self.updates.append((task_global_id, payload))

    async def fetchval(self, sql: str, *args):
        if "pg_namespace" in sql:
            return args[0] in self.schemas
        return None

    async def fetch(self, sql: str, *args):
        if "FROM tasks" in sql:
            return [
                _FakeRecord(
                    ["task_global_id", "mission_id", "task_id", "correct_query", "expected_result"],
                    [
                        t["task_global_id"],
                        t["mission_id"],
                        t["task_id"],
                        t["correct_query"],
                        t["expected_result"],
                    ],
                )
                for t in self.tasks
            ]
        key = (self.current_schema, sql.strip())
        self.fetched.append(key)
        if key in self.query_errors:
            raise self.query_errors[key]
        if key in self.query_results:
            cols, rows = self.query_results[key]
            return [_FakeRecord(cols, r) for r in rows]
        raise AssertionError(f"Unexpected query on fake conn: {key}")

    async def prepare(self, sql: str):
        key = (self.current_schema, sql.strip())
        if key in self.query_results:
            cols, _ = self.query_results[key]
            return _FakePreparedStatement(cols)
        return _FakePreparedStatement([])


class TestSerializeAndStripHelpers(unittest.TestCase):
    def test_serialize_sql_value_types(self):
        self.assertEqual(serialize_sql_value(date(1941, 6, 22)), "1941-06-22")
        self.assertEqual(
            serialize_sql_value(datetime(1945, 5, 9, 12, 30, 0)),
            "1945-05-09T12:30:00",
        )
        val = serialize_sql_value(Decimal("83.0125"))
        self.assertIsInstance(val, float)
        self.assertAlmostEqual(val, 83.0125)
        self.assertIs(serialize_sql_value(True), True)
        self.assertEqual(serialize_sql_value(42), 42)
        self.assertEqual(serialize_sql_value("text"), "text")
        self.assertIsNone(serialize_sql_value(None))

    def test_strip_dml_metadata_hides_internal_fields(self):
        raw = {
            "columns": ["unit_name", "avg_eff"],
            "data": [["1st Div", 85.5]],
            "row_count": 1,
            "order_required": True,
            "order_keys": [{"column": "avg_eff", "direction": "desc"}],
            "strict_order": True,
            "column_order_strict": False,
            "numeric_tolerance": 1e-4,
            "required_constructs": ["cte", "union_all"],
            "allow_string_number_coercion": True,
            "tie_group_sizes": [1],
        }
        cleaned = strip_dml_metadata(raw)
        self.assertEqual(
            cleaned,
            {"columns": ["unit_name", "avg_eff"], "data": [["1st Div", 85.5]], "row_count": 1},
        )
        for forbidden in (
            "order_required",
            "order_keys",
            "strict_order",
            "column_order_strict",
            "numeric_tolerance",
            "required_constructs",
            "allow_string_number_coercion",
            "tie_group_sizes",
        ):
            self.assertNotIn(forbidden, cleaned)

    def test_strip_dml_metadata_computes_missing_row_count(self):
        cleaned = strip_dml_metadata({"columns": ["a"], "data": [[1], [2]], "order_required": True})
        self.assertEqual(cleaned, {"columns": ["a"], "data": [[1], [2]], "row_count": 2})

    def test_strip_dml_metadata_handles_none_columns(self):
        cleaned = strip_dml_metadata({"columns": None, "data": [[1]], "row_count": 1})
        self.assertEqual(cleaned, {"columns": [], "data": [[1]], "row_count": 1})


class TestValidateDMLAST(unittest.TestCase):
    def test_rejects_literal_only_queries(self):
        queries = [
            "SELECT 22",
            "SELECT 22 AS cnt;",
            "VALUES (1, 'a'), (2, 'b')",
            "SELECT 1 UNION ALL SELECT 2",
            "WITH cte AS (SELECT 22 AS x) SELECT x FROM cte",
            "WITH soldier AS (SELECT 22 AS x) SELECT x FROM soldier",
            "WITH a AS (SELECT 1 AS x) SELECT x FROM a UNION ALL SELECT 2",
        ]
        for query in queries:
            with self.subTest(query=query):
                res = validate_dml_ast(query)
                self.assertIsInstance(res, DMLCheckResult)
                self.assertFalse(res.is_correct)
                self.assertEqual(res.reason_code, "ast_no_tables")
                self.assertTrue(res.hint)

    def test_rejects_explicit_schema_qualifiers(self):
        queries = [
            "SELECT full_name FROM public.soldier",
            "SELECT full_name FROM game_hidden.soldier",
            "SELECT full_name FROM catalog.public.soldier",
            "SELECT s.full_name FROM soldier s JOIN public.military_unit u ON s.id = u.id",
            "SELECT s.full_name FROM soldier s JOIN pg_catalog.generate_series(1, 3) g ON true",
        ]
        for query in queries:
            with self.subTest(query=query):
                res = validate_dml_ast(query)
                self.assertFalse(res.is_correct)
                self.assertEqual(res.reason_code, "ast_forbidden_schema")
                self.assertTrue(res.hint)

    def test_rejects_empty_and_invalid_sql(self):
        for query in ("", "   ;  ", "SELECT FROM WHERE", "SELECT 'unclosed", "/* unclosed"):
            with self.subTest(query=query):
                res = validate_dml_ast(query)
                self.assertFalse(res.is_correct)
                self.assertEqual(res.reason_code, "ast_parse_error")

    def test_rejects_multi_statement_queries(self):
        queries = [
            "SELECT 1 FROM soldier; SELECT 22",
            "WITH c AS (SELECT 1) SELECT * FROM c; SELECT id FROM soldier",
            "WITH soldier AS (SELECT 22) SELECT * FROM soldier; SELECT id FROM soldier",
        ]
        for query in queries:
            with self.subTest(query=query):
                res = validate_dml_ast(query)
                self.assertFalse(res.is_correct)
                self.assertEqual(res.reason_code, "ast_multi_statement")
                self.assertTrue(res.hint)

    def test_accepts_valid_queries_with_real_tables_and_ctes(self):
        valid_queries = [
            "SELECT full_name FROM soldier",
            "WITH active AS (SELECT full_name FROM soldier) SELECT full_name FROM active;",
            "SELECT g FROM generate_series(1, 12) AS g JOIN soldier s ON true",
        ]
        for query in valid_queries:
            with self.subTest(query=query):
                res = validate_dml_ast(query)
                self.assertTrue(res.is_correct, res.hint)
                self.assertEqual(res.reason_code, "ok")

    def test_required_constructs_cte(self):
        ok = validate_dml_ast(
            "WITH c AS (SELECT id FROM soldier) SELECT id FROM c",
            required_constructs=("cte",),
        )
        self.assertTrue(ok.is_correct)
        bad = validate_dml_ast("SELECT id FROM soldier", required_constructs=("cte",))
        self.assertFalse(bad.is_correct)
        self.assertEqual(bad.reason_code, "ast_missing_construct")
        self.assertIn("CTE", bad.hint)

    def test_required_constructs_union_all_distinguishes_union(self):
        ok = validate_dml_ast(
            "SELECT id FROM soldier UNION ALL SELECT id FROM battle",
            required_constructs=("union_all",),
        )
        self.assertTrue(ok.is_correct)
        bad_distinct = validate_dml_ast(
            "SELECT id FROM soldier UNION SELECT id FROM battle",
            required_constructs=("union_all",),
        )
        self.assertFalse(bad_distinct.is_correct)
        self.assertEqual(bad_distinct.reason_code, "ast_missing_construct")
        self.assertIn("UNION ALL", bad_distinct.hint)

    def test_required_constructs_generate_series(self):
        ok_from = validate_dml_ast(
            "SELECT g, s.id FROM generate_series(1, 12) AS g JOIN soldier s ON true",
            required_constructs=("generate_series",),
        )
        ok_select = validate_dml_ast(
            "SELECT generate_series(1, 12), id FROM soldier",
            required_constructs=("generate_series",),
        )
        ok_date = validate_dml_ast(
            "SELECT m FROM generate_series('1941-01-01'::date, '1945-01-01'::date, '1 month'::interval) AS m CROSS JOIN soldier",
            required_constructs=("generate_series",),
        )
        self.assertTrue(ok_from.is_correct, ok_from.hint)
        self.assertTrue(ok_select.is_correct, ok_select.hint)
        self.assertTrue(ok_date.is_correct, ok_date.hint)

        bad = validate_dml_ast("SELECT id FROM soldier", required_constructs=("generate_series",))
        self.assertFalse(bad.is_correct)
        self.assertEqual(bad.reason_code, "ast_missing_construct")
        self.assertIn("generate_series", bad.hint)

    def test_required_constructs_window_join_subquery_and_unknown(self):
        self.assertTrue(
            validate_dml_ast(
                "SELECT ROW_NUMBER() OVER (ORDER BY id) FROM soldier",
                required_constructs=("window",),
            ).is_correct
        )
        self.assertFalse(
            validate_dml_ast("SELECT id FROM soldier", required_constructs=("window",)).is_correct
        )

        self.assertTrue(
            validate_dml_ast(
                "SELECT s.id FROM soldier s JOIN battle b ON s.id = b.id",
                required_constructs=("join",),
            ).is_correct
        )
        self.assertFalse(
            validate_dml_ast("SELECT id FROM soldier", required_constructs=("join",)).is_correct
        )

        self.assertTrue(
            validate_dml_ast(
                "SELECT t.id FROM (SELECT id FROM soldier) t",
                required_constructs=("subquery",),
            ).is_correct
        )
        self.assertTrue(
            validate_dml_ast(
                "SELECT (SELECT COUNT(*) FROM battle) FROM soldier",
                required_constructs=("subquery",),
            ).is_correct
        )
        self.assertFalse(
            validate_dml_ast("SELECT id FROM soldier", required_constructs=("subquery",)).is_correct
        )

        unknown = validate_dml_ast("SELECT id FROM soldier", required_constructs=("magic_op",))
        self.assertFalse(unknown.is_correct)
        self.assertEqual(unknown.reason_code, "ast_missing_construct")

    def test_required_constructs_subquery_forms(self):
        positive = [
            "SELECT id FROM soldier WHERE id IN (SELECT soldier_id FROM soldier_medal)",
            "SELECT id FROM soldier WHERE id NOT IN (SELECT soldier_id FROM soldier_medal)",
            "SELECT id FROM soldier WHERE EXISTS (SELECT 1 FROM battle)",
            "SELECT id FROM soldier WHERE id = ANY (SELECT soldier_id FROM soldier_medal)",
            "SELECT id FROM soldier WHERE id > ALL (SELECT id FROM battle)",
        ]
        for query in positive:
            with self.subTest(query=query):
                res = validate_dml_ast(query, required_constructs=("subquery",))
                self.assertTrue(res.is_correct, f"{query} -> {res.reason_code}: {res.hint}")

        negative = [
            "SELECT id FROM soldier WHERE id IN (1, 2, 3)",
            "SELECT id FROM soldier WHERE id = ANY (ARRAY[1, 2, 3])",
        ]
        for query in negative:
            with self.subTest(query=query):
                res = validate_dml_ast(query, required_constructs=("subquery",))
                self.assertFalse(res.is_correct, query)
                self.assertEqual(res.reason_code, "ast_missing_construct")


class TestColumnValidation(unittest.TestCase):
    def test_empty_expected_columns_skips_column_check(self):
        res = check_dml_result(
            {"columns": ["whatever"], "data": [["Alpha"]]},
            {"data": [["Alpha"]]},
        )
        self.assertTrue(res.is_correct)

    def test_column_count_mismatch(self):
        res = check_dml_result(
            {"columns": ["a"], "data": [[1]]},
            {"columns": ["a", "b"], "data": [[1, 2]]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "column_count_mismatch")
        self.assertIn("2", res.hint)
        self.assertIn("1", res.hint)

    def test_case_insensitive_columns_pass(self):
        res = check_dml_result(
            {"columns": ["COUNT", "Unit_Name"], "data": [[5, "Alpha"]]},
            {"columns": ["count", "unit_name"], "data": [[5, "Alpha"]]},
        )
        self.assertTrue(res.is_correct)

    def test_renamed_column_rejected_strict(self):
        res = check_dml_result(
            {"columns": ["unit_name_x"], "data": [["Alpha"]]},
            {"columns": ["unit_name"], "data": [["Alpha"]]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "column_name_mismatch")
        self.assertIn("Ожидался столбец 'unit_name', получено 'unit_name_x'", res.hint)

    def test_swapped_columns_rejected_when_strict(self):
        res = check_dml_result(
            {"columns": ["max_val", "min_val"], "data": [[10, 2]]},
            {"columns": ["min_val", "max_val"], "data": [[2, 10]]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "column_order_mismatch")
        self.assertIn("Ожидался столбец 'min_val', получено 'max_val'", res.hint)
        self.assertIn("порядок", res.hint.lower())

    def test_swapped_columns_accepted_and_reordered_when_not_strict(self):
        res = check_dml_result(
            {"columns": ["max_val", "min_val"], "data": [[10, 2], [20, 4]]},
            {
                "columns": ["min_val", "max_val"],
                "data": [[2, 10], [4, 20]],
                "column_order_strict": False,
                "order_required": True,
                "order_keys": [{"column": "min_val", "direction": "asc"}],
            },
        )
        self.assertTrue(res.is_correct, res.hint)

    def test_non_strict_columns_rejects_duplicate_or_missing_names(self):
        res = check_dml_result(
            {"columns": ["a", "a"], "data": [[1, 1]]},
            {"columns": ["a", "b"], "data": [[1, 2]], "column_order_strict": False},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "column_name_mismatch")
        self.assertIn("Ожидался столбец 'b'", res.hint)

    def test_non_strict_columns_accepts_valid_duplicate_names(self):
        res = check_dml_result(
            {"columns": ["b", "a", "a"], "data": [[2, 1, 3]]},
            {"columns": ["a", "b", "a"], "data": [[1, 2, 3]], "column_order_strict": False},
        )
        self.assertTrue(res.is_correct, res.hint)


class TestCellsAndMultisetMatching(unittest.TestCase):
    def test_numeric_tolerance_and_decimal_float_interop(self):
        self.assertEqual(DEFAULT_NUMERIC_TOLERANCE, 1e-6)
        res = check_dml_result(
            {"columns": ["val"], "data": [[83.01249999999999], [0.25 + 5e-17]]},
            {"columns": ["val"], "data": [[Decimal("83.0125")], [0.25]]},
        )
        self.assertTrue(res.is_correct, res.hint)

    def test_custom_numeric_tolerance(self):
        ok = check_dml_result(
            {"columns": ["val"], "data": [[10.005]]},
            {"columns": ["val"], "data": [[10.0]], "numeric_tolerance": 0.01},
        )
        bad = check_dml_result(
            {"columns": ["val"], "data": [[10.005]]},
            {"columns": ["val"], "data": [[10.0]], "numeric_tolerance": 1e-4},
        )
        self.assertTrue(ok.is_correct)
        self.assertFalse(bad.is_correct)
        self.assertEqual(bad.reason_code, "precision_mismatch")
        self.assertNotIn("10.0", bad.hint)

    def test_value_mismatch_does_not_leak_expected_value(self):
        res = check_dml_result(
            {"columns": ["score"], "data": [[10]]},
            {"columns": ["score"], "data": [[98765]]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "value_mismatch")
        self.assertNotIn("98765", res.hint)

    def test_bool_distinct_from_int(self):
        res = check_dml_result(
            {"columns": ["flag"], "data": [[True]]},
            {"columns": ["flag"], "data": [[1]]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "type_mismatch")

        ok = check_dml_result(
            {"columns": ["flag"], "data": [[True], [False]]},
            {"columns": ["flag"], "data": [[False], [True]]},
        )
        self.assertTrue(ok.is_correct)

    def test_null_mismatch(self):
        res = check_dml_result(
            {"columns": ["val"], "data": [[None]]},
            {"columns": ["val"], "data": [[0]]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "null_mismatch")

        ok = check_dml_result(
            {"columns": ["val"], "data": [[None]]},
            {"columns": ["val"], "data": [[None]]},
        )
        self.assertTrue(ok.is_correct)

    def test_string_vs_number_type_mismatch_and_coercion(self):
        res = check_dml_result(
            {"columns": ["birth_year"], "data": [["1941"]]},
            {"columns": ["birth_year"], "data": [[1941]]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "type_mismatch")
        self.assertIn("birth_year", res.hint)
        self.assertIn("число", res.hint)
        self.assertIn("строка", res.hint)
        self.assertNotIn("1941", res.hint)

        coerced = check_dml_result(
            {"columns": ["avg_eff"], "data": [["85.15"]]},
            {"columns": ["avg_eff"], "data": [[85.15]], "allow_string_number_coercion": True},
        )
        self.assertTrue(coerced.is_correct, coerced.hint)

        non_numeric = check_dml_result(
            {"columns": ["avg_eff"], "data": [["abc"]]},
            {"columns": ["avg_eff"], "data": [[85.15]], "allow_string_number_coercion": True},
        )
        self.assertFalse(non_numeric.is_correct)
        self.assertEqual(non_numeric.reason_code, "type_mismatch")

    def test_whitespace_mismatch_detected_without_spoiler(self):
        res = check_dml_result(
            {"columns": ["full_name"], "data": [["Иванов Иван "]]},
            {"columns": ["full_name"], "data": [["Иванов Иван"]]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "whitespace_mismatch")
        self.assertIn("пробел", res.hint.lower())
        self.assertIn("full_name", res.hint)
        self.assertNotIn("Иванов Иван", res.hint)

    def test_date_and_datetime_normalization(self):
        res = check_dml_result(
            {"columns": ["d", "ts"], "data": [[date(1941, 6, 22), datetime(1945, 5, 9, 10, 0)]]},
            {"columns": ["d", "ts"], "data": [["1941-06-22", "1945-05-09T10:00:00"]]},
        )
        self.assertTrue(res.is_correct, res.hint)

    def test_bipartite_multiset_matching_avoids_greedy_trap(self):
        res = check_dml_result(
            {"columns": ["v"], "data": [[1.0], [1.0000015]]},
            {"columns": ["v"], "data": [[1.0000008], [1.0000022]], "numeric_tolerance": 1e-6},
        )
        self.assertTrue(res.is_correct, res.hint)

    def test_row_count_mismatch_and_hidden_mode(self):
        visible = check_dml_result(
            {"columns": ["id"], "data": [[1]]},
            {"columns": ["id"], "data": [[1], [2], [3]]},
        )
        self.assertFalse(visible.is_correct)
        self.assertEqual(visible.reason_code, "row_count_mismatch")
        self.assertIn("3", visible.hint)
        self.assertIn("1", visible.hint)

        hidden = check_dml_result(
            {"columns": ["id"], "data": [[1]]},
            {"columns": ["id"], "data": [[1], [2], [3]]},
            hide_expected_values=True,
        )
        self.assertFalse(hidden.is_correct)
        self.assertEqual(hidden.reason_code, "row_count_mismatch")
        self.assertNotIn("3", hidden.hint)
        self.assertNotIn("1", hidden.hint)

    def test_hide_expected_values_on_cell_mismatch(self):
        hidden = check_dml_result(
            {"columns": ["secret_col"], "data": [[10], [20]]},
            {"columns": ["secret_col"], "data": [[10], [999]]},
            hide_expected_values=True,
        )
        self.assertFalse(hidden.is_correct)
        self.assertEqual(hidden.reason_code, "value_mismatch")
        self.assertNotIn("999", hidden.hint)
        self.assertNotIn("строка 2", hidden.hint)

    def test_nan_and_inf_handling(self):
        self.assertTrue(
            check_dml_result(
                {"columns": ["x"], "data": [[float("nan")], [float("inf")]]},
                {"columns": ["x"], "data": [[float("inf")], [float("nan")]]},
            ).is_correct
        )
        self.assertFalse(
            check_dml_result(
                {"columns": ["x"], "data": [[float("-inf")]]},
                {"columns": ["x"], "data": [[float("inf")]]},
            ).is_correct
        )

    def test_unhashable_list_and_dict_cells(self):
        res = check_dml_result(
            {"columns": ["tags", "meta"], "data": [[["a", "b"], {"k": 1, "n": 2}], [["c"], {"x": True}]]},
            {"columns": ["tags", "meta"], "data": [[["c"], {"x": True}], [["a", "b"], {"n": 2, "k": 1}]]},
        )
        self.assertTrue(res.is_correct, res.hint)
        bad = check_dml_result(
            {"columns": ["meta"], "data": [[{"x": True}]]},
            {"columns": ["meta"], "data": [[{"x": 1}]]},
        )
        self.assertFalse(bad.is_correct)


class TestRowOrderValidation(unittest.TestCase):
    def test_order_not_required_accepts_any_order(self):
        res = check_dml_result(
            {"columns": ["id"], "data": [[3], [1], [2]]},
            {"columns": ["id"], "data": [[1], [2], [3]], "order_required": False},
        )
        self.assertTrue(res.is_correct)

    def test_multiset_error_reported_before_order_error(self):
        res = check_dml_result(
            {"columns": ["id"], "data": [[3], [999]]},
            {
                "columns": ["id"],
                "data": [[1], [3]],
                "order_required": True,
                "order_keys": [{"column": "id", "direction": "asc"}],
            },
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "value_mismatch")

    def test_asc_rejects_desc_and_reports_row_and_column(self):
        res = check_dml_result(
            {"columns": ["start_date"], "data": [["1945-04-16"], ["1941-06-22"]]},
            {
                "columns": ["start_date"],
                "data": [["1941-06-22"], ["1945-04-16"]],
                "order_required": True,
                "order_keys": [{"column": "start_date", "direction": "asc"}],
            },
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "row_order_mismatch")
        self.assertIn("строке 2", res.hint)
        self.assertIn("start_date", res.hint)

    def test_tie_group_permutations_allowed(self):
        expected = {
            "columns": ["name", "start_date"],
            "data": [
                ["Battle A", "1941-06-22"],
                ["Battle B", "1941-06-22"],
                ["Battle C", "1945-04-16"],
                ["Battle D", "1945-04-16"],
            ],
            "order_required": True,
            "order_keys": [{"column": "start_date", "direction": "asc"}],
        }
        swapped_within_ties = {
            "columns": ["name", "start_date"],
            "data": [
                ["Battle B", "1941-06-22"],
                ["Battle A", "1941-06-22"],
                ["Battle D", "1945-04-16"],
                ["Battle C", "1945-04-16"],
            ],
        }
        self.assertTrue(check_dml_result(swapped_within_ties, expected).is_correct)

    def test_byte_codepoint_cyrillic_collation(self):
        # PostgreSQL 15 Alpine/musl / COLLATE "C": ord('р')=1088 < ord('ё')=1105
        expected = {
            "columns": ["full_name"],
            "data": [["Фролов"], ["Фёдоров"]],
            "order_required": True,
            "order_keys": [{"column": "full_name", "direction": "asc"}],
        }
        self.assertTrue(
            check_dml_result({"columns": ["full_name"], "data": [["Фролов"], ["Фёдоров"]]}, expected).is_correct
        )
        bad = check_dml_result({"columns": ["full_name"], "data": [["Фёдоров"], ["Фролов"]]}, expected)
        self.assertFalse(bad.is_correct)
        self.assertEqual(bad.reason_code, "row_order_mismatch")

    def test_nulls_default_pg_semantics_and_override(self):
        asc_expected = {
            "columns": ["val"],
            "data": [[1], [2], [None]],
            "order_required": True,
            "order_keys": [{"column": "val", "direction": "asc"}],
        }
        self.assertTrue(check_dml_result({"columns": ["val"], "data": [[1], [2], [None]]}, asc_expected).is_correct)
        self.assertFalse(check_dml_result({"columns": ["val"], "data": [[None], [1], [2]]}, asc_expected).is_correct)

        desc_expected = {
            "columns": ["val"],
            "data": [[None], [2], [1]],
            "order_required": True,
            "order_keys": [{"column": "val", "direction": "desc"}],
        }
        self.assertTrue(check_dml_result({"columns": ["val"], "data": [[None], [2], [1]]}, desc_expected).is_correct)
        self.assertFalse(check_dml_result({"columns": ["val"], "data": [[2], [1], [None]]}, desc_expected).is_correct)

        asc_nulls_first = {
            "columns": ["val"],
            "data": [[None], [1], [2]],
            "order_required": True,
            "order_keys": [{"column": "val", "direction": "asc", "nulls": "first"}],
        }
        self.assertTrue(check_dml_result({"columns": ["val"], "data": [[None], [1], [2]]}, asc_nulls_first).is_correct)
        self.assertFalse(check_dml_result({"columns": ["val"], "data": [[1], [2], [None]]}, asc_nulls_first).is_correct)

    def test_zero_last_mode_for_task_2_10(self):
        expected = {
            "columns": ["unit_name", "victories", "victory_per_medal"],
            "data": [
                ["Alpha", 5, 2.5],
                ["Beta", 3, 1.0],
                ["Gamma", 0, 99.0],
                ["Delta", 0, 0.0],
            ],
            "order_required": True,
            "order_keys": [
                {"column": "victories", "direction": "asc", "mode": "zero_last"},
                {"column": "victory_per_medal", "direction": "desc"},
            ],
        }
        self.assertTrue(
            check_dml_result(
                {
                    "columns": ["unit_name", "victories", "victory_per_medal"],
                    "data": [
                        ["Alpha", 5, 2.5],
                        ["Beta", 3, 1.0],
                        ["Gamma", 0, 99.0],
                        ["Delta", 0, 0.0],
                    ],
                },
                expected,
            ).is_correct
        )
        bad = check_dml_result(
            {
                "columns": ["unit_name", "victories", "victory_per_medal"],
                "data": [
                    ["Gamma", 0, 99.0],
                    ["Alpha", 5, 2.5],
                    ["Beta", 3, 1.0],
                    ["Delta", 0, 0.0],
                ],
            },
            expected,
        )
        self.assertFalse(bad.is_correct)
        self.assertEqual(bad.reason_code, "row_order_mismatch")
        self.assertIn("victories", bad.hint)

    def test_strict_order_rejects_tie_swaps(self):
        expected = {
            "columns": ["name", "d"],
            "data": [["A", "1941-06-22"], ["B", "1941-06-22"]],
            "order_required": True,
            "order_keys": [{"column": "d", "direction": "asc"}],
            "strict_order": True,
        }
        bad = check_dml_result(
            {"columns": ["name", "d"], "data": [["B", "1941-06-22"], ["A", "1941-06-22"]]},
            expected,
        )
        self.assertFalse(bad.is_correct)
        self.assertEqual(bad.reason_code, "row_order_mismatch")

    def test_missing_hidden_sort_column_falls_back_to_strict_or_tie_group_sizes(self):
        expected_strict = {
            "columns": ["unit_name"],
            "data": [["First"], ["Second"], ["Third"]],
            "order_required": True,
            "order_keys": [{"column": "unit_id", "direction": "asc"}],
        }
        bad = check_dml_result({"columns": ["unit_name"], "data": [["Second"], ["First"], ["Third"]]}, expected_strict)
        self.assertFalse(bad.is_correct)
        self.assertEqual(bad.reason_code, "row_order_mismatch")

        expected_groups = {
            **expected_strict,
            "tie_group_sizes": [2, 1],
        }
        ok = check_dml_result({"columns": ["unit_name"], "data": [["Second"], ["First"], ["Third"]]}, expected_groups)
        self.assertTrue(ok.is_correct, ok.hint)
        cross_group = check_dml_result(
            {"columns": ["unit_name"], "data": [["Third"], ["First"], ["Second"]]},
            expected_groups,
        )
        self.assertFalse(cross_group.is_correct)
        self.assertEqual(cross_group.reason_code, "row_order_mismatch")

    def test_order_mismatch_with_numeric_tolerance_tie(self):
        expected = {
            "columns": ["name", "score"],
            "data": [["A", 1.0], ["B", 1.0000005], ["C", 2.0]],
            "order_required": True,
            "order_keys": [{"column": "score", "direction": "asc"}],
        }
        ok = check_dml_result(
            {"columns": ["name", "score"], "data": [["B", 1.0000005], ["A", 1.0], ["C", 2.0]]},
            expected,
        )
        self.assertTrue(ok.is_correct, ok.hint)


class TestCheckDMLSubmission(unittest.TestCase):
    def test_submission_rejects_hardcoded_literal_even_with_matching_data(self):
        res = check_dml_submission(
            "SELECT 22 AS cnt",
            {"columns": ["cnt"], "data": [[22]]},
            {"columns": ["cnt"], "data": [[22]]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "ast_no_tables")

    def test_submission_rejects_missing_required_construct_even_with_matching_data(self):
        res = check_dml_submission(
            "SELECT id FROM soldier",
            {"columns": ["id"], "data": [[1]]},
            {"columns": ["id"], "data": [[1]], "required_constructs": ["cte"]},
        )
        self.assertFalse(res.is_correct)
        self.assertEqual(res.reason_code, "ast_missing_construct")

    def test_submission_accepts_valid_query_and_result(self):
        res = check_dml_submission(
            "WITH c AS (SELECT id FROM soldier) SELECT id FROM c ORDER BY id",
            {"columns": ["id"], "data": [[1], [2]]},
            {
                "columns": ["id"],
                "data": [[1], [2]],
                "required_constructs": ["cte"],
                "order_required": True,
                "order_keys": [{"column": "id", "direction": "asc"}],
            },
        )
        self.assertTrue(res.is_correct, res.hint)


class TestRecomputeDMLExpected(unittest.IsolatedAsyncioTestCase):
    def test_to_asyncpg_dsn(self):
        self.assertEqual(
            recompute.to_asyncpg_dsn("postgresql+asyncpg://u:p@localhost:5432/game_db"),
            "postgresql://u:p@localhost:5432/game_db",
        )

    def test_has_top_level_order_by(self):
        self.assertTrue(recompute.has_top_level_order_by("SELECT a FROM soldier ORDER BY a;"))
        self.assertTrue(recompute.has_top_level_order_by("WITH c AS (SELECT a FROM soldier) SELECT a FROM c ORDER BY a"))
        self.assertTrue(recompute.has_top_level_order_by("SELECT a FROM soldier UNION ALL SELECT b FROM battle ORDER BY a"))
        self.assertFalse(recompute.has_top_level_order_by("SELECT a FROM soldier"))
        self.assertFalse(recompute.has_top_level_order_by("SELECT a FROM (SELECT a FROM soldier ORDER BY a) s"))
        self.assertFalse(recompute.has_top_level_order_by("(SELECT a FROM soldier ORDER BY a) UNION ALL SELECT b FROM battle"))
        self.assertFalse(recompute.has_top_level_order_by("SELECT 'unclosed"))
        self.assertFalse(recompute.has_top_level_order_by("/* unclosed"))

    def test_wrap_deterministic_query(self):
        self.assertEqual(
            recompute.wrap_deterministic_query("SELECT a, b FROM soldier;", 2, order_required=False),
            "SELECT * FROM (\nSELECT a, b FROM soldier\n) AS _ordered ORDER BY 1, 2",
        )
        self.assertEqual(
            recompute.wrap_deterministic_query("SELECT a, b FROM soldier -- trailing comment", 2, order_required=False),
            "SELECT * FROM (\nSELECT a, b FROM soldier -- trailing comment\n) AS _ordered ORDER BY 1, 2",
        )
        cte_query = "WITH cte AS (SELECT a, b FROM soldier) SELECT a, b FROM cte"
        self.assertEqual(
            recompute.wrap_deterministic_query(cte_query, 2, order_required=False),
            f"SELECT * FROM (\n{cte_query}\n) AS _ordered ORDER BY 1, 2",
        )
        self.assertEqual(
            recompute.wrap_deterministic_query("SELECT a, b FROM soldier ORDER BY b DESC;", 2, order_required=False),
            "SELECT a, b FROM soldier ORDER BY b DESC",
        )
        self.assertEqual(
            recompute.wrap_deterministic_query("SELECT a, b FROM soldier;", 2, order_required=True),
            "SELECT a, b FROM soldier",
        )

    def test_serialize_merge_compare_and_emit_sql(self):
        fresh = recompute.serialize_result_rows(
            ["unit_name", "d", "eff"],
            [["Alpha", date(1941, 6, 22), Decimal("85.5")]],
        )
        self.assertEqual(
            fresh,
            {"columns": ["unit_name", "d", "eff"], "data": [["Alpha", "1941-06-22", 85.5]], "row_count": 1},
        )
        existing = {
            "columns": ["unit_name", "d", "eff"],
            "data": [["Alpha", "1941-06-22", 85.0]],
            "row_count": 1,
            "order_required": True,
            "order_keys": [{"column": "d", "direction": "asc"}],
            "required_constructs": ["cte"],
        }
        merged = recompute.merge_expected_result(existing, fresh)
        self.assertEqual(merged["data"], [["Alpha", "1941-06-22", 85.5]])
        self.assertTrue(merged["order_required"])
        self.assertEqual(merged["order_keys"], [{"column": "d", "direction": "asc"}])
        self.assertEqual(merged["required_constructs"], ["cte"])

        diffs = recompute.compare_expected_results(existing, fresh)
        self.assertTrue(diffs)
        self.assertEqual(recompute.compare_expected_results(merged, fresh), [])

        bool_vs_int = recompute.compare_expected_results(
            {"columns": ["flag"], "data": [[True]], "row_count": 1},
            {"columns": ["flag"], "data": [[1]], "row_count": 1},
        )
        self.assertTrue(bool_vs_int)
        bool_vs_zero = recompute.compare_expected_results(
            {"columns": ["flag"], "data": [[False]], "row_count": 1},
            {"columns": ["flag"], "data": [[0]], "row_count": 1},
        )
        self.assertTrue(bool_vs_zero)

        tricky_payload = {"columns": ["txt"], "data": [["$expected_json$ 'quote'"]], "row_count": 1}
        sql = recompute.build_update_sql(42, tricky_payload)
        self.assertTrue(sql.startswith("UPDATE tasks SET expected_result = $expected_json_1${"))
        self.assertIn("$expected_json_1$::jsonb WHERE task_global_id = 42;", sql)
        self.assertIn("$expected_json$ 'quote'", sql)

    async def test_run_recompute_check_mode_ok_and_mismatch(self):
        base_query = "SELECT id, name FROM soldier"
        wrapped = "SELECT * FROM (\nSELECT id, name FROM soldier\n) AS _ordered ORDER BY 1, 2"
        tasks = [
            {
                "task_global_id": 1,
                "mission_id": 0,
                "task_id": 1,
                "correct_query": base_query,
                "expected_result": {
                    "columns": ["id", "name"],
                    "data": [[1, "Alpha"], [2, "Beta"]],
                    "row_count": 2,
                    "order_required": False,
                },
            }
        ]
        users_conn = _FakeConn(tasks=tasks)
        game_conn = _FakeConn(
            query_results={
                ("public", base_query): (["id", "name"], [[2, "Beta"], [1, "Alpha"]]),
                ("public", wrapped): (["id", "name"], [[1, "Alpha"], [2, "Beta"]]),
                ("game_hidden", base_query): (["id", "name"], [[1, "Alpha"]]),
                ("game_hidden", wrapped): (["id", "name"], [[1, "Alpha"]]),
            },
            schemas={"public", "game_hidden"},
        )
        summary = await recompute.run_recompute(users_conn, game_conn, mode="check")
        self.assertEqual(summary["exit_code"], 0)
        self.assertEqual(summary["mismatches"], [])
        self.assertEqual(summary["hidden_errors"], [])
        self.assertEqual(users_conn.updates, [])
        self.assertTrue(all(tx["readonly"] is True for tx in game_conn.transactions))

        # Now mismatch on stored data
        tasks_bad = [
            {
                **tasks[0],
                "expected_result": {
                    **tasks[0]["expected_result"],
                    "data": [[2, "Beta"], [1, "Alpha"]],
                },
            }
        ]
        users_bad = _FakeConn(tasks=tasks_bad)
        summary_bad = await recompute.run_recompute(users_bad, game_conn, mode="check")
        self.assertEqual(summary_bad["exit_code"], 1)
        self.assertEqual(len(summary_bad["mismatches"]), 1)

    async def test_run_recompute_check_mode_flags_hidden_error(self):
        query = "SELECT id FROM soldier ORDER BY id"
        users_conn = _FakeConn(
            tasks=[
                {
                    "task_global_id": 5,
                    "mission_id": 1,
                    "task_id": 1,
                    "correct_query": query,
                    "expected_result": {
                        "columns": ["id"],
                        "data": [[1]],
                        "row_count": 1,
                        "order_required": True,
                    },
                }
            ]
        )
        game_conn = _FakeConn(
            query_results={("public", query): (["id"], [[1]])},
            query_errors={("game_hidden", query): RuntimeError("division by zero")},
            schemas={"public", "game_hidden"},
        )
        summary = await recompute.run_recompute(users_conn, game_conn, mode="check")
        self.assertEqual(summary["exit_code"], 1)
        self.assertEqual(len(summary["hidden_errors"]), 1)

    async def test_run_recompute_apply_and_emit_sql_modes(self):
        query = "SELECT id FROM soldier ORDER BY id"
        unchanged_query = "SELECT id FROM battle ORDER BY id"
        tasks = [
            {
                "task_global_id": 7,
                "mission_id": 2,
                "task_id": 1,
                "correct_query": query,
                "expected_result": {
                    "columns": ["id"],
                    "data": [[99]],
                    "row_count": 1,
                    "order_required": True,
                    "order_keys": [{"column": "id", "direction": "asc"}],
                },
            },
            {
                "task_global_id": 8,
                "mission_id": 2,
                "task_id": 2,
                "correct_query": unchanged_query,
                "expected_result": {
                    "columns": ["id"],
                    "data": [[10]],
                    "row_count": 1,
                    "order_required": True,
                },
            },
        ]
        users_apply = _FakeConn(tasks=tasks)
        game_conn = _FakeConn(
            query_results={
                ("public", query): (["id"], [[1], [2]]),
                ("public", unchanged_query): (["id"], [[10]]),
            },
            schemas={"public"},
        )
        summary_apply = await recompute.run_recompute(users_apply, game_conn, mode="apply")
        self.assertEqual(summary_apply["exit_code"], 0)
        self.assertEqual(summary_apply["checked"], 2)
        self.assertEqual(summary_apply["updated"], 1)
        self.assertEqual(len(users_apply.updates), 1)
        updated_id, updated_payload = users_apply.updates[0]
        self.assertEqual(updated_id, 7)
        self.assertEqual(updated_payload["data"], [[1], [2]])
        self.assertEqual(updated_payload["row_count"], 2)
        self.assertTrue(updated_payload["order_required"])
        self.assertEqual(updated_payload["order_keys"], [{"column": "id", "direction": "asc"}])

        with tempfile.TemporaryDirectory() as tmpdir:
            sql_path = Path(tmpdir) / "update_expected.sql"
            users_emit = _FakeConn(tasks=tasks)
            summary_emit = await recompute.run_recompute(
                users_emit, game_conn, mode="emit-sql", emit_sql_path=sql_path
            )
            self.assertEqual(summary_emit["exit_code"], 0)
            self.assertEqual(summary_emit["checked"], 2)
            self.assertEqual(users_emit.updates, [])
            content = sql_path.read_text(encoding="utf-8")
            self.assertIn("BEGIN;", content)
            self.assertIn("UPDATE tasks SET expected_result =", content)
            self.assertIn("WHERE task_global_id = 7;", content)
            self.assertNotIn("WHERE task_global_id = 8;", content)
            self.assertIn("COMMIT;", content)

    async def test_execute_query_readonly_zero_rows_uses_prepare(self):
        query = "SELECT id, label FROM soldier WHERE 1 = 0"
        game_conn = _FakeConn(
            query_results={("public", query): (["id", "label"], [])},
            schemas={"public"},
        )
        res = await recompute.execute_query_readonly(
            game_conn, query, schema="public", order_required=False
        )
        self.assertEqual(res, {"columns": ["id", "label"], "data": [], "row_count": 0})
        self.assertEqual(game_conn.transactions, [{"readonly": True}])

    def test_cli_mode_validation_and_dispatch(self):
        with patch.object(recompute, "asyncio") as mock_asyncio:
            mock_asyncio.run.return_value = 0
            code = recompute.main(["--check"])
            self.assertEqual(code, 0)
            self.assertTrue(mock_asyncio.run.called)
            coro = mock_asyncio.run.call_args[0][0]
            coro.close()

        with self.assertRaises(SystemExit):
            recompute.main([])

    async def test_cli_offline_manifest_check_works_without_database_url(self):
        query = "SELECT id FROM soldier ORDER BY id"
        fake_game_conn = _FakeConn(
            query_results={("public", query): (["id"], [[1]])},
            schemas={"public"},
        )
        fake_game_conn.close = AsyncMock()
        manifest_data = [
            {
                "task_global_id": 1,
                "mission_id": 0,
                "task_id": 1,
                "correct_query": query,
                "expected_result": {
                    "columns": ["id"],
                    "data": [[1]],
                    "row_count": 1,
                    "order_required": True,
                },
            }
        ]
        with tempfile.TemporaryDirectory() as tmpdir:
            manifest_path = Path(tmpdir) / "manifest.json"
            manifest_path.write_text(json.dumps(manifest_data), encoding="utf-8")
            args = SimpleNamespace(
                check=True,
                apply=False,
                emit_sql=None,
                manifest=str(manifest_path),
                game_db_url=None,
                users_db_url=None,
                no_hidden_check=True,
            )
            fake_settings = SimpleNamespace(
                GAME_DATABASE_URL="postgresql+asyncpg://u:p@localhost:5432/game_db",
                DATABASE_URL=None,
            )
            with patch.dict("sys.modules", {"config": SimpleNamespace(settings=fake_settings)}), patch(
                "asyncpg.connect", new=AsyncMock(return_value=fake_game_conn)
            ) as mock_connect:
                code = await recompute._run_cli(args)
                self.assertEqual(code, 0)
                self.assertEqual(mock_connect.await_count, 1)
                self.assertEqual(
                    mock_connect.await_args.args[0],
                    "postgresql://u:p@localhost:5432/game_db",
                )


class TestTaskApiDMLIntegration(unittest.IsolatedAsyncioTestCase):
    @staticmethod
    def _reward_payload(is_correct: bool) -> dict:
        return {
            "was_solved_before": False,
            "points_earned": 100 if is_correct else 0,
            "points_penalty": 0 if is_correct else 10,
            "message": "OK" if is_correct else "FAIL",
            "awarded_achievements": [],
            "current_points": 200 if is_correct else 90,
        }

    def test_reveal_expected_strips_dml_metadata_and_preserves_other_modes(self):
        dml_task = SimpleNamespace(
            expected_result={
                "columns": ["unit_name"],
                "data": [["Alpha"]],
                "row_count": 1,
                "order_required": True,
                "order_keys": [{"column": "unit_name", "direction": "asc"}],
                "strict_order": True,
                "column_order_strict": False,
                "numeric_tolerance": 1e-4,
                "required_constructs": ["cte"],
                "allow_string_number_coercion": True,
                "tie_group_sizes": [1],
            }
        )
        self.assertEqual(
            _reveal_expected(dml_task),
            {"columns": ["unit_name"], "data": [["Alpha"]], "row_count": 1},
        )
        model_task = SimpleNamespace(expected_result={"mode": "model", "reveal": "Checks grants"})
        self.assertEqual(
            _reveal_expected(model_task),
            {
                "mode": "model",
                "checklist": ["Checks grants"],
                "columns": ["Что проверяется:"],
                "data": [["Checks grants"]],
                "row_count": 1,
            },
        )
        ddl_task = SimpleNamespace(
            expected_result={"mode": "ddl", "columns": ["res"], "data": [["ok"]]}
        )
        self.assertEqual(
            _reveal_expected(ddl_task),
            {"columns": ["res"], "data": [["ok"]], "row_count": 1},
        )

    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    @patch("src.api.task.TaskRepository")
    async def test_get_task_info_and_purchase_expected_strip_dml_metadata(
        self, mock_repo_class, mock_log
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        fake_task = SimpleNamespace(
            task_id=4,
            mission_id=0,
            task_global_id=10,
            title="Order task",
            description="desc",
            tags=["easy"],
            clue="hint",
            expected_result={
                "columns": ["start_date"],
                "data": [["1941-06-22"]],
                "row_count": 1,
                "order_required": True,
                "order_keys": [{"column": "start_date", "direction": "asc"}],
                "required_constructs": ["cte"],
            },
        )
        mock_repo.get_task_info_with_status = AsyncMock(return_value=(fake_task, False, None))
        mock_repo.get_task_info = AsyncMock(return_value=fake_task)
        mock_repo.session = MagicMock()
        clue1 = MagicMock()
        clue1.scalar_one_or_none.return_value = None
        clue2 = MagicMock()
        clue2.scalar_one_or_none.return_value = 2
        mock_repo.session.execute = AsyncMock(side_effect=[clue1, clue2, clue2])
        mock_repo.find_prev_task_data = AsyncMock(return_value=(0, 3))
        mock_repo.find_next_task_data = AsyncMock(return_value=(0, 5))

        user = SimpleNamespace(user_id=1, total_score=100)
        info = await get_task_info(0, 4, current_user=user, db=AsyncMock())
        self.assertEqual(
            info["expected_result"],
            {"columns": ["start_date"], "data": [["1941-06-22"]], "row_count": 1},
        )
        purchased = await purchase_expected_result(
            0, 4, current_user=user, repo=mock_repo, db=AsyncMock()
        )
        self.assertEqual(
            purchased["expected_result"],
            {"columns": ["start_date"], "data": [["1941-06-22"]], "row_count": 1},
        )

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_dml_rejects_literal_and_wrong_order_with_hint(
        self, mock_log, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.check_and_reward_task = AsyncMock(return_value=self._reward_payload(False))
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=1,
                correct_query="SELECT start_date FROM battle ORDER BY start_date",
                expected_result={
                    "columns": ["start_date"],
                    "data": [["1941-06-22"], ["1945-04-16"]],
                    "row_count": 2,
                    "order_required": True,
                    "order_keys": [{"column": "start_date", "direction": "asc"}],
                },
            )
        )
        mock_sql_executor.has_schema = AsyncMock(return_value=True)
        mock_sql_executor.execute_sql = AsyncMock(
            return_value={"columns": ["start_date"], "data": [["1941-06-22"], ["1945-04-16"]]}
        )
        res_lit = await submit_sql_query(
            0, 4, SQLRequest(sql_query="VALUES ('1941-06-22'), ('1945-04-16')"),
            current_user=SimpleNamespace(user_id=1, total_score=100),
            db=AsyncMock(),
            achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
        )
        self.assertFalse(res_lit["is_correct"])
        self.assertTrue(res_lit["hint"])
        mock_sql_executor.has_schema.assert_not_awaited()

        mock_sql_executor.execute_sql = AsyncMock(
            return_value={"columns": ["start_date"], "data": [["1945-04-16"], ["1941-06-22"]]}
        )
        res_ord = await submit_sql_query(
            0, 4, SQLRequest(sql_query="SELECT start_date FROM battle ORDER BY start_date DESC"),
            current_user=SimpleNamespace(user_id=1, total_score=100),
            db=AsyncMock(),
            achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
        )
        self.assertFalse(res_ord["is_correct"])
        self.assertIn("start_date", res_ord["hint"])

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_dml_game_hidden_dual_run_passes(
        self, mock_log, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.check_and_reward_task = AsyncMock(return_value=self._reward_payload(True))
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=2,
                correct_query="SELECT unit_name FROM military_unit ORDER BY unit_id",
                expected_result={
                    "columns": ["unit_name"],
                    "data": [["Alpha"], ["Beta"]],
                    "row_count": 2,
                    "order_required": True,
                    "order_keys": [{"column": "unit_id", "direction": "asc"}],
                    "tie_group_sizes": [1, 1],
                },
            )
        )
        mock_sql_executor.has_schema = AsyncMock(return_value=True)
        public_res = {"columns": ["unit_name"], "data": [["Alpha"], ["Beta"]], "row_count": 2}
        hidden_user = {"columns": ["unit_name"], "data": [["Alpha"], ["Beta"], ["Edge"]], "row_count": 3}
        hidden_ref = {"columns": ["unit_name"], "data": [["Alpha"], ["Beta"], ["Edge"]], "row_count": 3}
        mock_sql_executor.execute_sql = AsyncMock(side_effect=[public_res, hidden_user])
        mock_sql_executor.execute_reference_sql = AsyncMock(return_value=hidden_ref)

        res = await submit_sql_query(
            1, 7, SQLRequest(sql_query="SELECT unit_name FROM military_unit ORDER BY unit_id"),
            current_user=SimpleNamespace(user_id=1, total_score=100),
            db=AsyncMock(),
            achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
        )
        self.assertTrue(res["is_correct"], res["hint"])
        self.assertEqual(res["data"], [["Alpha"], ["Beta"]])
        self.assertEqual(mock_sql_executor.execute_sql.await_count, 2)
        self.assertEqual(
            mock_sql_executor.execute_sql.await_args_list[1].kwargs,
            {"schema": "game_hidden"},
        )
        mock_sql_executor.execute_reference_sql.assert_awaited_once_with(
            "SELECT unit_name FROM military_unit ORDER BY unit_id",
            schema="game_hidden",
        )

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_dml_game_hidden_mismatch_drops_tie_group_sizes_and_hides_values(
        self, mock_log, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.check_and_reward_task = AsyncMock(return_value=self._reward_payload(False))
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=3,
                correct_query="SELECT unit_name FROM military_unit WHERE eff >= 70 ORDER BY unit_id",
                expected_result={
                    "columns": ["unit_name"],
                    "data": [["Alpha"], ["Beta"]],
                    "row_count": 2,
                    "order_required": True,
                    "order_keys": [{"column": "unit_id", "direction": "asc"}],
                    # If leaked to game_hidden, sum(tie_group_sizes)==2 would differ from hidden len==3.
                    "tie_group_sizes": [1, 1],
                },
            )
        )
        mock_sql_executor.has_schema = AsyncMock(return_value=True)
        public_res = {"columns": ["unit_name"], "data": [["Alpha"], ["Beta"]], "row_count": 2}
        hidden_user = {"columns": ["unit_name"], "data": [["Alpha"], ["Beta"]], "row_count": 2}
        hidden_ref = {
            "columns": ["unit_name"],
            "data": [["Alpha"], ["Beta"], ["SecretBoundary90"]],
            "row_count": 3,
        }
        mock_sql_executor.execute_sql = AsyncMock(side_effect=[public_res, hidden_user])
        mock_sql_executor.execute_reference_sql = AsyncMock(return_value=hidden_ref)

        with patch("src.api.task.check_dml_result", wraps=check_dml_result) as mock_check:
            res = await submit_sql_query(
                0, 22, SQLRequest(sql_query="SELECT unit_name FROM military_unit WHERE eff > 70"),
                current_user=SimpleNamespace(user_id=1, total_score=100),
                db=AsyncMock(),
                achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
            )
        self.assertFalse(res["is_correct"])
        self.assertEqual(res["columns"], ["unit_name"])
        self.assertEqual(res["data"], [["Alpha"], ["Beta"]])
        self.assertNotIn("SecretBoundary90", res["hint"])
        self.assertNotIn("3", res["hint"])
        self.assertNotIn("2", res["hint"])
        hidden_call_kwargs = mock_check.call_args.kwargs
        self.assertTrue(hidden_call_kwargs["hide_expected_values"])
        self.assertNotIn("tie_group_sizes", hidden_call_kwargs["expected_result"])

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_dml_game_hidden_runtime_error_and_reference_error(
        self, mock_log, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=4,
                correct_query="SELECT eff FROM military_unit",
                expected_result={"columns": ["eff"], "data": [[80.0]], "row_count": 1},
            )
        )
        mock_sql_executor.has_schema = AsyncMock(return_value=True)
        public_res = {"columns": ["eff"], "data": [[80.0]], "row_count": 1}

        # User query crashes on game_hidden (e.g. division by zero without NULLIF)
        mock_repo.check_and_reward_task = AsyncMock(return_value=self._reward_payload(False))
        mock_sql_executor.execute_reference_sql = AsyncMock(return_value=public_res)
        mock_sql_executor.execute_sql = AsyncMock(
            side_effect=[public_res, HTTPException(status_code=400, detail="division by zero secret_tbl")]
        )
        with self.assertLogs("api.task", level="WARNING"):
            res_err = await submit_sql_query(
                2, 10, SQLRequest(sql_query="SELECT 1 / eff AS eff FROM military_unit"),
                current_user=SimpleNamespace(user_id=1, total_score=100),
                db=AsyncMock(),
                achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
            )
        self.assertFalse(res_err["is_correct"])
        self.assertEqual(res_err["data"], [[80.0]])
        self.assertNotIn("secret_tbl", res_err["hint"])
        self.assertIn("скрытом", res_err["hint"].lower())

        # Reference query failure does not penalize student
        mock_repo.check_and_reward_task = AsyncMock(return_value=self._reward_payload(True))
        mock_sql_executor.execute_sql = AsyncMock(return_value=public_res)
        mock_sql_executor.execute_reference_sql = AsyncMock(side_effect=RuntimeError("ref bug"))
        with self.assertLogs("api.task", level="ERROR"):
            res_ref_err = await submit_sql_query(
                2, 10, SQLRequest(sql_query="SELECT eff FROM military_unit"),
                current_user=SimpleNamespace(user_id=1, total_score=100),
                db=AsyncMock(),
                achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
            )
        self.assertTrue(res_ref_err["is_correct"])

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_dml_skips_game_hidden_when_missing_or_no_correct_query(
        self, mock_log, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.check_and_reward_task = AsyncMock(return_value=self._reward_payload(True))
        public_res = {"columns": ["name"], "data": [["Alpha"]], "row_count": 1}
        mock_sql_executor.execute_sql = AsyncMock(return_value=public_res)
        mock_sql_executor.execute_reference_sql = AsyncMock()
        mock_sql_executor.has_schema = AsyncMock(return_value=False)

        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=5,
                correct_query="SELECT name FROM military_unit",
                expected_result={"columns": ["name"], "data": [["Alpha"]], "row_count": 1},
            )
        )
        res_no_schema = await submit_sql_query(
            0, 1, SQLRequest(sql_query="SELECT name FROM military_unit"),
            current_user=SimpleNamespace(user_id=1, total_score=100),
            db=AsyncMock(),
            achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
        )
        self.assertTrue(res_no_schema["is_correct"])
        mock_sql_executor.execute_reference_sql.assert_not_awaited()

        mock_sql_executor.has_schema = AsyncMock(return_value=True)
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=6,
                correct_query="   ",
                expected_result={"columns": ["name"], "data": [["Alpha"]], "row_count": 1},
            )
        )
        res_no_query = await submit_sql_query(
            0, 2, SQLRequest(sql_query="SELECT name FROM military_unit"),
            current_user=SimpleNamespace(user_id=1, total_score=100),
            db=AsyncMock(),
            achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
        )
        self.assertTrue(res_no_query["is_correct"])
        mock_sql_executor.execute_reference_sql.assert_not_awaited()


if __name__ == "__main__":
    unittest.main()
