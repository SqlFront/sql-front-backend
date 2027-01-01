"""CLI utility to verify, recompute, or export DML expected_result payloads on PostgreSQL 15."""

from __future__ import annotations

import argparse
import asyncio
import json
from pathlib import Path
import re
import sys
from typing import Any, Sequence

import sqlglot

BACKEND_ROOT = Path(__file__).resolve().parent.parent
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

from src.utils.dml_checker import serialize_sql_value

ALLOWED_SCHEMAS = frozenset({"public", "game_hidden"})


def to_asyncpg_dsn(url: str) -> str:
    """Convert SQLAlchemy asyncpg URLs to plain PostgreSQL DSNs for asyncpg.connect."""
    return re.sub(r"^postgresql\+[a-zA-Z0-9_]+:", "postgresql:", url)


def _clean_query(query: str) -> str:
    cleaned = (query or "").strip()
    while cleaned and cleaned[-1] in "; \n\r\t":
        cleaned = cleaned.rstrip("; \n\r\t").strip()
    return cleaned


def _parse_json_obj(raw: Any) -> dict[str, Any]:
    if isinstance(raw, dict):
        return dict(raw)
    if isinstance(raw, str):
        parsed = json.loads(raw)
        if isinstance(parsed, dict):
            return parsed
    return {}


def has_top_level_order_by(sql_query: str) -> bool:
    """Return True if the final SQL statement contains a top-level ORDER BY clause."""
    clean = _clean_query(sql_query)
    if not clean:
        return False
    try:
        statements = [s for s in sqlglot.parse(clean, read="postgres") if s is not None]
    except sqlglot.errors.SqlglotError:
        return False
    if not statements:
        return False
    return bool(statements[-1].args.get("order"))


def wrap_deterministic_query(
    sql_query: str,
    column_count: int,
    *,
    order_required: bool,
) -> str:
    """Wrap unordered queries in a deterministic ORDER BY 1, 2, ... subquery."""
    clean = _clean_query(sql_query)
    if order_required or column_count <= 0 or has_top_level_order_by(clean):
        return clean
    order_cols = ", ".join(str(i) for i in range(1, column_count + 1))
    return f"SELECT * FROM (\n{clean}\n) AS _ordered ORDER BY {order_cols}"


def serialize_result_rows(
    columns: Sequence[str],
    rows: Sequence[Sequence[Any]],
) -> dict[str, Any]:
    """Serialize query result columns and rows using shared serialize_sql_value."""
    data = [[serialize_sql_value(value) for value in row] for row in rows]
    return {
        "columns": list(columns),
        "data": data,
        "row_count": len(data),
    }


def merge_expected_result(
    existing: dict[str, Any] | None,
    fresh: dict[str, Any],
) -> dict[str, Any]:
    """Replace columns/data/row_count while preserving all checker metadata fields."""
    merged = dict(existing or {})
    merged["columns"] = list(fresh["columns"])
    merged["data"] = fresh["data"]
    merged["row_count"] = fresh["row_count"]
    return merged


def _values_strictly_equal(left: Any, right: Any) -> bool:
    if isinstance(left, bool) != isinstance(right, bool):
        return False
    if isinstance(left, list) and isinstance(right, list):
        return len(left) == len(right) and all(
            _values_strictly_equal(l_item, r_item) for l_item, r_item in zip(left, right)
        )
    if isinstance(left, dict) and isinstance(right, dict):
        return set(left.keys()) == set(right.keys()) and all(
            _values_strictly_equal(left[key], right[key]) for key in left
        )
    return left == right


def compare_expected_results(
    existing: dict[str, Any] | None,
    fresh: dict[str, Any],
) -> list[str]:
    """Return exact structural differences between stored and freshly computed results."""
    diffs: list[str] = []
    stored = existing or {}
    if not _values_strictly_equal(stored.get("columns"), fresh["columns"]):
        diffs.append(
            f"columns mismatch: stored={stored.get('columns')!r}, fresh={fresh['columns']!r}"
        )
    if not _values_strictly_equal(stored.get("row_count"), fresh["row_count"]):
        diffs.append(
            f"row_count mismatch: stored={stored.get('row_count')!r}, fresh={fresh['row_count']!r}"
        )
    if not _values_strictly_equal(stored.get("data"), fresh["data"]):
        diffs.append("data mismatch (values or row ordering differ)")
    return diffs


def _dollar_quote(text: str) -> str:
    tag = "expected_json"
    counter = 0
    delimiter = f"${tag}$"
    while delimiter in text:
        counter += 1
        delimiter = f"${tag}_{counter}$"
    return f"{delimiter}{text}{delimiter}"


def build_update_sql(task_global_id: int, merged_payload: dict[str, Any]) -> str:
    """Build an idempotent PostgreSQL UPDATE statement for tasks.expected_result."""
    payload_json = json.dumps(merged_payload, ensure_ascii=False)
    return (
        f"UPDATE tasks SET expected_result = {_dollar_quote(payload_json)}::jsonb "
        f"WHERE task_global_id = {int(task_global_id)};"
    )


def emit_sql_file(
    entries: Sequence[tuple[int, int, int, dict[str, Any]]],
    output_path: Path,
) -> None:
    """Write a transactional migration SQL file updating expected_result rows."""
    lines = [
        "-- Generated by scripts/recompute_dml_expected.py",
        "BEGIN;",
    ]
    for task_global_id, mission_id, task_id, merged_payload in entries:
        lines.append(f"-- mission {mission_id}, task {task_id}")
        lines.append(build_update_sql(task_global_id, merged_payload))
    lines.append("COMMIT;")
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


async def has_schema(game_conn: Any, schema_name: str) -> bool:
    """Check whether a schema exists in PostgreSQL pg_namespace."""
    exists = await game_conn.fetchval(
        "SELECT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = $1)",
        schema_name,
    )
    return bool(exists)


async def fetch_tasks_from_db(users_conn: Any) -> list[dict[str, Any]]:
    """Fetch mission 0-2 DML tasks from users_db."""
    rows = await users_conn.fetch(
        """
        SELECT task_global_id, mission_id, task_id, correct_query, expected_result
        FROM tasks
        WHERE mission_id IN (0, 1, 2)
        ORDER BY mission_id, task_id
        """
    )
    return [
        {
            "task_global_id": int(row["task_global_id"]),
            "mission_id": int(row["mission_id"]),
            "task_id": int(row["task_id"]),
            "correct_query": row["correct_query"],
            "expected_result": _parse_json_obj(row["expected_result"]),
        }
        for row in rows
    ]


async def execute_query_readonly(
    game_conn: Any,
    sql_query: str,
    *,
    schema: str = "public",
    order_required: bool = False,
) -> dict[str, Any]:
    """Execute a reference SQL query inside a READ ONLY transaction with isolated search_path."""
    if schema not in ALLOWED_SCHEMAS:
        raise ValueError(f"Unsupported schema: {schema!r}")
    clean = _clean_query(sql_query)
    if not clean:
        raise ValueError("Empty SQL query")

    async with game_conn.transaction(readonly=True):
        await game_conn.execute("SET LOCAL statement_timeout TO 5000")
        await game_conn.execute(f"SET LOCAL search_path TO {schema}")
        rows = await game_conn.fetch(clean)

        if rows:
            columns = list(rows[0].keys())
            wrapped = wrap_deterministic_query(
                clean, len(columns), order_required=order_required
            )
            if wrapped != clean:
                rows = await game_conn.fetch(wrapped)
                columns = list(rows[0].keys()) if rows else columns
        else:
            columns = []
            if hasattr(game_conn, "prepare"):
                stmt = await game_conn.prepare(clean)
                columns = [attr.name for attr in stmt.get_attributes()]

    return serialize_result_rows(columns, [list(row) for row in rows])


async def run_recompute(
    users_conn: Any,
    game_conn: Any,
    *,
    mode: str,
    emit_sql_path: Path | None = None,
    manifest_tasks: list[dict[str, Any]] | None = None,
    check_hidden: bool = True,
) -> dict[str, Any]:
    """Run check, apply, or emit-sql workflow over DML tasks."""
    if mode not in {"check", "apply", "emit-sql"}:
        raise ValueError(f"Unsupported mode: {mode!r}")

    tasks = (
        manifest_tasks
        if manifest_tasks is not None
        else await fetch_tasks_from_db(users_conn)
    )
    hidden_available = check_hidden and await has_schema(game_conn, "game_hidden")

    mismatches: list[dict[str, Any]] = []
    hidden_errors: list[dict[str, Any]] = []
    skipped: list[dict[str, Any]] = []
    updates: list[tuple[int, int, int, dict[str, Any]]] = []
    checked_count = 0

    for task in tasks:
        task_global_id = int(task["task_global_id"])
        mission_id = int(task["mission_id"])
        task_id = int(task["task_id"])
        correct_query = (task.get("correct_query") or "").strip()
        existing = _parse_json_obj(task.get("expected_result"))
        if not correct_query:
            skipped.append(
                {
                    "task_global_id": task_global_id,
                    "mission_id": mission_id,
                    "task_id": task_id,
                    "reason": "missing correct_query",
                }
            )
            continue

        order_required = bool(existing.get("order_required", False))
        fresh = await execute_query_readonly(
            game_conn,
            correct_query,
            schema="public",
            order_required=order_required,
        )

        if hidden_available:
            try:
                await execute_query_readonly(
                    game_conn,
                    correct_query,
                    schema="game_hidden",
                    order_required=order_required,
                )
            except Exception as exc:
                hidden_errors.append(
                    {
                        "task_global_id": task_global_id,
                        "mission_id": mission_id,
                        "task_id": task_id,
                        "error": str(exc),
                    }
                )

        diffs = compare_expected_results(existing, fresh)
        merged = merge_expected_result(existing, fresh)
        checked_count += 1
        if diffs:
            mismatches.append(
                {
                    "task_global_id": task_global_id,
                    "mission_id": mission_id,
                    "task_id": task_id,
                    "diffs": diffs,
                }
            )
            updates.append((task_global_id, mission_id, task_id, merged))

    updated_count = 0
    if mode == "apply":
        async with users_conn.transaction():
            for task_global_id, _, _, merged in updates:
                await users_conn.execute(
                    "UPDATE tasks SET expected_result = $1::jsonb WHERE task_global_id = $2",
                    json.dumps(merged, ensure_ascii=False),
                    task_global_id,
                )
                updated_count += 1
    elif mode == "emit-sql":
        if emit_sql_path is None:
            raise ValueError("emit_sql_path is required for emit-sql mode")
        emit_sql_file(updates, emit_sql_path)

    if mode == "check":
        exit_code = 1 if (mismatches or hidden_errors) else 0
    else:
        exit_code = 1 if hidden_errors else 0

    return {
        "checked": checked_count,
        "mismatches": mismatches,
        "updated": updated_count,
        "hidden_errors": hidden_errors,
        "skipped": skipped,
        "exit_code": exit_code,
    }


def _load_manifest(manifest_path: Path) -> list[dict[str, Any]]:
    raw = json.loads(manifest_path.read_text(encoding="utf-8"))
    if not isinstance(raw, list):
        raise ValueError("Manifest JSON must be a list of task objects")
    return raw


async def _run_cli(args: argparse.Namespace) -> int:
    import asyncpg

    from config import settings

    if args.check:
        mode = "check"
        emit_sql_path = None
    elif args.apply:
        mode = "apply"
        emit_sql_path = None
    else:
        mode = "emit-sql"
        emit_sql_path = Path(args.emit_sql)

    manifest_tasks = _load_manifest(Path(args.manifest)) if args.manifest else None
    game_dsn = to_asyncpg_dsn(args.game_db_url or settings.GAME_DATABASE_URL)

    game_conn = await asyncpg.connect(game_dsn, timeout=10)
    users_conn = None
    try:
        if manifest_tasks is None or mode == "apply":
            users_dsn = to_asyncpg_dsn(args.users_db_url or settings.DATABASE_URL)
            users_conn = await asyncpg.connect(users_dsn, timeout=10)
        summary = await run_recompute(
            users_conn,
            game_conn,
            mode=mode,
            emit_sql_path=emit_sql_path,
            manifest_tasks=manifest_tasks,
            check_hidden=not args.no_hidden_check,
        )
    finally:
        await game_conn.close()
        if users_conn is not None:
            await users_conn.close()

    print(
        f"[{mode}] checked={summary['checked']} mismatches={len(summary['mismatches'])} "
        f"updated={summary['updated']} hidden_errors={len(summary['hidden_errors'])} "
        f"skipped={len(summary['skipped'])}"
    )
    for item in summary["mismatches"]:
        print(
            f"  MISMATCH {item['mission_id']}.{item['task_id']} "
            f"(id={item['task_global_id']}): {'; '.join(item['diffs'])}"
        )
    for item in summary["hidden_errors"]:
        print(
            f"  HIDDEN_ERROR {item['mission_id']}.{item['task_id']} "
            f"(id={item['task_global_id']}): {item['error']}"
        )
    return int(summary["exit_code"])


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Verify or recompute DML task expected_result payloads on PostgreSQL 15."
    )
    mode_group = parser.add_mutually_exclusive_group(required=True)
    mode_group.add_argument(
        "--check",
        action="store_true",
        help="Verify stored expected_result payloads against live PostgreSQL execution.",
    )
    mode_group.add_argument(
        "--apply",
        action="store_true",
        help="Update tasks.expected_result in users_db preserving checker metadata.",
    )
    mode_group.add_argument(
        "--emit-sql",
        type=str,
        metavar="PATH",
        help="Write transactional SQL UPDATE statements to PATH without modifying users_db.",
    )
    parser.add_argument(
        "--manifest",
        type=str,
        default=None,
        help="Optional path to JSON manifest of tasks instead of reading from users_db.",
    )
    parser.add_argument(
        "--users-db-url",
        type=str,
        default=None,
        help="Override users_db connection URL.",
    )
    parser.add_argument(
        "--game-db-url",
        type=str,
        default=None,
        help="Override game_db connection URL.",
    )
    parser.add_argument(
        "--no-hidden-check",
        action="store_true",
        help="Skip executing correct_query against game_hidden.",
    )
    args = parser.parse_args(argv)
    return asyncio.run(_run_cli(args))


if __name__ == "__main__":
    raise SystemExit(main())
