"""DML submission checker, AST anti-cheat validator, and value serialization helpers."""

from __future__ import annotations

from collections import Counter, defaultdict, deque
from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal
import json
import math
from typing import Any, Sequence

import sqlglot
import sqlglot.expressions as exp

DEFAULT_NUMERIC_TOLERANCE = 1e-6
_PRECISION_MISMATCH_WINDOW = 0.05

DML_INTERNAL_METADATA_KEYS = frozenset(
    {
        "order_required",
        "order_keys",
        "strict_order",
        "column_order_strict",
        "numeric_tolerance",
        "required_constructs",
        "allow_string_number_coercion",
        "tie_group_sizes",
    }
)

_SIMPLE_CONSTRUCTS: dict[str, tuple[type[exp.Expression], str]] = {
    "cte": (exp.CTE, "обобщённое табличное выражение (CTE / WITH)"),
    "window": (exp.Window, "оконную функцию (OVER)"),
    "join": (exp.Join, "соединение таблиц (JOIN)"),
}

_KIND_TO_RU: dict[str, str] = {
    "number": "число",
    "string": "строка",
    "bool": "логическое значение",
    "null": "NULL",
}

_REASON_PRIORITY: dict[str, int] = {
    "whitespace_mismatch": 0,
    "type_mismatch": 1,
    "precision_mismatch": 2,
    "null_mismatch": 3,
    "value_mismatch": 4,
}

_REASON_CATEGORY_RU: dict[str, str] = {
    "whitespace_mismatch": "лишние начальные или конечные пробелы",
    "type_mismatch": "несовпадение типа данных",
    "precision_mismatch": "несовпадение точности или округления",
    "null_mismatch": "несовпадение NULL",
    "value_mismatch": "несовпадение значения",
}


@dataclass(frozen=True)
class DMLCheckResult:
    """Structured outcome of DML AST or result verification."""

    is_correct: bool
    reason_code: str = "ok"
    hint: str = ""


def serialize_sql_value(value: Any) -> Any:
    """Normalize DB scalar values for JSON storage and comparison."""
    if isinstance(value, (date, datetime)):
        return value.isoformat()
    if isinstance(value, Decimal):
        return float(value)
    return value


def strip_dml_metadata(payload: dict[str, Any]) -> dict[str, Any]:
    """Return only public expected_result fields without leaking checker metadata."""
    if not isinstance(payload, dict):
        return payload
    data = payload.get("data", [])
    return {
        "columns": list(payload.get("columns") or []),
        "data": data,
        "row_count": payload.get(
            "row_count", len(data) if isinstance(data, list) else 0
        ),
    }


def _clean_query(query: str) -> str:
    if not query:
        return ""
    cleaned = query.strip()
    while cleaned and cleaned[-1] in "; \n\r\t":
        cleaned = cleaned.rstrip("; \n\r\t").strip()
    return cleaned


def _has_generate_series(statements: Sequence[exp.Expression]) -> bool:
    for stmt in statements:
        if any(stmt.find_all(exp.GenerateSeries)):
            return True
        for func in stmt.find_all(exp.Anonymous, exp.Func):
            if isinstance(func, exp.Anonymous):
                name = func.name
            else:
                name = func.sql_name() if hasattr(func, "sql_name") else func.key
            if (name or "").lower() == "generate_series":
                return True
    return False


def _has_union_all(statements: Sequence[exp.Expression]) -> bool:
    for stmt in statements:
        for union in stmt.find_all(exp.Union):
            if not union.args.get("distinct"):
                return True
    return False


def _has_subquery(statements: Sequence[exp.Expression]) -> bool:
    for stmt in statements:
        if any(stmt.find_all(exp.Subquery)):
            return True
        if any(stmt.find_all(exp.Exists)):
            return True
        for in_node in stmt.find_all(exp.In):
            if in_node.args.get("query") is not None:
                return True
        for quant in stmt.find_all(exp.Any, exp.All):
            if isinstance(quant.this, exp.Subqueryable):
                return True
    return False


def validate_dml_ast(
    sql_query: str,
    required_constructs: Sequence[str] = (),
) -> DMLCheckResult:
    """Validate DML query AST against literal-only cheats, explicit schemas, and required SQL constructs."""
    clean_query = _clean_query(sql_query)
    if not clean_query:
        return DMLCheckResult(
            is_correct=False,
            reason_code="ast_parse_error",
            hint="Пустой SQL-запрос",
        )

    try:
        statements = [
            s for s in sqlglot.parse(clean_query, read="postgres") if s is not None
        ]
    except sqlglot.errors.SqlglotError as exc:
        return DMLCheckResult(
            is_correct=False,
            reason_code="ast_parse_error",
            hint=f"Ошибка разбора SQL-запроса: {exc}",
        )

    if not statements:
        return DMLCheckResult(
            is_correct=False,
            reason_code="ast_parse_error",
            hint="Пустой SQL-запрос",
        )

    if len(statements) > 1:
        return DMLCheckResult(
            is_correct=False,
            reason_code="ast_multi_statement",
            hint="Разрешён только один SQL-запрос за одну проверку",
        )

    cte_names = {
        cte.alias_or_name.lower()
        for stmt in statements
        for cte in stmt.find_all(exp.CTE)
        if cte.alias_or_name
    }
    all_tables = [table for stmt in statements for table in stmt.find_all(exp.Table)]
    real_tables = [
        table
        for table in all_tables
        if table.name and table.name.strip() and table.name.lower() not in cte_names
    ]

    if not real_tables:
        return DMLCheckResult(
            is_correct=False,
            reason_code="ast_no_tables",
            hint=(
                "Запрос должен обращаться к таблицам базы данных, "
                "а не состоять только из литералов или VALUES"
            ),
        )

    for table in all_tables:
        schema_name = (table.db or "").strip()
        catalog_name = (table.catalog or "").strip()
        if schema_name or catalog_name:
            qualifier = f"{catalog_name}.{schema_name}".strip(".")
            return DMLCheckResult(
                is_correct=False,
                reason_code="ast_forbidden_schema",
                hint=(
                    f"Явное указание схемы '{qualifier}' запрещено: "
                    "обращайтесь к таблицам без префикса схемы"
                ),
            )

    for raw_construct in required_constructs or ():
        construct = str(raw_construct).strip().lower()
        if construct == "union_all":
            if not _has_union_all(statements):
                return DMLCheckResult(
                    is_correct=False,
                    reason_code="ast_missing_construct",
                    hint="Запрос должен использовать оператор UNION ALL",
                )
        elif construct == "generate_series":
            if not _has_generate_series(statements):
                return DMLCheckResult(
                    is_correct=False,
                    reason_code="ast_missing_construct",
                    hint="Запрос должен использовать функцию generate_series",
                )
        elif construct == "subquery":
            if not _has_subquery(statements):
                return DMLCheckResult(
                    is_correct=False,
                    reason_code="ast_missing_construct",
                    hint="Запрос должен использовать подзапрос",
                )
        elif construct in _SIMPLE_CONSTRUCTS:
            node_cls, label = _SIMPLE_CONSTRUCTS[construct]
            if not any(any(stmt.find_all(node_cls)) for stmt in statements):
                return DMLCheckResult(
                    is_correct=False,
                    reason_code="ast_missing_construct",
                    hint=f"Запрос должен использовать {label}",
                )
        else:
            return DMLCheckResult(
                is_correct=False,
                reason_code="ast_missing_construct",
                hint=f"Неизвестная обязательная конструкция: {raw_construct}",
            )

    return DMLCheckResult(is_correct=True, reason_code="ok", hint="")


def _validate_and_align_columns(
    user_columns: Sequence[str],
    expected_columns: Sequence[str],
    user_rows: list[list[Any]],
    column_order_strict: bool = True,
) -> tuple[list[list[Any]], DMLCheckResult | None]:
    if not expected_columns:
        return user_rows, None

    expected_str = [str(c) for c in expected_columns]
    user_str = [str(c) for c in user_columns]

    if len(user_str) != len(expected_str):
        expected_list = ", ".join(expected_str)
        return user_rows, DMLCheckResult(
            is_correct=False,
            reason_code="column_count_mismatch",
            hint=(
                f"Несовпадение количества столбцов: ожидается {len(expected_str)} "
                f"({expected_list}), получено {len(user_str)}"
            ),
        )

    u_lower = [c.lower() for c in user_str]
    e_lower = [c.lower() for c in expected_str]

    if column_order_strict:
        for idx, (exp_col, usr_col) in enumerate(zip(expected_str, user_str)):
            if usr_col.lower() != exp_col.lower():
                if exp_col.lower() in u_lower:
                    pos = u_lower.index(exp_col.lower())
                    return user_rows, DMLCheckResult(
                        is_correct=False,
                        reason_code="column_order_mismatch",
                        hint=(
                            f"Ожидался столбец '{exp_col}', получено '{usr_col}' "
                            f"(неверный порядок столбцов: '{exp_col}' найден на позиции "
                            f"{pos + 1}, ожидается позиция {idx + 1})"
                        ),
                    )
                return user_rows, DMLCheckResult(
                    is_correct=False,
                    reason_code="column_name_mismatch",
                    hint=f"Ожидался столбец '{exp_col}', получено '{usr_col}'",
                )
        return user_rows, None

    u_counts = Counter(u_lower)
    e_counts = Counter(e_lower)
    if u_counts != e_counts:
        missing = next(
            (col for col in expected_str if u_counts[col.lower()] < e_counts[col.lower()]),
            expected_str[0],
        )
        extra = next(
            (col for col in user_str if u_counts[col.lower()] > e_counts[col.lower()]),
            user_str[0],
        )
        return user_rows, DMLCheckResult(
            is_correct=False,
            reason_code="column_name_mismatch",
            hint=f"Ожидался столбец '{missing}', получено '{extra}'",
        )

    positions: dict[str, deque[int]] = defaultdict(deque)
    for idx, name in enumerate(u_lower):
        positions[name].append(idx)
    perm = [positions[name].popleft() for name in e_lower]
    aligned_rows = [
        [row[idx] for idx in perm] if len(row) == len(user_str) else list(row)
        for row in user_rows
    ]
    return aligned_rows, None


def _normalize_cell(value: Any) -> Any:
    if isinstance(value, (date, datetime)):
        return value.isoformat()
    return value


def _value_kind(value: Any) -> str:
    if value is None:
        return "null"
    if isinstance(value, bool):
        return "bool"
    if isinstance(value, (int, float, Decimal)):
        return "number"
    if isinstance(value, (date, datetime, str)):
        return "string"
    return type(value).__name__


def _try_parse_number(raw: str) -> float | None:
    stripped = raw.strip()
    if not stripped:
        return None
    try:
        parsed = float(stripped)
    except ValueError:
        return None
    if not math.isfinite(parsed):
        return None
    return parsed


def _compare_numbers(
    u_num: float,
    e_num: float,
    numeric_tolerance: float,
) -> tuple[bool, bool, str | None]:
    if math.isnan(u_num) or math.isnan(e_num):
        if math.isnan(u_num) and math.isnan(e_num):
            return True, True, None
        return False, False, "value_mismatch"
    if math.isinf(u_num) or math.isinf(e_num):
        return (True, True, None) if u_num == e_num else (False, False, "value_mismatch")
    if u_num == e_num:
        return True, True, None
    if math.isclose(u_num, e_num, rel_tol=1e-9, abs_tol=numeric_tolerance):
        return True, False, None
    if abs(u_num - e_num) <= _PRECISION_MISMATCH_WINDOW:
        return False, False, "precision_mismatch"
    return False, False, "value_mismatch"


def _cells_equal(
    u_val: Any,
    e_val: Any,
    numeric_tolerance: float = DEFAULT_NUMERIC_TOLERANCE,
    allow_string_number_coercion: bool = False,
) -> tuple[bool, bool, str | None]:
    """Compare two normalized cells, returning (is_equal, is_exact, mismatch_reason)."""
    u = _normalize_cell(u_val)
    e = _normalize_cell(e_val)
    u_kind = _value_kind(u)
    e_kind = _value_kind(e)

    if u_kind == "null" or e_kind == "null":
        if u_kind == "null" and e_kind == "null":
            return True, True, None
        return False, False, "null_mismatch"

    if u_kind == "bool" or e_kind == "bool":
        if u_kind == "bool" and e_kind == "bool":
            return (True, True, None) if u == e else (False, False, "value_mismatch")
        return False, False, "type_mismatch"

    if u_kind == "number" and e_kind == "number":
        return _compare_numbers(float(u), float(e), numeric_tolerance)

    if {u_kind, e_kind} == {"string", "number"}:
        if allow_string_number_coercion:
            if u_kind == "string":
                parsed = _try_parse_number(u)
                if parsed is not None:
                    is_eq, _, reason = _compare_numbers(parsed, float(e), numeric_tolerance)
                    return is_eq, False, reason
            else:
                parsed = _try_parse_number(e)
                if parsed is not None:
                    is_eq, _, reason = _compare_numbers(float(u), parsed, numeric_tolerance)
                    return is_eq, False, reason
        return False, False, "type_mismatch"

    if u_kind == "string" and e_kind == "string":
        if u == e:
            return True, True, None
        if u.strip() == e.strip():
            return False, False, "whitespace_mismatch"
        return False, False, "value_mismatch"

    if u_kind != e_kind:
        return False, False, "type_mismatch"
    return (True, True, None) if u == e else (False, False, "value_mismatch")


def _rows_equal(
    u_row: Sequence[Any],
    e_row: Sequence[Any],
    numeric_tolerance: float,
    allow_string_number_coercion: bool,
) -> bool:
    if len(u_row) != len(e_row):
        return False
    return all(
        _cells_equal(u_cell, e_cell, numeric_tolerance, allow_string_number_coercion)[0]
        for u_cell, e_cell in zip(u_row, e_row)
    )


def _exact_cell_key(value: Any) -> tuple[str, Any]:
    norm = _normalize_cell(value)
    kind = _value_kind(norm)
    if kind == "null":
        return ("null", None)
    if kind == "number":
        if isinstance(norm, Decimal) and norm.is_nan():
            return ("number", "nan")
        if isinstance(norm, float) and math.isnan(norm):
            return ("number", "nan")
        return ("number", norm)
    try:
        hash(norm)
    except TypeError:
        if isinstance(norm, (list, dict)):
            return (
                kind,
                json.dumps(norm, sort_keys=True, ensure_ascii=False, default=str),
            )
        return (kind, repr(norm))
    return (kind, norm)


def _exact_row_key(row: Sequence[Any]) -> tuple[tuple[str, Any], ...]:
    return tuple(_exact_cell_key(cell) for cell in row)


def _non_numeric_signature(row: Sequence[Any]) -> tuple[Any, ...]:
    sig: list[Any] = []
    for cell in row:
        key = _exact_cell_key(cell)
        sig.append(("number",) if key[0] == "number" else key)
    return tuple(sig)


def _bipartite_perfect_match(adj: list[list[int]], right_count: int) -> bool:
    left_count = len(adj)
    if left_count != right_count:
        return False
    match_right = [-1] * right_count

    def _augment(u: int, seen: list[bool]) -> bool:
        for v in adj[u]:
            if seen[v]:
                continue
            seen[v] = True
            if match_right[v] == -1 or _augment(match_right[v], seen):
                match_right[v] = u
                return True
        return False

    for u in range(left_count):
        seen = [False] * right_count
        if not _augment(u, seen):
            return False
    return True


def _format_cell_mismatch(
    *,
    col_label: str,
    row_idx: int,
    reason: str,
    u_val: Any,
    e_val: Any,
    hide_expected_values: bool,
) -> DMLCheckResult:
    if hide_expected_values:
        category = _REASON_CATEGORY_RU.get(reason, "несовпадение значения")
        return DMLCheckResult(
            is_correct=False,
            reason_code=reason,
            hint=(
                "Результат не совпадает на скрытом наборе данных: "
                f"обнаружено расхождение в столбце '{col_label}' ({category})"
            ),
        )

    if reason == "type_mismatch":
        exp_ru = _KIND_TO_RU.get(_value_kind(_normalize_cell(e_val)), "другой тип")
        usr_ru = _KIND_TO_RU.get(_value_kind(_normalize_cell(u_val)), "другой тип")
        hint = (
            f"Несовпадение типа в столбце '{col_label}' (строка {row_idx}): "
            f"ожидается {exp_ru}, получено {usr_ru} (проверьте преобразование типов)"
        )
    elif reason == "whitespace_mismatch":
        hint = (
            f"Обнаружены лишние начальные или конечные пробелы в столбце "
            f"'{col_label}' (строка {row_idx})"
        )
    elif reason == "precision_mismatch":
        hint = (
            f"Несовпадение точности или округления в столбце "
            f"'{col_label}' (строка {row_idx})"
        )
    elif reason == "null_mismatch":
        hint = f"Несовпадение значения NULL в столбце '{col_label}' (строка {row_idx})"
    else:
        hint = f"Несовпадение значения в столбце '{col_label}' (строка {row_idx})"

    return DMLCheckResult(is_correct=False, reason_code=reason, hint=hint)


def _diagnose_multiset_mismatch(
    rem_user: Sequence[tuple[int, Sequence[Any]]],
    rem_expected: Sequence[Sequence[Any]],
    expected_columns: Sequence[str],
    numeric_tolerance: float,
    allow_string_number_coercion: bool,
    hide_expected_values: bool,
) -> DMLCheckResult:
    orig_idx, u_row = rem_user[0]
    best_score: tuple[int, int] | None = None
    best_info: tuple[int, str, Any, Any] | None = None

    for e_row in rem_expected:
        mismatches: list[tuple[int, str, Any, Any]] = []
        for col_idx, (u_val, e_val) in enumerate(zip(u_row, e_row)):
            is_eq, _, reason = _cells_equal(
                u_val, e_val, numeric_tolerance, allow_string_number_coercion
            )
            if not is_eq:
                mismatches.append((col_idx, reason or "value_mismatch", u_val, e_val))
        if not mismatches:
            continue
        mismatches.sort(key=lambda item: (_REASON_PRIORITY.get(item[1], 99), item[0]))
        primary = mismatches[0]
        score = (len(mismatches), _REASON_PRIORITY.get(primary[1], 99))
        if best_score is None or score < best_score:
            best_score = score
            best_info = primary

    if best_info is None:
        return DMLCheckResult(
            is_correct=False,
            reason_code="value_mismatch",
            hint="Набор строк не совпадает с ожидаемым",
        )

    col_idx, reason, u_val, e_val = best_info
    col_label = (
        str(expected_columns[col_idx])
        if col_idx < len(expected_columns)
        else f"#{col_idx + 1}"
    )
    return _format_cell_mismatch(
        col_label=col_label,
        row_idx=orig_idx + 1,
        reason=reason,
        u_val=u_val,
        e_val=e_val,
        hide_expected_values=hide_expected_values,
    )


def _match_multiset(
    user_rows: Sequence[Sequence[Any]],
    expected_rows: Sequence[Sequence[Any]],
    expected_columns: Sequence[str],
    numeric_tolerance: float = DEFAULT_NUMERIC_TOLERANCE,
    allow_string_number_coercion: bool = False,
    hide_expected_values: bool = False,
) -> DMLCheckResult | None:
    if len(user_rows) != len(expected_rows):
        if hide_expected_values:
            hint = (
                "Результат не совпадает на скрытом наборе данных "
                "(проверьте фильтрацию, условия границ и группировку)"
            )
        else:
            hint = (
                f"Несовпадение количества строк: ожидается {len(expected_rows)}, "
                f"получено {len(user_rows)}"
            )
        return DMLCheckResult(
            is_correct=False,
            reason_code="row_count_mismatch",
            hint=hint,
        )

    expected_buckets: dict[tuple[tuple[str, Any], ...], deque[int]] = defaultdict(deque)
    for exp_idx, e_row in enumerate(expected_rows):
        expected_buckets[_exact_row_key(e_row)].append(exp_idx)

    rem_user: list[tuple[int, Sequence[Any]]] = []
    matched_expected: set[int] = set()
    for user_idx, u_row in enumerate(user_rows):
        key = _exact_row_key(u_row)
        bucket = expected_buckets.get(key)
        if bucket:
            matched_expected.add(bucket.popleft())
        else:
            rem_user.append((user_idx, u_row))

    if not rem_user:
        return None

    rem_expected = [
        e_row for exp_idx, e_row in enumerate(expected_rows) if exp_idx not in matched_expected
    ]

    if allow_string_number_coercion:
        groups: list[tuple[list[tuple[int, Sequence[Any]]], list[Sequence[Any]]]] = [
            (rem_user, rem_expected)
        ]
    else:
        user_by_sig: dict[tuple[Any, ...], list[tuple[int, Sequence[Any]]]] = defaultdict(list)
        exp_by_sig: dict[tuple[Any, ...], list[Sequence[Any]]] = defaultdict(list)
        for item in rem_user:
            user_by_sig[_non_numeric_signature(item[1])].append(item)
        for e_row in rem_expected:
            exp_by_sig[_non_numeric_signature(e_row)].append(e_row)
        all_sigs = set(user_by_sig) | set(exp_by_sig)
        groups = [(user_by_sig[sig], exp_by_sig[sig]) for sig in all_sigs]

    for u_group, e_group in groups:
        if len(u_group) != len(e_group):
            return _diagnose_multiset_mismatch(
                rem_user,
                rem_expected,
                expected_columns,
                numeric_tolerance,
                allow_string_number_coercion,
                hide_expected_values,
            )
        adj = [
            [
                j
                for j, e_row in enumerate(e_group)
                if _rows_equal(u_row, e_row, numeric_tolerance, allow_string_number_coercion)
            ]
            for _, u_row in u_group
        ]
        if not _bipartite_perfect_match(adj, len(e_group)):
            return _diagnose_multiset_mismatch(
                rem_user,
                rem_expected,
                expected_columns,
                numeric_tolerance,
                allow_string_number_coercion,
                hide_expected_values,
            )

    return None


def _compare_order_values(
    a_raw: Any,
    b_raw: Any,
    key_spec: dict[str, Any],
    numeric_tolerance: float,
) -> int:
    direction = str(key_spec.get("direction", "asc")).lower()
    default_nulls = "first" if direction == "desc" else "last"
    nulls = str(key_spec.get("nulls") or default_nulls).lower()
    mode = str(key_spec.get("mode", "value")).lower()

    a = _normalize_cell(a_raw)
    b = _normalize_cell(b_raw)

    if a is None and b is None:
        return 0
    if a is None:
        return -1 if nulls == "first" else 1
    if b is None:
        return 1 if nulls == "first" else -1

    if mode == "zero_last":
        a_zero = 1 if _value_kind(a) == "number" and float(a) == 0.0 else 0
        b_zero = 1 if _value_kind(b) == "number" and float(b) == 0.0 else 0
        return (a_zero > b_zero) - (a_zero < b_zero)

    a_kind = _value_kind(a)
    b_kind = _value_kind(b)
    if a_kind == "number" and b_kind == "number":
        af, bf = float(a), float(b)
        if math.isclose(af, bf, rel_tol=1e-9, abs_tol=numeric_tolerance):
            return 0
        cmp = -1 if af < bf else 1
    elif a_kind == "string" and b_kind == "string":
        # Python str comparison uses Unicode codepoints, matching PG 15 Alpine/musl / COLLATE "C".
        cmp = (a > b) - (a < b)
    elif a_kind == "bool" and b_kind == "bool":
        cmp = (int(a) > int(b)) - (int(a) < int(b))
    else:
        sa, sb = str(a), str(b)
        cmp = (sa > sb) - (sa < sb)

    return cmp if direction == "asc" else -cmp


def _compare_rows_by_keys(
    row_a: Sequence[Any],
    row_b: Sequence[Any],
    resolved_keys: Sequence[tuple[int, str, dict[str, Any]]],
    numeric_tolerance: float,
) -> tuple[int, str | None]:
    for col_idx, col_name, key_spec in resolved_keys:
        cmp = _compare_order_values(row_a[col_idx], row_b[col_idx], key_spec, numeric_tolerance)
        if cmp != 0:
            return cmp, col_name
    return 0, None


def _partition_tie_groups(
    rows: Sequence[Sequence[Any]],
    resolved_keys: Sequence[tuple[int, str, dict[str, Any]]],
    numeric_tolerance: float,
) -> list[tuple[int, list[Sequence[Any]]]]:
    if not rows:
        return []
    groups: list[tuple[int, list[Sequence[Any]]]] = []
    start = 0
    current = [rows[0]]
    for idx in range(1, len(rows)):
        cmp, _ = _compare_rows_by_keys(rows[idx - 1], rows[idx], resolved_keys, numeric_tolerance)
        if cmp == 0:
            current.append(rows[idx])
        else:
            groups.append((start, current))
            start = idx
            current = [rows[idx]]
    groups.append((start, current))
    return groups


def _check_strict_or_grouped_order(
    user_rows: Sequence[Sequence[Any]],
    expected_rows: Sequence[Sequence[Any]],
    expected_columns: Sequence[str],
    numeric_tolerance: float,
    allow_string_number_coercion: bool,
    tie_group_sizes: Sequence[int] | None,
    hide_expected_values: bool,
) -> DMLCheckResult | None:
    if tie_group_sizes:
        sizes = [int(s) for s in tie_group_sizes]
        if all(s > 0 for s in sizes) and sum(sizes) == len(expected_rows):
            offset = 0
            for size in sizes:
                u_slice = user_rows[offset : offset + size]
                e_slice = expected_rows[offset : offset + size]
                mismatch = _match_multiset(
                    u_slice,
                    e_slice,
                    expected_columns,
                    numeric_tolerance=numeric_tolerance,
                    allow_string_number_coercion=allow_string_number_coercion,
                    hide_expected_values=hide_expected_values,
                )
                if mismatch is not None:
                    col_label = str(expected_columns[0]) if expected_columns else "#1"
                    if hide_expected_values:
                        hint = "Нарушен порядок сортировки строк на скрытом наборе данных"
                    else:
                        hint = (
                            f"Нарушен порядок сортировки в строке {offset + 1} "
                            f"по столбцу '{col_label}'"
                        )
                    return DMLCheckResult(
                        is_correct=False,
                        reason_code="row_order_mismatch",
                        hint=hint,
                    )
                offset += size
            return None

    for idx, (u_row, e_row) in enumerate(zip(user_rows, expected_rows)):
        if not _rows_equal(u_row, e_row, numeric_tolerance, allow_string_number_coercion):
            diff_col = 0
            for col_idx, (u_cell, e_cell) in enumerate(zip(u_row, e_row)):
                if not _cells_equal(
                    u_cell, e_cell, numeric_tolerance, allow_string_number_coercion
                )[0]:
                    diff_col = col_idx
                    break
            col_label = (
                str(expected_columns[diff_col])
                if diff_col < len(expected_columns)
                else f"#{diff_col + 1}"
            )
            if hide_expected_values:
                hint = "Нарушен порядок сортировки строк на скрытом наборе данных"
            else:
                hint = (
                    f"Нарушен порядок сортировки в строке {idx + 1} "
                    f"по столбцу '{col_label}'"
                )
            return DMLCheckResult(
                is_correct=False,
                reason_code="row_order_mismatch",
                hint=hint,
            )
    return None


def _check_row_order(
    user_rows: Sequence[Sequence[Any]],
    expected_rows: Sequence[Sequence[Any]],
    expected_columns: Sequence[str],
    *,
    order_required: bool,
    order_keys: Sequence[dict[str, Any]],
    strict_order: bool,
    numeric_tolerance: float,
    allow_string_number_coercion: bool,
    tie_group_sizes: Sequence[int] | None,
    hide_expected_values: bool,
) -> DMLCheckResult | None:
    if not order_required or len(user_rows) <= 1:
        return None

    col_index = {str(col).lower(): idx for idx, col in enumerate(expected_columns)}
    resolved_keys: list[tuple[int, str, dict[str, Any]]] = []
    keys_complete = bool(order_keys)
    for key_spec in order_keys:
        col_name = str(key_spec.get("column", ""))
        idx = col_index.get(col_name.lower())
        if idx is None:
            keys_complete = False
            break
        resolved_keys.append((idx, col_name, key_spec))

    if strict_order or not keys_complete:
        return _check_strict_or_grouped_order(
            user_rows,
            expected_rows,
            expected_columns,
            numeric_tolerance,
            allow_string_number_coercion,
            tie_group_sizes,
            hide_expected_values,
        )

    for idx in range(len(user_rows) - 1):
        cmp, failing_col = _compare_rows_by_keys(
            user_rows[idx], user_rows[idx + 1], resolved_keys, numeric_tolerance
        )
        if cmp > 0:
            col_label = failing_col or resolved_keys[0][1]
            if hide_expected_values:
                hint = (
                    f"Нарушен порядок сортировки по столбцу '{col_label}' "
                    "на скрытом наборе данных"
                )
            else:
                hint = (
                    f"Нарушен порядок сортировки в строке {idx + 2} "
                    f"по столбцу '{col_label}'"
                )
            return DMLCheckResult(
                is_correct=False,
                reason_code="row_order_mismatch",
                hint=hint,
            )

    user_groups = _partition_tie_groups(user_rows, resolved_keys, numeric_tolerance)
    expected_groups = _partition_tie_groups(expected_rows, resolved_keys, numeric_tolerance)
    if len(user_groups) != len(expected_groups):
        if hide_expected_values:
            hint = "Нарушен порядок сортировки групп строк на скрытом наборе данных"
        else:
            hint = "Нарушен порядок сортировки в группе строк начиная со строки 1"
        return DMLCheckResult(
            is_correct=False,
            reason_code="tie_group_mismatch",
            hint=hint,
        )

    for (u_start, u_group), (_, e_group) in zip(user_groups, expected_groups):
        key_cmp, _ = _compare_rows_by_keys(
            u_group[0], e_group[0], resolved_keys, numeric_tolerance
        )
        if key_cmp != 0 or _match_multiset(
            u_group,
            e_group,
            expected_columns,
            numeric_tolerance=numeric_tolerance,
            allow_string_number_coercion=allow_string_number_coercion,
            hide_expected_values=hide_expected_values,
        ) is not None:
            if hide_expected_values:
                hint = "Нарушен порядок сортировки групп строк на скрытом наборе данных"
            else:
                hint = (
                    "Нарушен порядок сортировки в группе строк "
                    f"начиная со строки {u_start + 1}"
                )
            return DMLCheckResult(
                is_correct=False,
                reason_code="tie_group_mismatch",
                hint=hint,
            )

    return None


def check_dml_result(
    user_result: dict[str, Any],
    expected_result: dict[str, Any],
    *,
    hide_expected_values: bool = False,
) -> DMLCheckResult:
    """Verify DML result columns, multiset values with tolerances, and optional row ordering."""
    expected_columns = list(expected_result.get("columns") or [])
    user_columns = list(user_result.get("columns") or [])
    expected_rows = [list(row) for row in (expected_result.get("data") or [])]
    user_rows = [list(row) for row in (user_result.get("data") or [])]

    raw_col_strict = expected_result.get("column_order_strict")
    column_order_strict = True if raw_col_strict is None else bool(raw_col_strict)
    raw_tol = expected_result.get("numeric_tolerance")
    numeric_tolerance = (
        DEFAULT_NUMERIC_TOLERANCE if raw_tol is None else float(raw_tol)
    )
    order_required = bool(expected_result.get("order_required", False))
    order_keys = list(expected_result.get("order_keys") or [])
    strict_order = bool(expected_result.get("strict_order", False))
    allow_string_number_coercion = bool(
        expected_result.get("allow_string_number_coercion", False)
    )
    tie_group_sizes = expected_result.get("tie_group_sizes")

    aligned_user_rows, col_error = _validate_and_align_columns(
        user_columns=user_columns,
        expected_columns=expected_columns,
        user_rows=user_rows,
        column_order_strict=column_order_strict,
    )
    if col_error is not None:
        return col_error

    multiset_error = _match_multiset(
        user_rows=aligned_user_rows,
        expected_rows=expected_rows,
        expected_columns=expected_columns,
        numeric_tolerance=numeric_tolerance,
        allow_string_number_coercion=allow_string_number_coercion,
        hide_expected_values=hide_expected_values,
    )
    if multiset_error is not None:
        return multiset_error

    order_error = _check_row_order(
        user_rows=aligned_user_rows,
        expected_rows=expected_rows,
        expected_columns=expected_columns,
        order_required=order_required,
        order_keys=order_keys,
        strict_order=strict_order,
        numeric_tolerance=numeric_tolerance,
        allow_string_number_coercion=allow_string_number_coercion,
        tie_group_sizes=tie_group_sizes,
        hide_expected_values=hide_expected_values,
    )
    if order_error is not None:
        return order_error

    return DMLCheckResult(is_correct=True, reason_code="ok", hint="")


def check_dml_submission(
    sql_query: str,
    user_result: dict[str, Any],
    expected_result: dict[str, Any],
    *,
    hide_expected_values: bool = False,
) -> DMLCheckResult:
    """Run AST anti-cheat validation followed by DML result verification."""
    required_constructs = list(expected_result.get("required_constructs") or [])
    ast_result = validate_dml_ast(
        sql_query=sql_query,
        required_constructs=required_constructs,
    )
    if not ast_result.is_correct:
        return ast_result
    return check_dml_result(
        user_result=user_result,
        expected_result=expected_result,
        hide_expected_values=hide_expected_values,
    )
