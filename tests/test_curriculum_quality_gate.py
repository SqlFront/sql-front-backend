"""Automated Curriculum Quality Gate (Checklist 6.4-6.5) for all 70 DML tasks (Missions 0-2)."""

import asyncio
import json
import os
import re
import unittest

import asyncpg

from src.utils.dml_checker import check_dml_submission, serialize_sql_value, validate_dml_ast
from src.utils.sql_executor import SQLExecutor


def _get_dsn(env_var: str, default_url: str) -> str:
    url = os.getenv(env_var, default_url)
    dsn = re.sub(r"^postgresql\+[a-zA-Z0-9_]+:", "postgresql:", url)
    if "postgres:5432" in dsn:
        dsn = dsn.replace("postgres:5432", "localhost:5430")
    return dsn


ANTI_LITERAL_TASKS = {
    "0.2", "0.3", "0.6", "0.14", "0.18", "0.22",
    "1.4", "1.9", "1.10", "1.12", "1.14", "1.21",
    "2.1", "2.4", "2.8", "2.10", "2.11",
}

EMPTY_GROUP_TASKS_EXCLUDE = {"0.25", "0.29", "1.4", "1.7", "1.18", "1.25"}
EMPTY_GROUP_TASKS_INCLUDE = {"0.3", "0.13", "2.5", "2.6"}

TYPO_TABLE_NAMES = ("battles", "soldiers", "medals", "units", "equipments")


def _extract_declared_columns(description: str) -> list[str]:
    match = re.search(r"Поля в результирующей таблице:\s*([^\n]+)", description)
    if not match:
        return []
    line = match.group(1)
    backticked = re.findall(r"`([^`]+)`", line)
    if backticked:
        return [c.strip() for c in backticked if c.strip()]
    return [c.strip().strip(",.") for c in line.split(",") if c.strip()]


class TestCurriculumQualityGate(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.game_dsn = _get_dsn("GAME_DATABASE_URL", "postgresql://postgres:postgres@localhost:5430/game_db")
        self.users_dsn = _get_dsn("DATABASE_URL", "postgresql://postgres:postgres@localhost:5430/users_db")
        try:
            self.game_conn = await asyncio.wait_for(asyncpg.connect(self.game_dsn), timeout=5.0)
        except Exception:
            try:
                self.game_conn = await asyncio.wait_for(
                    asyncpg.connect("postgresql://postgres:postgres@localhost:5430/game_db"),
                    timeout=5.0,
                )
            except Exception as e:
                self.skipTest(f"game_db not reachable ({e})")
        try:
            self.users_conn = await asyncio.wait_for(asyncpg.connect(self.users_dsn), timeout=5.0)
        except Exception:
            try:
                self.users_conn = await asyncio.wait_for(
                    asyncpg.connect("postgresql://postgres:postgres@localhost:5430/users_db"),
                    timeout=5.0,
                )
            except Exception as e:
                await self.game_conn.close()
                self.skipTest(f"users_db not reachable ({e})")

    async def asyncTearDown(self):
        if getattr(self, "game_conn", None) and not self.game_conn.is_closed():
            await self.game_conn.close()
        if getattr(self, "users_conn", None) and not self.users_conn.is_closed():
            await self.users_conn.close()

    async def _fetch_all_70(self):
        rows = await self.users_conn.fetch(
            """
            SELECT task_global_id, mission_id, task_id, title, description, clue, correct_query, expected_result
            FROM public.tasks
            WHERE mission_id IN (0, 1, 2)
            ORDER BY mission_id, task_id
            """
        )
        return rows

    async def _run_in_schema(self, query: str, schema: str):
        async with self.game_conn.transaction(readonly=True):
            await self.game_conn.execute(f"SET LOCAL search_path TO {schema}")
            clean = query.strip().rstrip(";")
            stmt = await self.game_conn.prepare(clean)
            cols = [a.name for a in stmt.get_attributes()]
            rows = await stmt.fetch()
            data = [[serialize_sql_value(r[c]) for c in cols] for r in rows]
            return {"columns": cols, "data": data, "row_count": len(data)}

    async def test_all_70_dml_tasks_pass_quality_gate(self):
        rows = await self._fetch_all_70()
        self.assertEqual(len(rows), 70)

        executor = SQLExecutor.__new__(SQLExecutor)

        for r in rows:
            code = f"{r['mission_id']}.{r['task_id']}"
            desc = r["description"] or ""
            clue = r["clue"] or ""
            cq = (r["correct_query"] or "").strip()
            er = json.loads(r["expected_result"]) if isinstance(r["expected_result"], str) else (r["expected_result"] or {})

            with self.subTest(task=code, gid=r["task_global_id"]):
                # 1. Non-empty correct_query + validation + AST
                self.assertTrue(cq, f"{code}: correct_query must not be empty")
                executor._validate_sql(cq, allow_star=False)
                ast_res = validate_dml_ast(cq, required_constructs=er.get("required_constructs") or [])
                self.assertTrue(ast_res.is_correct, f"{code}: AST validation failed: {ast_res.hint}")

                # 2. Required Change 3 metadata keys
                for key in (
                    "columns",
                    "data",
                    "row_count",
                    "order_required",
                    "order_keys",
                    "strict_order",
                    "column_order_strict",
                    "numeric_tolerance",
                    "required_constructs",
                    "allow_string_number_coercion",
                ):
                    self.assertIn(key, er, f"{code}: missing metadata key {key}")

                # 3. Exact reproduction on public via check_dml_submission
                pub = await self._run_in_schema(cq, "public")
                check = check_dml_submission(sql_query=cq, user_result=pub, expected_result=er)
                self.assertTrue(check.is_correct, f"{code}: public check failed: {check.hint}")

                # 4. Execution & non-emptiness on game_hidden (+ anti-literal diff on key tasks)
                hid = await self._run_in_schema(cq, "game_hidden")
                self.assertGreater(hid["row_count"], 0, f"{code}: empty on game_hidden")
                if code in ANTI_LITERAL_TASKS:
                    self.assertNotEqual(
                        pub["data"],
                        hid["data"],
                        f"{code}: expected game_hidden result to differ from public (anti-literal)",
                    )

                # 5. Static text linting (checklist 6.4-6.5)
                for bad_tbl in TYPO_TABLE_NAMES:
                    self.assertIsNone(
                        re.search(rf"\b{bad_tbl}\b", desc + "\n" + clue, re.IGNORECASE),
                        f"{code}: typo table name '{bad_tbl}' found in text",
                    )

                # No double dots outside '...'
                desc_no_ellipsis = desc.replace("...", "")
                self.assertNotIn("..", desc_no_ellipsis, f"{code}: stray '..' in description")
                clue_no_ellipsis = clue.replace("...", "")
                self.assertNotIn("..", clue_no_ellipsis, f"{code}: stray '..' in clue")

                # No unseparated Примечание: glued onto a word
                self.assertIsNone(
                    re.search(r"[^\s.\n:;!?]Примечание:", desc),
                    f"{code}: unseparated 'Примечание:' in description",
                )

                # Clue must be non-empty and never mention bare '|' without ~ / ~* / ILIKE
                self.assertGreater(len(clue.strip()), 10, f"{code}: clue too short")
                if "|" in clue:
                    self.assertTrue(
                        any(tok in clue for tok in ("~", "ILIKE", "||")),
                        f"{code}: clue contains '|' without regex operator '~'/'~*'",
                    )

                # Declared output columns match expected_result['columns'] exactly
                declared = _extract_declared_columns(desc)
                self.assertEqual(
                    declared,
                    er["columns"],
                    f"{code}: declared columns {declared} != expected {er['columns']}",
                )

                # Explicit empty-group rule on the 10 key tasks
                if code in EMPTY_GROUP_TASKS_EXCLUDE:
                    self.assertRegex(
                        desc,
                        r"(не выводите|исключ|есть личный состав|хотя бы один солдат)",
                        f"{code}: missing explicit empty-group exclusion wording",
                    )
                if code in EMPTY_GROUP_TASKS_INCLUDE:
                    self.assertRegex(
                        desc,
                        r"(без записей|без бойцов|включая части без)",
                        f"{code}: missing explicit empty-group inclusion wording",
                    )

                # Task 1.10 must explicitly explain ISO YYYY-MM-DD format
                if code == "1.10":
                    self.assertIn("YYYY-MM-DD", desc)
                    self.assertIn("1943-01-12", desc)
                    self.assertNotIn("Искра", desc)
