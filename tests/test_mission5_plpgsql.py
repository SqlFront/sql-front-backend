import asyncio
import json
import os
import unittest
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock, patch

import asyncpg
from fastapi import HTTPException
from sqlalchemy.exc import StatementError

from config import settings
from src.api.task import _reveal_expected, run_sql_query, submit_sql_query
from src.schemas.task import SQLRequest, SQLResponse
from src.utils.sql_executor import SQLExecutor


def get_test_game_db_url() -> str:
    """Return a working database URL for game_db testing."""
    override = os.getenv("TEST_GAME_DB_URL")
    if override:
        return override

    candidates = [
        "postgresql+asyncpg://sql_runner:secret@localhost:5430/game_db",
        "postgresql+asyncpg://sql_runner:secret@localhost:5432/game_db",
        settings.GAME_DATABASE_URL,
    ]
    for url in candidates:
        dsn = url.replace("postgresql+asyncpg://", "postgresql://")
        try:
            async def _check():
                conn = await asyncio.wait_for(asyncpg.connect(dsn), timeout=1.5)
                await conn.close()

            asyncio.run(_check())
            return url
        except Exception:
            continue
    return "postgresql+asyncpg://sql_runner:secret@localhost:5430/game_db"


class TestMission5PLpgSQLExecutor(unittest.IsolatedAsyncioTestCase):
    @classmethod
    def setUpClass(cls):
        cls.db_url = get_test_game_db_url()
        dsn = cls.db_url.replace("postgresql+asyncpg://", "postgresql://")
        try:
            async def _check():
                conn = await asyncio.wait_for(asyncpg.connect(dsn), timeout=2.0)
                await conn.close()

            asyncio.run(_check())
            cls.db_available = True
        except Exception:
            cls.db_available = False

    def setUp(self):
        if not self.db_available:
            self.skipTest(f"Database not available at {self.db_url}")
        self.executor = SQLExecutor(self.db_url)

    async def test_5_3_military_service_id_sequence_and_procedure(self):
        """Task 5.3: Procedure transfer_soldier inserts into military_service without id,

        verifying military_service.id default sequence prevents NOT NULL violation.
        """
        ddl = """
        CREATE OR REPLACE PROCEDURE transfer_soldier(p_soldier_id INT, p_new_unit_id INT) AS $$
        BEGIN
            UPDATE military_service SET end_date = CURRENT_DATE WHERE soldier_id = p_soldier_id AND end_date IS NULL;
            INSERT INTO military_service (soldier_id, unit_id, start_date) VALUES (p_soldier_id, p_new_unit_id, CURRENT_DATE);
        END;
        $$ LANGUAGE plpgsql;
        """
        test_query = (
            "CALL transfer_soldier(1, 2); "
            "SELECT unit_id FROM military_service WHERE soldier_id = 1 ORDER BY id DESC LIMIT 1;"
        )
        res = await self.executor.simulate_ddl(ddl, test_query, expect_error=False)
        self.assertEqual(res["columns"], ["unit_id"])
        self.assertEqual(res["data"], [[2]])
        self.assertEqual(res["row_count"], 1)

    async def test_5_4_multiple_statements_ddl(self):
        """Task 5.4: Multi-statement DDL (FUNCTION + TRIGGER) does not crash with

        'cannot insert multiple commands into a prepared statement'.
        """
        ddl = """
        CREATE OR REPLACE FUNCTION log_equipment_addition() RETURNS TRIGGER AS $$
        BEGIN
            INSERT INTO equipment_audit (item_name, added_at) VALUES (NEW.item_name, CURRENT_DATE);
            RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;

        CREATE TRIGGER trg_after_equipment_insert AFTER INSERT ON equipment
        FOR EACH ROW EXECUTE FUNCTION log_equipment_addition();
        """
        test_query = (
            "INSERT INTO equipment (id, unit_id, equipment_type, item_name, quantity, last_replenishment) "
            "VALUES (9999, 1, 'тест', 'Тестовый образец', 1, CURRENT_DATE); "
            "SELECT item_name FROM equipment_audit WHERE item_name = 'Тестовый образец';"
        )
        res = await self.executor.simulate_ddl(ddl, test_query, expect_error=False)
        self.assertEqual(res["columns"], ["item_name"])
        self.assertEqual(res["data"], [["Тестовый образец"]])
        self.assertEqual(res["row_count"], 1)

    async def test_5_5_select_division_by_zero_fails_phase1(self):
        """Task 5.5: SELECT 1/0; or non-DDL runtime error must fail Phase 1 and NOT pass expect_error."""
        test_query = (
            "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) "
            "VALUES (9999, 'Малолетний боец', 1930, 'рядовой', 'пехота', 'Москва', '1941-01-01');"
        )
        with self.assertRaises(HTTPException) as ctx:
            await self.executor.simulate_ddl("SELECT 1/0;", test_query, expect_error=True)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("Ошибка выполнения DDL", ctx.exception.detail)
        self.assertIn("division by zero", ctx.exception.detail)

    async def test_5_5_invalid_syntax_ddl_fails_phase1(self):
        """Task 5.5: Syntactically broken DDL must fail Phase 1."""
        test_query = (
            "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) "
            "VALUES (9999, 'Малолетний боец', 1930, 'рядовой', 'пехота', 'Москва', '1941-01-01');"
        )
        with self.assertRaises(HTTPException) as ctx:
            await self.executor.simulate_ddl(
                "CREATE OR REPLACE FUNCTION broken_syntax(", test_query, expect_error=True
            )
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("Ошибка выполнения DDL", ctx.exception.detail)

    async def test_5_5_non_blocking_trigger_fails_phase2(self):
        """Task 5.5: A trigger that does NOT raise an exception must fail Phase 2."""
        ddl = """
        CREATE OR REPLACE FUNCTION dummy_pass_soldier() RETURNS TRIGGER AS $$
        BEGIN
            RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;

        CREATE TRIGGER trg_dummy_pass BEFORE INSERT ON soldier
        FOR EACH ROW EXECUTE FUNCTION dummy_pass_soldier();
        """
        test_query = (
            "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) "
            "VALUES (9999, 'Малолетний боец', 1930, 'рядовой', 'пехота', 'Москва', '1941-01-01');"
        )
        with self.assertRaises(HTTPException) as ctx:
            await self.executor.simulate_ddl(ddl, test_query, expect_error=True)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("Ожидалась ошибка валидации", ctx.exception.detail)

    async def test_5_5_valid_trigger_blocks_invalid_insert(self):
        """Task 5.5: Valid trigger correctly raises exception and is caught with error_caught=True."""
        ddl = """
        CREATE OR REPLACE FUNCTION validate_soldier_age() RETURNS TRIGGER AS $$
        BEGIN
            IF (EXTRACT(YEAR FROM NEW.enlistment_date) - NEW.birth_year) < 16 THEN
                RAISE EXCEPTION 'Возраст призывника не может быть меньше 16 лет';
            END IF;
            RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;

        CREATE TRIGGER trg_before_soldier_insert BEFORE INSERT ON soldier
        FOR EACH ROW EXECUTE FUNCTION validate_soldier_age();
        """
        test_query = (
            "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) "
            "VALUES (9999, 'Малолетний боец', 1930, 'рядовой', 'пехота', 'Москва', '1941-01-01');"
        )
        res = await self.executor.simulate_ddl(ddl, test_query, expect_error=True)
        self.assertTrue(res.get("error_caught"))
        self.assertIn("Возраст призывника не может быть меньше 16 лет", res["data"][0][0])

    # ------------------------------------------------------------------
    # Task 1: Plausible finding reproductions (M5-08, M5-12)
    # ------------------------------------------------------------------
    async def test_m5_08_reproduction_old_query_accepts_left_join_and_ilike(self):
        """M5-08 reproduction: old single-unit test accepts broken LEFT JOIN and ILIKE solutions."""
        old_test_query = "SELECT * FROM get_unit_soldiers('1-я морская бригада') ORDER BY full_name;"
        expected = [
            ["Белов Алексей Николаевич", "Севастополь"],
            ["Борисов Фёдор Петрович", "Сталинград"],
            ["Фролов Павел Сергеевич", "Севастополь"],
        ]

        left_join_ddl = """
        CREATE OR REPLACE FUNCTION get_unit_soldiers(p_unit_name VARCHAR)
        RETURNS TABLE (full_name VARCHAR, enlistment_city VARCHAR) AS $$
        BEGIN
            RETURN QUERY
            SELECT s.full_name, s.enlistment_city
            FROM military_unit mu
            LEFT JOIN military_service ms ON ms.unit_id = mu.id
            LEFT JOIN soldier s ON s.id = ms.soldier_id
            WHERE mu.unit_name = p_unit_name;
        END;
        $$ LANGUAGE plpgsql;
        """
        res_lj = await self.executor.simulate_ddl(left_join_ddl, old_test_query)
        self.assertEqual(res_lj["data"], expected)

        ilike_ddl = """
        CREATE OR REPLACE FUNCTION get_unit_soldiers(p_unit_name VARCHAR)
        RETURNS TABLE (full_name VARCHAR, enlistment_city VARCHAR) AS $$
        BEGIN
            RETURN QUERY
            SELECT s.full_name, s.enlistment_city
            FROM soldier s
            JOIN military_service ms ON s.id = ms.soldier_id
            JOIN military_unit mu ON ms.unit_id = mu.id
            WHERE mu.unit_name ILIKE '%' || p_unit_name || '%';
        END;
        $$ LANGUAGE plpgsql;
        """
        res_ilike = await self.executor.simulate_ddl(ilike_ddl, old_test_query)
        self.assertEqual(res_ilike["data"], expected)

    async def test_m5_12_commit_in_procedure_returns_friendly_error(self):
        """M5-12: transfer_soldier with COMMIT; fails with friendly transaction control message."""
        ddl = """
        CREATE OR REPLACE PROCEDURE transfer_soldier(p_soldier_id INT, p_new_unit_id INT) AS $$
        BEGIN
            UPDATE military_service SET end_date = CURRENT_DATE WHERE soldier_id = p_soldier_id AND end_date IS NULL;
            INSERT INTO military_service (soldier_id, unit_id, start_date) VALUES (p_soldier_id, p_new_unit_id, CURRENT_DATE);
            COMMIT;
        END;
        $$ LANGUAGE plpgsql;
        """
        test_cases = [
            {
                "name": "Перевод солдата 1 во 2-ю часть",
                "sql": (
                    "CALL transfer_soldier(1, 2); "
                    "SELECT unit_id FROM military_service WHERE soldier_id = 1 ORDER BY id;"
                ),
                "expected_data": [[1], [2]],
            }
        ]
        with self.assertRaises(HTTPException) as ctx:
            await self.executor.simulate_ddl(ddl, test_cases=test_cases)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("COMMIT / ROLLBACK", ctx.exception.detail)
        self.assertNotIn("InvalidTransactionTerminationError", ctx.exception.detail)
        self.assertNotIn("asyncpg", ctx.exception.detail.lower())

    # ------------------------------------------------------------------
    # Task 2: M5-01 prepared statement cache disable & retry
    # ------------------------------------------------------------------
    async def test_m5_01_alternating_return_types_and_table_columns(self):
        """M5-01: >=10 alternating RETURNS INT <-> NUMERIC and RETURNS TABLE changes succeed."""
        int_ddl = """
        CREATE OR REPLACE FUNCTION get_enlistment_age(p_soldier_id INT) RETURNS INT AS $$
        DECLARE v_age INT;
        BEGIN
            SELECT (EXTRACT(YEAR FROM enlistment_date) - birth_year)::INT INTO v_age
            FROM soldier WHERE id = p_soldier_id;
            RETURN v_age;
        END;
        $$ LANGUAGE plpgsql;
        """
        numeric_ddl = """
        CREATE OR REPLACE FUNCTION get_enlistment_age(p_soldier_id INT) RETURNS NUMERIC AS $$
        DECLARE v_age NUMERIC;
        BEGIN
            SELECT (EXTRACT(YEAR FROM enlistment_date) - birth_year)::NUMERIC INTO v_age
            FROM soldier WHERE id = p_soldier_id;
            RETURN v_age;
        END;
        $$ LANGUAGE plpgsql;
        """
        age_cases = [
            {"name": "id=1", "sql": "SELECT get_enlistment_age(1) AS get_enlistment_age;", "expected_data": [[18]]},
            {"name": "id=2", "sql": "SELECT get_enlistment_age(2) AS get_enlistment_age;", "expected_data": [[17]]},
        ]
        for i in range(6):
            res = await self.executor.simulate_ddl(
                int_ddl if i % 2 == 0 else numeric_ddl, test_cases=age_cases
            )
            self.assertTrue(res.get("all_cases_passed"))

        tbl_v1 = """
        CREATE OR REPLACE FUNCTION get_unit_soldiers(p_unit_name VARCHAR)
        RETURNS TABLE (full_name VARCHAR, enlistment_city VARCHAR) AS $$
        BEGIN
            RETURN QUERY
            SELECT s.full_name, s.enlistment_city
            FROM soldier s
            JOIN military_service ms ON s.id = ms.soldier_id
            JOIN military_unit mu ON ms.unit_id = mu.id
            WHERE mu.unit_name = p_unit_name
            ORDER BY s.full_name;
        END;
        $$ LANGUAGE plpgsql;
        """
        tbl_v2 = """
        CREATE OR REPLACE FUNCTION get_unit_soldiers(p_unit_name VARCHAR)
        RETURNS TABLE (soldier_name TEXT, city TEXT) AS $$
        BEGIN
            RETURN QUERY
            SELECT s.full_name::TEXT, s.enlistment_city::TEXT
            FROM soldier s
            JOIN military_service ms ON s.id = ms.soldier_id
            JOIN military_unit mu ON ms.unit_id = mu.id
            WHERE mu.unit_name = p_unit_name
            ORDER BY s.full_name;
        END;
        $$ LANGUAGE plpgsql;
        """
        tbl_query = "SELECT * FROM get_unit_soldiers('1-я морская бригада') ORDER BY 1;"
        for i in range(6):
            res = await self.executor.simulate_ddl(
                tbl_v1 if i % 2 == 0 else tbl_v2, test_query=tbl_query
            )
            self.assertEqual(
                res["data"],
                [
                    ["Белов Алексей Николаевич", "Севастополь"],
                    ["Борисов Фёдор Петрович", "Сталинград"],
                    ["Фролов Павел Сергеевич", "Севастополь"],
                ],
            )

    # ------------------------------------------------------------------
    # Tasks 3 & 8: Adversarial tests for 5.1 - 5.5
    # ------------------------------------------------------------------
    def _task_5_1_cases(self):
        return [
            {"name": "Солдат 1", "sql": "SELECT get_enlistment_age(1) AS get_enlistment_age;", "expected_data": [[18]]},
            {"name": "Солдат 2", "sql": "SELECT get_enlistment_age(2) AS get_enlistment_age;", "expected_data": [[17]]},
            {"name": "Солдат 7", "sql": "SELECT get_enlistment_age(7) AS get_enlistment_age;", "expected_data": [[25]]},
            {"name": "Солдат 15", "sql": "SELECT get_enlistment_age(15) AS get_enlistment_age;", "expected_data": [[22]]},
        ]

    def _task_5_2_cases(self):
        return [
            {
                "name": "1-я морская бригада",
                "sql": "SELECT * FROM get_unit_soldiers('1-я морская бригада') ORDER BY full_name;",
                "expected_data": [
                    ["Белов Алексей Николаевич", "Севастополь"],
                    ["Борисов Фёдор Петрович", "Сталинград"],
                    ["Фролов Павел Сергеевич", "Севастополь"],
                ],
                "order_sensitive": True,
            },
            {
                "name": "62-я армия",
                "sql": "SELECT * FROM get_unit_soldiers('62-я армия') ORDER BY full_name;",
                "expected_data": [
                    ["Жуковский Виктор Михайлович", "Киев"],
                    ["Павлов Яков Фёдорович", "Сталинград"],
                    ["Петров Дмитрий Иванович", "Сталинград"],
                    ["Смирнова Анна Васильевна", "Ленинград"],
                ],
                "order_sensitive": True,
            },
            {
                "name": "Пустая часть",
                "sql": "SELECT * FROM get_unit_soldiers('7-я гвардейская миномётная дивизия') ORDER BY full_name;",
                "expected_data": [],
                "order_sensitive": True,
            },
            {
                "name": "Подстрока без точного совпадения",
                "sql": "SELECT * FROM get_unit_soldiers('армия') ORDER BY full_name;",
                "expected_data": [],
                "order_sensitive": True,
            },
        ]

    def _task_5_3_cases(self):
        return [
            {
                "name": "Состояние записей солдата 1",
                "sql": (
                    "CALL transfer_soldier(1, 2); "
                    "SELECT unit_id, COALESCE(start_date = CURRENT_DATE, FALSE) AS started_today, "
                    "COALESCE(end_date = CURRENT_DATE, FALSE) AS ended_today, (end_date IS NULL) AS is_open "
                    "FROM military_service WHERE soldier_id = 1 ORDER BY id;"
                ),
                "expected_data": [[1, False, True, False], [2, True, False, True]],
                "order_sensitive": True,
            },
            {
                "name": "Неизменность записей других солдат",
                "sql": (
                    "CALL transfer_soldier(1, 2); "
                    "SELECT COUNT(*)::int AS total_rows, "
                    "COUNT(*) FILTER (WHERE end_date IS NULL)::int AS open_rows, "
                    "COUNT(*) FILTER (WHERE soldier_id <> 1 AND end_date = CURRENT_DATE)::int AS others_closed_today, "
                    "COUNT(*) FILTER (WHERE soldier_id IN (6, 10) AND end_date IS NULL)::int AS other_open_preserved "
                    "FROM military_service;"
                ),
                "expected_data": [[74, 3, 0, 2]],
            },
        ]

    def _task_5_4_cases(self):
        return [
            {
                "name": "Проверка триггера trg_after_equipment_insert",
                "check_trigger_exists": {
                    "schema": "public",
                    "table": "equipment",
                    "trigger_name": "trg_after_equipment_insert",
                    "timing": "AFTER",
                    "event": "INSERT",
                    "orientation": "ROW",
                },
            },
            {
                "name": "Вставка в equipment и запись в equipment_audit",
                "sql": (
                    "INSERT INTO equipment (id, unit_id, equipment_type, item_name, quantity, last_replenishment) "
                    "VALUES (9999, 1, 'тест', 'Тестовый образец', 1, CURRENT_DATE); "
                    "SELECT e.id, e.item_name, ea.item_name AS audit_item_name, "
                    "(ea.added_at IS NOT NULL AND ea.added_at = CURRENT_DATE) AS valid_added_at "
                    "FROM equipment e JOIN equipment_audit ea ON ea.item_name = e.item_name WHERE e.id = 9999;"
                ),
                "expected_data": [[9999, "Тестовый образец", "Тестовый образец", True]],
            },
            {
                "name": "Отсутствие дублей в equipment_audit",
                "sql": (
                    "INSERT INTO equipment (id, unit_id, equipment_type, item_name, quantity, last_replenishment) "
                    "VALUES (9999, 1, 'тест', 'Тестовый образец', 1, CURRENT_DATE); "
                    "SELECT COUNT(*)::int AS audit_count FROM equipment_audit;"
                ),
                "expected_data": [[1]],
            },
        ]

    def _task_5_5_cases(self):
        return [
            {
                "name": "Проверка триггера trg_before_soldier_insert",
                "check_trigger_exists": {
                    "schema": "public",
                    "table": "soldier",
                    "trigger_name": "trg_before_soldier_insert",
                    "timing": "BEFORE",
                    "event": "INSERT",
                    "orientation": "ROW",
                },
            },
            {
                "name": "Возраст 11 лет (запрещено)",
                "sql": (
                    "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) "
                    "VALUES (9999, 'Малолетний боец', 1930, 'рядовой', 'пехота', 'Москва', '1941-01-01');"
                ),
                "expect_error": True,
                "expected_error_substring": "Возраст призывника не может быть меньше 16 лет",
            },
            {
                "name": "Возраст 15 лет (граница, запрещено)",
                "sql": (
                    "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) "
                    "VALUES (9996, 'Несовершеннолетний боец', 1926, 'рядовой', 'пехота', 'Москва', '1941-06-22');"
                ),
                "expect_error": True,
                "expected_error_substring": "Возраст призывника не может быть меньше 16 лет",
            },
            {
                "name": "Возраст 16 лет (разрешено)",
                "sql": (
                    "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) "
                    "VALUES (9998, 'Боец шестнадцати лет', 1925, 'рядовой', 'пехота', 'Москва', '1941-06-22'); "
                    "SELECT id, full_name FROM soldier WHERE id = 9998;"
                ),
                "expect_error": False,
                "expected_data": [[9998, "Боец шестнадцати лет"]],
            },
            {
                "name": "Возраст 21 год (разрешено)",
                "sql": (
                    "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) "
                    "VALUES (9997, 'Взрослый боец', 1920, 'рядовой', 'пехота', 'Москва', '1941-06-22'); "
                    "SELECT id, full_name FROM soldier WHERE id = 9997;"
                ),
                "expect_error": False,
                "expected_data": [[9997, "Взрослый боец"]],
            },
        ]

    async def test_5_1_positive_int_bigint_and_adversarial(self):
        """M5-02, M5-06: Accept INT and BIGINT solutions; reject RETURN 18 and ORDER BY id LIMIT 1."""
        for param_type in ("INT", "BIGINT"):
            ddl = f"""
            CREATE OR REPLACE FUNCTION get_enlistment_age(p_soldier_id {param_type}) RETURNS INT AS $$
            DECLARE v_age INT;
            BEGIN
                SELECT (EXTRACT(YEAR FROM enlistment_date) - birth_year)::INT INTO v_age
                FROM soldier WHERE id = p_soldier_id;
                RETURN v_age;
            END;
            $$ LANGUAGE plpgsql;
            """
            res = await self.executor.simulate_ddl(ddl, test_cases=self._task_5_1_cases())
            self.assertTrue(res["all_cases_passed"])
            self.assertEqual(res["columns"], ["get_enlistment_age"])
            self.assertEqual(res["data"], [[18]])

        for bad_ddl in (
            "CREATE OR REPLACE FUNCTION get_enlistment_age(p_soldier_id INT) RETURNS INT AS $$ BEGIN RETURN 18; END; $$ LANGUAGE plpgsql;",
            """
            CREATE OR REPLACE FUNCTION get_enlistment_age(p_soldier_id INT) RETURNS INT AS $$
            DECLARE v_age INT;
            BEGIN
                SELECT (EXTRACT(YEAR FROM enlistment_date) - birth_year)::INT INTO v_age
                FROM soldier ORDER BY id LIMIT 1;
                RETURN v_age;
            END;
            $$ LANGUAGE plpgsql;
            """,
        ):
            with self.assertRaises(HTTPException):
                await self.executor.simulate_ddl(bad_ddl, test_cases=self._task_5_1_cases())

    async def test_5_2_positive_and_adversarial_left_join_ilike(self):
        """M5-08: Exact match passes; LEFT JOIN and ILIKE fail new test_cases."""
        good_ddl = """
        CREATE OR REPLACE FUNCTION get_unit_soldiers(p_unit_name VARCHAR)
        RETURNS TABLE (full_name VARCHAR, enlistment_city VARCHAR) AS $$
        BEGIN
            RETURN QUERY
            SELECT s.full_name, s.enlistment_city
            FROM soldier s
            JOIN military_service ms ON s.id = ms.soldier_id
            JOIN military_unit mu ON ms.unit_id = mu.id
            WHERE mu.unit_name = p_unit_name;
        END;
        $$ LANGUAGE plpgsql;
        """
        res = await self.executor.simulate_ddl(good_ddl, test_cases=self._task_5_2_cases())
        self.assertTrue(res["all_cases_passed"])
        self.assertEqual(
            res["data"],
            [
                ["Белов Алексей Николаевич", "Севастополь"],
                ["Борисов Фёдор Петрович", "Сталинград"],
                ["Фролов Павел Сергеевич", "Севастополь"],
            ],
        )

        left_join_ddl = """
        CREATE OR REPLACE FUNCTION get_unit_soldiers(p_unit_name VARCHAR)
        RETURNS TABLE (full_name VARCHAR, enlistment_city VARCHAR) AS $$
        BEGIN
            RETURN QUERY
            SELECT s.full_name, s.enlistment_city
            FROM military_unit mu
            LEFT JOIN military_service ms ON ms.unit_id = mu.id
            LEFT JOIN soldier s ON s.id = ms.soldier_id
            WHERE mu.unit_name = p_unit_name;
        END;
        $$ LANGUAGE plpgsql;
        """
        with self.assertRaises(HTTPException):
            await self.executor.simulate_ddl(left_join_ddl, test_cases=self._task_5_2_cases())

        ilike_ddl = """
        CREATE OR REPLACE FUNCTION get_unit_soldiers(p_unit_name VARCHAR)
        RETURNS TABLE (full_name VARCHAR, enlistment_city VARCHAR) AS $$
        BEGIN
            RETURN QUERY
            SELECT s.full_name, s.enlistment_city
            FROM soldier s
            JOIN military_service ms ON s.id = ms.soldier_id
            JOIN military_unit mu ON ms.unit_id = mu.id
            WHERE mu.unit_name ILIKE '%' || p_unit_name || '%';
        END;
        $$ LANGUAGE plpgsql;
        """
        with self.assertRaises(HTTPException):
            await self.executor.simulate_ddl(ilike_ddl, test_cases=self._task_5_2_cases())

    async def test_5_3_positive_and_adversarial(self):
        """M5-03: Valid transfer passes; missing UPDATE or unfiltered UPDATE fail."""
        good_ddl = """
        CREATE OR REPLACE PROCEDURE transfer_soldier(p_soldier_id INT, p_new_unit_id INT) AS $$
        BEGIN
            UPDATE military_service SET end_date = CURRENT_DATE WHERE soldier_id = p_soldier_id AND end_date IS NULL;
            INSERT INTO military_service (soldier_id, unit_id, start_date) VALUES (p_soldier_id, p_new_unit_id, CURRENT_DATE);
        END;
        $$ LANGUAGE plpgsql;
        """
        res = await self.executor.simulate_ddl(good_ddl, test_cases=self._task_5_3_cases())
        self.assertTrue(res["all_cases_passed"])
        self.assertEqual(res["data"], [[1, False, True, False], [2, True, False, True]])

        no_update_ddl = """
        CREATE OR REPLACE PROCEDURE transfer_soldier(p_soldier_id INT, p_new_unit_id INT) AS $$
        BEGIN
            INSERT INTO military_service (soldier_id, unit_id, start_date) VALUES (p_soldier_id, p_new_unit_id, CURRENT_DATE);
        END;
        $$ LANGUAGE plpgsql;
        """
        with self.assertRaises(HTTPException):
            await self.executor.simulate_ddl(no_update_ddl, test_cases=self._task_5_3_cases())

        unfiltered_update_ddl = """
        CREATE OR REPLACE PROCEDURE transfer_soldier(p_soldier_id INT, p_new_unit_id INT) AS $$
        BEGIN
            UPDATE military_service SET end_date = CURRENT_DATE WHERE end_date IS NULL;
            INSERT INTO military_service (soldier_id, unit_id, start_date) VALUES (p_soldier_id, p_new_unit_id, CURRENT_DATE);
        END;
        $$ LANGUAGE plpgsql;
        """
        with self.assertRaises(HTTPException):
            await self.executor.simulate_ddl(unfiltered_update_ddl, test_cases=self._task_5_3_cases())

    async def test_5_4_positive_and_adversarial(self):
        """M5-04: Reject BEFORE RETURN NULL, wrong added_at, wrong trigger name, FOR EACH STATEMENT."""
        good_ddl = """
        CREATE OR REPLACE FUNCTION log_equipment_addition() RETURNS TRIGGER AS $$
        BEGIN
            INSERT INTO equipment_audit (item_name, added_at) VALUES (NEW.item_name, CURRENT_DATE);
            RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;
        CREATE TRIGGER trg_after_equipment_insert AFTER INSERT ON equipment
        FOR EACH ROW EXECUTE FUNCTION log_equipment_addition();
        """
        res = await self.executor.simulate_ddl(good_ddl, test_cases=self._task_5_4_cases())
        self.assertTrue(res["all_cases_passed"])
        self.assertEqual(res["data"], [[9999, "Тестовый образец", "Тестовый образец", True]])

        adversarial_ddls = [
            # BEFORE INSERT RETURN NULL
            """
            CREATE OR REPLACE FUNCTION log_equipment_addition() RETURNS TRIGGER AS $$
            BEGIN
                INSERT INTO equipment_audit (item_name, added_at) VALUES (NEW.item_name, CURRENT_DATE);
                RETURN NULL;
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER trg_after_equipment_insert BEFORE INSERT ON equipment
            FOR EACH ROW EXECUTE FUNCTION log_equipment_addition();
            """,
            # Wrong added_at date
            """
            CREATE OR REPLACE FUNCTION log_equipment_addition() RETURNS TRIGGER AS $$
            BEGIN
                INSERT INTO equipment_audit (item_name, added_at) VALUES (NEW.item_name, '1941-06-22');
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER trg_after_equipment_insert AFTER INSERT ON equipment
            FOR EACH ROW EXECUTE FUNCTION log_equipment_addition();
            """,
            # Wrong trigger name
            """
            CREATE OR REPLACE FUNCTION log_equipment_addition() RETURNS TRIGGER AS $$
            BEGIN
                INSERT INTO equipment_audit (item_name, added_at) VALUES (NEW.item_name, CURRENT_DATE);
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER trg_wrong_name AFTER INSERT ON equipment
            FOR EACH ROW EXECUTE FUNCTION log_equipment_addition();
            """,
            # FOR EACH STATEMENT
            """
            CREATE OR REPLACE FUNCTION log_equipment_addition() RETURNS TRIGGER AS $$
            BEGIN
                INSERT INTO equipment_audit (item_name, added_at) VALUES ('Тестовый образец', CURRENT_DATE);
                RETURN NULL;
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER trg_after_equipment_insert AFTER INSERT ON equipment
            FOR EACH STATEMENT EXECUTE FUNCTION log_equipment_addition();
            """,
        ]
        for bad_ddl in adversarial_ddls:
            with self.assertRaises(HTTPException):
                await self.executor.simulate_ddl(bad_ddl, test_cases=self._task_5_4_cases())

    async def test_5_5_positive_errcode_and_adversarial(self):
        """M5-05, M5-10, E7: Accept P0001 and USING ERRCODE='check_violation'; reject unconditional/wrong msg."""
        valid_p0001 = """
        CREATE OR REPLACE FUNCTION validate_soldier_age() RETURNS TRIGGER AS $$
        BEGIN
            IF (EXTRACT(YEAR FROM NEW.enlistment_date) - NEW.birth_year) < 16 THEN
                RAISE EXCEPTION 'Возраст призывника не может быть меньше 16 лет';
            END IF;
            RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;
        CREATE TRIGGER trg_before_soldier_insert BEFORE INSERT ON soldier
        FOR EACH ROW EXECUTE FUNCTION validate_soldier_age();
        """
        res = await self.executor.simulate_ddl(valid_p0001, test_cases=self._task_5_5_cases())
        self.assertTrue(res["all_cases_passed"])
        self.assertTrue(res["error_caught"])
        self.assertEqual(res["columns"], ["Результат"])
        self.assertEqual(
            res["data"],
            [["Исключение успешно перехвачено: Возраст призывника не может быть меньше 16 лет"]],
        )

        valid_errcode = """
        CREATE OR REPLACE FUNCTION validate_soldier_age() RETURNS TRIGGER AS $$
        BEGIN
            IF (EXTRACT(YEAR FROM NEW.enlistment_date) - NEW.birth_year) < 16 THEN
                RAISE EXCEPTION 'Возраст призывника не может быть меньше 16 лет' USING ERRCODE = 'check_violation';
            END IF;
            RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;
        CREATE TRIGGER trg_before_soldier_insert BEFORE INSERT ON soldier
        FOR EACH ROW EXECUTE FUNCTION validate_soldier_age();
        """
        res_ec = await self.executor.simulate_ddl(valid_errcode, test_cases=self._task_5_5_cases())
        self.assertTrue(res_ec["all_cases_passed"])
        self.assertTrue(res_ec["error_caught"])

        unconditional_raise = """
        CREATE OR REPLACE FUNCTION validate_soldier_age() RETURNS TRIGGER AS $$
        BEGIN
            RAISE EXCEPTION 'Возраст призывника не может быть меньше 16 лет';
        END;
        $$ LANGUAGE plpgsql;
        CREATE TRIGGER trg_before_soldier_insert BEFORE INSERT ON soldier
        FOR EACH ROW EXECUTE FUNCTION validate_soldier_age();
        """
        with self.assertRaises(HTTPException):
            await self.executor.simulate_ddl(unconditional_raise, test_cases=self._task_5_5_cases())

        wrong_message = """
        CREATE OR REPLACE FUNCTION validate_soldier_age() RETURNS TRIGGER AS $$
        BEGIN
            IF (EXTRACT(YEAR FROM NEW.enlistment_date) - NEW.birth_year) < 16 THEN
                RAISE EXCEPTION 'Призывник слишком молод';
            END IF;
            RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;
        CREATE TRIGGER trg_before_soldier_insert BEFORE INSERT ON soldier
        FOR EACH ROW EXECUTE FUNCTION validate_soldier_age();
        """
        with self.assertRaises(HTTPException) as ctx:
            await self.executor.simulate_ddl(wrong_message, test_cases=self._task_5_5_cases())
        self.assertIn("текст ошибки триггера не соответствует требуемому", ctx.exception.detail.lower())

        # Unrelated SQL/table error (column missing inside trigger) must be rejected
        unrelated_error = """
        CREATE OR REPLACE FUNCTION validate_soldier_age() RETURNS TRIGGER AS $$
        BEGIN
            IF NEW.nonexistent_col < 16 THEN
                RAISE EXCEPTION 'Возраст призывника не может быть меньше 16 лет';
            END IF;
            RETURN NEW;
        END;
        $$ LANGUAGE plpgsql;
        CREATE TRIGGER trg_before_soldier_insert BEFORE INSERT ON soldier
        FOR EACH ROW EXECUTE FUNCTION validate_soldier_age();
        """
        with self.assertRaises(HTTPException):
            await self.executor.simulate_ddl(unrelated_error, test_cases=self._task_5_5_cases())

    async def test_5_5_table_check_constraint_violation_rejected_under_expect_error(self):
        """23514 from a table CHECK constraint (ExecConstraints, not RAISE) must be rejected."""
        ddl_table_check = (
            "CREATE TEMP TABLE chk_soldier_probe ("
            "birth_year INT CONSTRAINT chk_test_age_birth CHECK (birth_year <= 1920)"
            ");"
        )
        cases = [
            {
                "name": "Table CHECK violation 23514",
                "sql": "INSERT INTO chk_soldier_probe (birth_year) VALUES (1930);",
                "expect_error": True,
                "expected_error_substring": "chk_test_age_birth",
            }
        ]
        with self.assertRaises(HTTPException) as ctx:
            await self.executor.simulate_ddl(ddl_table_check, test_cases=cases)
        self.assertEqual(ctx.exception.status_code, 400)
        self.assertIn("ожидалась ошибка валидации триггера", ctx.exception.detail)

    # ------------------------------------------------------------------
    # Task 4: M5-07 preview_user_queries
    # ------------------------------------------------------------------
    async def test_m5_07_preview_user_queries_ddl_plus_select_and_pure_select(self):
        """M5-07: /run returns user_output separately from test_output; pure SELECT skips hidden test."""
        ddl_and_select = """
        CREATE OR REPLACE FUNCTION get_enlistment_age(p_soldier_id INT) RETURNS INT AS $$
        DECLARE v_age INT;
        BEGIN
            SELECT (EXTRACT(YEAR FROM enlistment_date) - birth_year)::INT INTO v_age
            FROM soldier WHERE id = p_soldier_id;
            RETURN v_age;
        END;
        $$ LANGUAGE plpgsql;

        SELECT id, get_enlistment_age(id::int) AS age FROM soldier WHERE id IN (1, 2) ORDER BY id;
        """
        res = await self.executor.simulate_ddl(
            ddl_and_select, test_cases=self._task_5_1_cases(), preview_user_queries=True
        )
        self.assertIsNotNone(res.get("user_output"))
        self.assertIsNotNone(res.get("test_output"))
        self.assertEqual(res["user_output"]["columns"], ["id", "age"])
        self.assertEqual(res["user_output"]["data"], [[1, 18], [2, 17]])
        self.assertEqual(res["columns"], ["id", "age"])
        self.assertEqual(res["data"], [[1, 18], [2, 17]])
        self.assertEqual(res["test_output"]["columns"], ["get_enlistment_age"])
        self.assertEqual(res["test_output"]["data"], [[18]])

        # Pure SELECT without DDL skips hidden tests
        pure_select = "SELECT id, full_name FROM soldier WHERE id = 1;"
        res_pure = await self.executor.simulate_ddl(
            pure_select, test_cases=self._task_5_1_cases(), preview_user_queries=True
        )
        self.assertIsNotNone(res_pure.get("user_output"))
        self.assertIsNone(res_pure.get("test_output"))
        self.assertEqual(res_pure["data"], [[1, "Иванов Алексей Петрович"]])
        self.assertEqual(res_pure["user_output"]["data"], [[1, "Иванов Алексей Петрович"]])

        # Debug CALL/INSERT must be rolled back before hidden tests run
        proc_and_debug = """
        CREATE OR REPLACE PROCEDURE transfer_soldier(p_soldier_id INT, p_new_unit_id INT) AS $$
        BEGIN
            UPDATE military_service SET end_date = CURRENT_DATE WHERE soldier_id = p_soldier_id AND end_date IS NULL;
            INSERT INTO military_service (soldier_id, unit_id, start_date) VALUES (p_soldier_id, p_new_unit_id, CURRENT_DATE);
        END;
        $$ LANGUAGE plpgsql;

        CALL transfer_soldier(1, 2);
        SELECT COUNT(*)::int AS cnt FROM military_service;
        """
        res_proc = await self.executor.simulate_ddl(
            proc_and_debug, test_cases=self._task_5_3_cases(), preview_user_queries=True
        )
        self.assertEqual(res_proc["user_output"]["data"], [[74]])
        self.assertEqual(res_proc["test_output"]["data"], [[1, False, True, False], [2, True, False, True]])

    async def test_live_users_db_migration_020_tasks_106_to_110(self):
        """Execute canonical solutions against live task payloads loaded from users_db (after 020)."""
        users_dsn = "postgresql://postgres:postgres@localhost:5430/users_db"
        try:
            uconn = await asyncio.wait_for(asyncpg.connect(users_dsn), timeout=2.0)
        except Exception as e:
            self.skipTest(f"users_db not available ({e})")
        try:
            rows = await uconn.fetch(
                "SELECT task_global_id, title, expected_result FROM public.tasks "
                "WHERE task_global_id BETWEEN 106 AND 110 ORDER BY task_global_id"
            )
        finally:
            await uconn.close()

        tasks_map = {r["task_global_id"]: (r["title"], json.loads(r["expected_result"])) for r in rows}
        if not tasks_map.get(106, ("", {}))[1].get("test_cases"):
            self.skipTest("Migration 020 has not been applied to users_db yet")

        self.assertEqual(tasks_map[109][0], "Аудит поступления снаряжения")
        solutions = {
            106: """
                CREATE OR REPLACE FUNCTION get_enlistment_age(p_soldier_id INT) RETURNS INT AS $$
                DECLARE v_age INT;
                BEGIN
                    SELECT (EXTRACT(YEAR FROM enlistment_date) - birth_year)::INT INTO v_age
                    FROM soldier WHERE id = p_soldier_id;
                    RETURN v_age;
                END;
                $$ LANGUAGE plpgsql;
            """,
            107: """
                CREATE OR REPLACE FUNCTION get_unit_soldiers(p_unit_name VARCHAR)
                RETURNS TABLE (full_name VARCHAR, enlistment_city VARCHAR) AS $$
                BEGIN
                    RETURN QUERY
                    SELECT s.full_name, s.enlistment_city
                    FROM soldier s
                    JOIN military_service ms ON s.id = ms.soldier_id
                    JOIN military_unit mu ON ms.unit_id = mu.id
                    WHERE mu.unit_name = p_unit_name;
                END;
                $$ LANGUAGE plpgsql;
            """,
            108: """
                CREATE OR REPLACE PROCEDURE transfer_soldier(p_soldier_id INT, p_new_unit_id INT) AS $$
                BEGIN
                    UPDATE military_service SET end_date = CURRENT_DATE WHERE soldier_id = p_soldier_id AND end_date IS NULL;
                    INSERT INTO military_service (soldier_id, unit_id, start_date) VALUES (p_soldier_id, p_new_unit_id, CURRENT_DATE);
                END;
                $$ LANGUAGE plpgsql;
            """,
            109: """
                CREATE OR REPLACE FUNCTION log_equipment_addition() RETURNS TRIGGER AS $$
                BEGIN
                    INSERT INTO equipment_audit (item_name, added_at) VALUES (NEW.item_name, CURRENT_DATE);
                    RETURN NEW;
                END;
                $$ LANGUAGE plpgsql;
                CREATE TRIGGER trg_after_equipment_insert AFTER INSERT ON equipment
                FOR EACH ROW EXECUTE FUNCTION log_equipment_addition();
            """,
            110: """
                CREATE OR REPLACE FUNCTION validate_soldier_age() RETURNS TRIGGER AS $$
                BEGIN
                    IF (EXTRACT(YEAR FROM NEW.enlistment_date) - NEW.birth_year) < 16 THEN
                        RAISE EXCEPTION 'Возраст призывника не может быть меньше 16 лет';
                    END IF;
                    RETURN NEW;
                END;
                $$ LANGUAGE plpgsql;
                CREATE TRIGGER trg_before_soldier_insert BEFORE INSERT ON soldier
                FOR EACH ROW EXECUTE FUNCTION validate_soldier_age();
            """,
        }
        for tid, ddl in solutions.items():
            _, exp_res = tasks_map[tid]
            res = await self.executor.simulate_ddl(ddl, test_cases=exp_res["test_cases"])
            self.assertTrue(res["all_cases_passed"], f"Task {tid} failed")
            revealed = _reveal_expected(SimpleNamespace(expected_result=exp_res))
            self.assertEqual(revealed["columns"], res["columns"], f"Task {tid} reveal columns mismatch")
            self.assertEqual(revealed["data"], res["data"], f"Task {tid} reveal data mismatch")


class TestSQLExecutorCacheRetryUnit(unittest.IsolatedAsyncioTestCase):
    """M5-01 unit tests: statement_cache_size=0 and retry on InvalidCachedStatementError."""

    @patch("src.utils.sql_executor.create_async_engine")
    def test_engine_disables_asyncpg_statement_cache(self, mock_create_engine):
        SQLExecutor("postgresql+asyncpg://sql_runner:secret@localhost:5430/game_db")
        self.assertEqual(mock_create_engine.call_count, 2)
        for call in mock_create_engine.call_args_list:
            self.assertEqual(
                call.kwargs.get("connect_args"),
                {"statement_cache_size": 0, "prepared_statement_cache_size": 0},
            )

    def test_is_invalid_cached_statement_error_detector(self):
        raw_err = asyncpg.exceptions.InvalidCachedStatementError("cached statement plan is invalid")
        wrapped = StatementError("stmt error", "SELECT 1", {}, raw_err)
        self.assertTrue(SQLExecutor._is_invalid_cached_statement_error(raw_err))
        self.assertTrue(SQLExecutor._is_invalid_cached_statement_error(wrapped))
        self.assertFalse(SQLExecutor._is_invalid_cached_statement_error(ValueError("other")))

    def _make_mock_executor(self, side_effects):
        executor = SQLExecutor.__new__(SQLExecutor)
        executor._schema_cache = {}
        conns = []

        class _BeginCtx:
            def __init__(self, conn):
                self._conn = conn

            async def __aenter__(self):
                return self._conn

            async def __aexit__(self, exc_type, exc, tb):
                return False

        def _begin():
            conn = AsyncMock()
            conn.invalidate = AsyncMock()
            conn.rollback = AsyncMock()
            conn.get_raw_connection = AsyncMock(return_value=SimpleNamespace(driver_connection=None))
            effect = side_effects[len(conns)]
            conns.append(conn)

            async def _exec(stmt, *args, **kwargs):
                sql_str = str(stmt)
                if sql_str.startswith("SET "):
                    return MagicMock()
                if isinstance(effect, Exception):
                    raise effect
                return effect

            conn.execute = AsyncMock(side_effect=_exec)
            return _BeginCtx(conn)

        executor.transaction_engine = SimpleNamespace(begin=_begin)
        return executor, conns

    async def test_execute_sql_retries_once_on_invalid_cached_statement_error(self):
        raw_err = asyncpg.exceptions.InvalidCachedStatementError("plan changed")
        stmt_err = StatementError("stmt error", "SELECT 1", {}, raw_err)
        ok_res = MagicMock()
        ok_res.returns_rows = True
        ok_res.keys.return_value = ["val"]
        ok_res.fetchall.return_value = [(1,)]

        executor, conns = self._make_mock_executor([stmt_err, ok_res])
        res = await executor.execute_sql("SELECT 1 AS val")
        self.assertEqual(res["data"], [[1]])
        self.assertEqual(len(conns), 2)
        conns[0].invalidate.assert_awaited_once()

    async def test_simulate_update_retries_once_on_invalid_cached_statement_error(self):
        raw_err = asyncpg.exceptions.InvalidCachedStatementError("plan changed")
        stmt_err = StatementError("stmt error", "UPDATE soldier SET rank = 'x'", {}, raw_err)
        ok_res = MagicMock()
        ok_res.rowcount = 1

        executor, conns = self._make_mock_executor([stmt_err, ok_res])
        res = await executor.simulate_update("UPDATE soldier SET rank = 'сержант' WHERE id = 1")
        self.assertEqual(res["affected_rows"], 1)
        self.assertEqual(len(conns), 2)
        conns[0].invalidate.assert_awaited_once()

    async def test_simulate_ddl_retries_once_on_invalid_cached_statement_error(self):
        raw_err = asyncpg.exceptions.InvalidCachedStatementError("plan changed")
        stmt_err = StatementError("stmt error", "CREATE ...", {}, raw_err)
        ok_res = MagicMock()
        ok_res.returns_rows = True
        ok_res.keys.return_value = ["v"]
        ok_res.fetchall.return_value = [(18,)]

        executor, conns = self._make_mock_executor([stmt_err, ok_res])
        res = await executor.simulate_ddl(
            "CREATE OR REPLACE FUNCTION f() RETURNS INT AS $$ BEGIN RETURN 18; END; $$ LANGUAGE plpgsql;",
            test_query="SELECT f() AS v;",
        )
        self.assertEqual(res["data"], [[18]])
        self.assertEqual(len(conns), 2)
        conns[0].invalidate.assert_awaited_once()

    async def test_execute_sql_retry_exhausted_raises_503_without_leak(self):
        raw_err = asyncpg.exceptions.InvalidCachedStatementError("plan changed")
        stmt_err = StatementError("stmt error", "SELECT 1", {}, raw_err)
        executor, conns = self._make_mock_executor([stmt_err, stmt_err])
        with self.assertRaises(HTTPException) as ctx:
            await executor.execute_sql("SELECT 1 AS val")
        self.assertEqual(ctx.exception.status_code, 503)
        self.assertNotIn("InvalidCachedStatementError", ctx.exception.detail)
        self.assertNotIn("asyncpg", ctx.exception.detail.lower())
        self.assertEqual(len(conns), 2)


class TestSubmitSQLQueryMission5Validation(unittest.IsolatedAsyncioTestCase):
    """Unit tests for submit_sql_query endpoint verifying Task 5.5 marking behavior."""

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_task_5_5_select_1_0_is_rejected(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo

        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=110,
                expected_result={
                    "mode": "ddl",
                    "test_query": "INSERT INTO soldier ...",
                    "expect_error": True,
                },
            )
        )
        mock_sql_executor.simulate_ddl = AsyncMock(
            side_effect=HTTPException(
                status_code=400,
                detail="Ошибка выполнения DDL: division by zero",
            )
        )
        mock_repo.check_and_reward_task = AsyncMock(
            return_value={
                "was_solved_before": False,
                "points_earned": 0,
                "points_penalty": 10,
                "message": "Ответ неверный! Списано 10 баллов",
                "awarded_achievements": [],
                "current_points": 90,
            }
        )

        user = SimpleNamespace(user_id=1, total_score=100)
        db = AsyncMock()

        res = await submit_sql_query(
            mission_id=5,
            task_id=5,
            request=SQLRequest(sql_query="SELECT 1/0;"),
            current_user=user,
            db=db,
        )

        self.assertFalse(res["is_correct"])
        self.assertIn("Ошибка выполнения DDL", res["hint"])
        mock_repo.check_and_reward_task.assert_awaited_once_with(
            user_id=1,
            mission_id=5,
            task_id=5,
            is_correct=False,
        )

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_task_5_5_valid_trigger_is_accepted(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo

        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=110,
                expected_result={
                    "mode": "ddl",
                    "test_query": "INSERT INTO soldier ...",
                    "expect_error": True,
                },
            )
        )
        mock_sql_executor.simulate_ddl = AsyncMock(
            return_value={
                "columns": ["Результат"],
                "data": [["Исключение успешно перехвачено: Возраст призывника не может быть меньше 16 лет"]],
                "row_count": 1,
                "error_caught": True,
            }
        )
        mock_repo.check_and_reward_task = AsyncMock(
            return_value={
                "was_solved_before": False,
                "points_earned": 50,
                "points_penalty": 0,
                "message": "Правильно! Начислено 50 баллов",
                "awarded_achievements": [],
                "current_points": 150,
            }
        )
        mock_repo.add_solved_task = AsyncMock()

        user = SimpleNamespace(user_id=1, total_score=100)
        db = AsyncMock()

        valid_query = "CREATE OR REPLACE FUNCTION ...; CREATE TRIGGER ...;"
        res = await submit_sql_query(
            mission_id=5,
            task_id=5,
            request=SQLRequest(sql_query=valid_query),
            current_user=user,
            db=db,
            achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
        )

        self.assertTrue(res["is_correct"])
        self.assertEqual(res["hint"], "Триггер успешно заблокировал некорректную операцию")
        mock_repo.check_and_reward_task.assert_awaited_once_with(
            user_id=1,
            mission_id=5,
            task_id=5,
            is_correct=True,
            user_query=valid_query,
        )

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_run_sql_query_passes_test_cases_and_preview_flag(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        from src.api.task import run_sql_query

        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        cases = [{"name": "c1", "sql": "SELECT get_enlistment_age(1);", "expected_data": [[18]]}]
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=106,
                tags=["plpgsql"],
                expected_result={"mode": "ddl", "test_cases": cases},
            )
        )
        mock_sql_executor.simulate_ddl = AsyncMock(
            return_value={
                "columns": ["id", "age"],
                "data": [[1, 18]],
                "row_count": 1,
                "user_output": {"columns": ["id", "age"], "data": [[1, 18]], "row_count": 1},
                "test_output": {"columns": ["get_enlistment_age"], "data": [[18]], "row_count": 1},
            }
        )
        res = await run_sql_query(
            mission_id=5,
            task_id=1,
            request=SQLRequest(sql_query="CREATE ...; SELECT id, get_enlistment_age(id::int) FROM soldier;"),
            current_user=SimpleNamespace(user_id=1, total_score=100),
            db=AsyncMock(),
        )
        mock_sql_executor.simulate_ddl.assert_awaited_once_with(
            "CREATE ...; SELECT id, get_enlistment_age(id::int) FROM soldier;",
            "",
            expect_error=False,
            test_cases=cases,
            preview_user_queries=True,
        )
        validated = SQLResponse.model_validate(res)
        self.assertEqual(validated.user_output.data, [[1, 18]])
        self.assertEqual(validated.test_output.data, [[18]])

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_sql_query_with_test_cases_uses_all_cases_passed(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        cases = [{"name": "c1", "expect_error": True, "sql": "INSERT ..."}]
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=110,
                expected_result={
                    "mode": "ddl",
                    "test_cases": cases,
                    "columns": ["Результат"],
                    "data": [["Исключение успешно перехвачено: Возраст призывника не может быть меньше 16 лет"]],
                },
            )
        )
        mock_sql_executor.simulate_ddl = AsyncMock(
            return_value={
                "columns": ["Результат"],
                "data": [["Исключение успешно перехвачено: Возраст призывника не может быть меньше 16 лет"]],
                "row_count": 1,
                "all_cases_passed": True,
                "error_caught": True,
            }
        )
        mock_repo.check_and_reward_task = AsyncMock(
            return_value={
                "was_solved_before": False,
                "points_earned": 50,
                "points_penalty": 0,
                "message": "Правильно!",
                "awarded_achievements": [],
                "current_points": 150,
            }
        )
        res = await submit_sql_query(
            mission_id=5,
            task_id=5,
            request=SQLRequest(sql_query="CREATE ...;"),
            current_user=SimpleNamespace(user_id=1, total_score=100),
            db=AsyncMock(),
            achievement_repo=SimpleNamespace(evaluate=AsyncMock(return_value=[])),
        )
        self.assertTrue(res["is_correct"])
        mock_sql_executor.simulate_ddl.assert_awaited_once_with(
            "CREATE ...;",
            "",
            expect_error=False,
            test_cases=cases,
            preview_user_queries=False,
        )

    def test_reveal_expected_5_5_never_returns_placeholder(self):
        task_legacy = SimpleNamespace(
            expected_result={"mode": "ddl", "expect_error": True, "test_query": "INSERT ..."}
        )
        revealed_legacy = _reveal_expected(task_legacy)
        self.assertEqual(revealed_legacy["columns"], ["Результат"])
        self.assertNotIn("Успешная проверка DDL", revealed_legacy["data"][0][0])
        self.assertIn("Исключение успешно перехвачено", revealed_legacy["data"][0][0])

        task_cases = SimpleNamespace(
            expected_result={
                "mode": "ddl",
                "test_cases": [
                    {
                        "sql": "INSERT ...",
                        "expect_error": True,
                        "expected_error_substring": "Возраст призывника не может быть меньше 16 лет",
                    }
                ],
            }
        )
        revealed_cases = _reveal_expected(task_cases)
        self.assertEqual(revealed_cases["columns"], ["Результат"])
        self.assertIn("Возраст призывника не может быть меньше 16 лет", revealed_cases["data"][0][0])

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_does_not_penalize_on_driver_cache_error(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        from src.utils.sql_executor import DriverCacheError

        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=106,
                expected_result={"mode": "ddl", "test_cases": [{"sql": "SELECT 1", "expected_data": [[1]]}]},
            )
        )
        mock_repo.check_and_reward_task = AsyncMock()
        mock_sql_executor.simulate_ddl = AsyncMock(side_effect=DriverCacheError())
        with self.assertRaises(HTTPException) as ctx:
            await submit_sql_query(
                mission_id=5,
                task_id=1,
                request=SQLRequest(sql_query="CREATE ...;"),
                current_user=SimpleNamespace(user_id=1, total_score=100),
                db=AsyncMock(),
            )
        self.assertEqual(ctx.exception.status_code, 503)
        mock_repo.check_and_reward_task.assert_not_awaited()

    @patch("src.api.task.sql_executor")
    @patch("src.api.task.TaskRepository")
    @patch("src.api.task.log_user_event", new_callable=AsyncMock)
    async def test_submit_sql_query_empty_test_cases_does_not_vacuously_pass(
        self, mock_log_event, mock_repo_class, mock_sql_executor
    ):
        mock_repo = MagicMock()
        mock_repo_class.return_value = mock_repo
        mock_repo.get_task_info = AsyncMock(
            return_value=SimpleNamespace(
                task_global_id=110,
                expected_result={
                    "mode": "ddl",
                    "test_cases": [],
                    "test_query": "SELECT 1;",
                    "data": [[1]],
                },
            )
        )
        mock_sql_executor.simulate_ddl = AsyncMock(
            return_value={"columns": ["c"], "data": [[2]], "row_count": 1, "all_cases_passed": True}
        )
        mock_repo.check_and_reward_task = AsyncMock(
            return_value={
                "was_solved_before": False,
                "points_earned": 0,
                "points_penalty": 10,
                "message": "Неверно",
                "awarded_achievements": [],
                "current_points": 90,
            }
        )
        res = await submit_sql_query(
            mission_id=5,
            task_id=5,
            request=SQLRequest(sql_query="CREATE ...;"),
            current_user=SimpleNamespace(user_id=1, total_score=100),
            db=AsyncMock(),
        )
        self.assertFalse(res["is_correct"])
        mock_sql_executor.simulate_ddl.assert_awaited_once_with(
            "CREATE ...;", "SELECT 1;", expect_error=False
        )


if __name__ == "__main__":
    unittest.main()
