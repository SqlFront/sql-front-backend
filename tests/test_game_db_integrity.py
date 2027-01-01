"""Integrity, historical accuracy, anti-degeneracy, and Mission 5 tests for game_db after 004_qa_data_hygiene.sql."""

import os
import unittest

import asyncpg


def _get_game_db_dsn(superuser: bool = False) -> str:
    url = os.getenv("TEST_GAME_DB_URL") or (
        os.getenv("DATABASE_URL") if superuser else os.getenv("GAME_DATABASE_URL")
    )
    if not url:
        return "postgresql://postgres:postgres@localhost:5430/game_db"
    dsn = url.replace("postgresql+asyncpg://", "postgresql://")
    if "postgres:5432" in dsn:
        dsn = dsn.replace("postgres:5432", "localhost:5430")
    if superuser and dsn.endswith("/users_db"):
        dsn = dsn[: -len("/users_db")] + "/game_db"
    return dsn


class TestGameDbIntegrity(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.dsn = _get_game_db_dsn(superuser=False)
        try:
            self.conn = await asyncpg.connect(self.dsn, timeout=3)
        except Exception:
            # Fall back to local docker postgres superuser if env creds aren't exported
            fallback = "postgresql://postgres:postgres@localhost:5430/game_db"
            try:
                self.conn = await asyncpg.connect(fallback, timeout=3)
            except Exception as e:
                self.skipTest(f"game_db is not reachable ({e})")

    async def asyncTearDown(self):
        if getattr(self, "conn", None) and not self.conn.is_closed():
            await self.conn.close()

    async def test_no_enemy_units_in_military_unit(self):
        bad = await self.conn.fetchval(
            """
            SELECT COUNT(*) FROM military_unit
            WHERE id = 24 OR unit_type = 'противник' OR unit_name ILIKE '%Хорст Вессель%'
            """
        )
        self.assertEqual(bad, 0)

        ss_date = await self.conn.fetchval(
            """
            SELECT formation_date FROM enemy_unit
            WHERE unit_name = '18-я дивизия СС "Хорст Вессель"'
            """
        )
        self.assertIsNotNone(ss_date)
        self.assertGreaterEqual(str(ss_date), "1944-01-01")

        min_form = await self.conn.fetchval("SELECT MIN(formation_date) FROM military_unit")
        self.assertGreaterEqual(str(min_form), "1941-06-22")

    async def test_entities_deduplicated_and_links_present(self):
        self.assertEqual(
            await self.conn.fetchval("SELECT COUNT(*) - COUNT(DISTINCT unit_name) FROM military_unit"),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM military_unit WHERE unit_name ILIKE '%чехословац%'"
            ),
            1,
        )
        self.assertEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) - COUNT(DISTINCT (battle_name, start_date, end_date, location)) FROM battle"
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM battle WHERE id IN (16, 28)"
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM enemy_unit WHERE id = 34"
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM battle_military_unit WHERE (battle_id, unit_id) IN ((4, 3), (3, 21))"
            ),
            2,
        )
        self.assertEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM battle_enemy_unit WHERE (battle_id, enemy_unit_id) = (4, 8)"
            ),
            1,
        )

    async def test_historical_accuracy_cities_ranks_and_units(self):
        self.assertEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM soldier WHERE enlistment_city IN ('Волгоград', 'Самара')"
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM soldier WHERE EXTRACT(YEAR FROM enlistment_date) - birth_year < 16"
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM soldier WHERE rank IN ('радист','снайпер','зенитчик','разведчик','санитар','хирург','медсестра','связист')"
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval("SELECT COUNT(*) FROM soldier WHERE specialty IS NULL"),
            0,
        )
        # specialty column MUST remain nullable for Task 5.5 INSERT compatibility
        is_nullable = await self.conn.fetchval(
            """
            SELECT is_nullable FROM information_schema.columns
            WHERE table_schema = 'public' AND table_name = 'soldier' AND column_name = 'specialty'
            """
        )
        self.assertEqual(is_nullable, "YES")

        self.assertEqual(
            await self.conn.fetchval("SELECT unit_type FROM military_unit WHERE id = 8"),
            "общевойсковая",
        )
        # Women's aviation regiments 18 and 28 contain only female soldiers
        non_female_in_women_regts = await self.conn.fetchval(
            """
            SELECT COUNT(*) FROM military_service ms
            JOIN soldier s ON s.id = ms.soldier_id
            WHERE ms.unit_id IN (18, 28) AND s.gender <> 'женский'
            """
        )
        self.assertEqual(non_female_in_women_regts, 0)
        # Penal company 11 has no senior officers
        senior_in_penal = await self.conn.fetchval(
            """
            SELECT COUNT(*) FROM military_service ms
            JOIN soldier s ON s.id = ms.soldier_id
            WHERE ms.unit_id = 11 AND s.rank IN ('майор','подполковник','полковник','генерал-майор')
            """
        )
        self.assertEqual(senior_in_penal, 0)
        # 1st marine brigade (12) has marines serving during Sevastopol battle (1941-1942)
        marines_12 = await self.conn.fetchval(
            """
            SELECT COUNT(*) FROM military_service ms
            JOIN soldier s ON s.id = ms.soldier_id
            JOIN battle_military_unit bmu ON bmu.unit_id = ms.unit_id
            JOIN battle b ON b.id = bmu.battle_id
            WHERE ms.unit_id = 12 AND b.id = 7
              AND s.branch = 'морская пехота'
              AND ms.start_date <= b.end_date
              AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)
            """
        )
        self.assertGreaterEqual(marines_12, 2)
        # Enemy unit names and destruction dates
        self.assertEqual(
            await self.conn.fetchval("SELECT unit_name FROM enemy_unit WHERE id = 2"),
            'Армейская группа "Кемпф"',
        )
        self.assertEqual(
            await self.conn.fetchval("SELECT unit_name FROM enemy_unit WHERE id = 35"),
            'Эскадра StG2 "Иммельман"',
        )
        jg_nulls = await self.conn.fetchval(
            "SELECT COUNT(*) FROM enemy_unit WHERE id IN (4, 11) AND destruction_date IS NULL"
        )
        self.assertEqual(jg_nulls, 0)
        # Task 0.32 still returns non-empty rows
        self.assertGreaterEqual(
            await self.conn.fetchval("SELECT COUNT(*) FROM enemy_unit WHERE destruction_date IS NULL"),
            2,
        )

    async def test_equipment_and_assignments_consistency(self):
        self.assertEqual(
            await self.conn.fetchval("SELECT COUNT(*) FROM equipment WHERE item_name IN ('82-мм', '50-мм')"),
            0,
        )
        self.assertNotEqual(
            await self.conn.fetchval("SELECT equipment_type FROM equipment WHERE id = 6"),
            "миномёты",
        )
        self.assertEqual(
            await self.conn.fetchval(
                """
                SELECT COUNT(*) FROM equipment e
                JOIN military_unit mu ON mu.id = e.unit_id
                WHERE e.last_replenishment < mu.formation_date
                """
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                """
                SELECT COUNT(*) FROM equipment_assignment ea
                JOIN equipment e ON e.id = ea.equipment_id
                JOIN military_service ms ON ms.soldier_id = ea.soldier_id
                WHERE e.unit_id <> ms.unit_id
                   OR ea.quantity > e.quantity
                   OR ea.issue_date < ms.start_date
                   OR ea.issue_date > COALESCE(ms.end_date, DATE '9999-12-31')
                """
            ),
            0,
        )

    async def test_chronology_outcomes_and_battle_enemy_unit(self):
        self.assertEqual(
            await self.conn.fetchval(
                """
                SELECT COUNT(*) FROM military_service ms
                JOIN military_unit mu ON mu.id = ms.unit_id
                JOIN soldier s ON s.id = ms.soldier_id
                WHERE ms.start_date < mu.formation_date OR ms.start_date < s.enlistment_date
                """
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                """
                SELECT COUNT(*) FROM soldier s
                JOIN military_service ms ON ms.soldier_id = s.id
                WHERE s.status IN ('убит', 'пропал без вести')
                  AND NOT EXISTS (
                    SELECT 1 FROM battle_military_unit bmu
                    JOIN battle b ON b.id = bmu.battle_id
                    WHERE bmu.unit_id = ms.unit_id
                      AND ms.start_date <= b.end_date
                      AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)
                  )
                """
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                """
                SELECT COUNT(*) FROM soldier_medal sm
                JOIN soldier s ON s.id = sm.soldier_id
                JOIN medal m ON m.id = sm.medal_id
                JOIN military_service ms ON ms.soldier_id = s.id
                WHERE sm.award_date < s.enlistment_date
                   OR sm.award_date < m.establishment_date
                   OR (s.status IN ('убит', 'пропал без вести') AND sm.award_date > ms.end_date)
                """
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                """
                SELECT COUNT(*) FROM battle_enemy_unit beu
                JOIN battle b ON b.id = beu.battle_id
                JOIN enemy_unit eu ON eu.id = beu.enemy_unit_id
                WHERE eu.formation_date > b.end_date
                   OR (eu.destruction_date IS NOT NULL AND eu.destruction_date < b.start_date)
                """
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                """
                SELECT COUNT(*) FROM battle
                WHERE outcome NOT IN ('победа СССР', 'поражение СССР', 'тактическая ничья')
                   OR outcome IS NULL
                """
            ),
            0,
        )
        self.assertEqual(
            await self.conn.fetchval(
                """
                SELECT COUNT(*) FROM battle_enemy_unit beu
                JOIN enemy_unit eu ON eu.id = beu.enemy_unit_id
                WHERE beu.battle_id = 25 AND eu.unit_name ILIKE '%Фельдхернхалле%'
                """
            ),
            0,
        )

    async def test_anti_degeneracy_and_mission5_invariants(self):
        self.assertGreaterEqual(
            await self.conn.fetchval("SELECT COUNT(*) FROM soldier WHERE full_name LIKE 'Иванов%'"),
            3,
        )
        self.assertGreaterEqual(
            await self.conn.fetchval("SELECT COUNT(*) FROM soldier WHERE full_name LIKE 'Ивановский%'"),
            1,
        )
        self.assertGreaterEqual(
            await self.conn.fetchval("SELECT COUNT(*) FROM battle WHERE location = 'Сталинград'"),
            2,
        )
        self.assertGreaterEqual(
            await self.conn.fetchval("SELECT COUNT(*) FROM battle WHERE battle_name ILIKE '%освобождение%'"),
            2,
        )
        # Unit 6 stays empty for LEFT JOIN vs INNER JOIN tests
        self.assertEqual(
            await self.conn.fetchval("SELECT COUNT(*) FROM military_service WHERE unit_id = 6"),
            0,
        )
        # At least one unit has combat_efficiency IS NULL (Task 1.24)
        self.assertGreaterEqual(
            await self.conn.fetchval("SELECT COUNT(*) FROM military_unit WHERE combat_efficiency IS NULL"),
            1,
        )
        # >= 2 units with tie ms.start_date (Task 1.25)
        tie_units = await self.conn.fetchval(
            """
            SELECT COUNT(*) FROM (
                SELECT unit_id FROM military_service
                GROUP BY unit_id, start_date HAVING COUNT(*) >= 2
            ) t
            """
        )
        self.assertGreaterEqual(tie_units, 2)
        # Killed in >= 4 distinct months of 1942 (Task 1.12)
        months_1942 = await self.conn.fetchval(
            """
            SELECT COUNT(DISTINCT EXTRACT(MONTH FROM ms.end_date))
            FROM soldier s JOIN military_service ms ON ms.soldier_id = s.id
            WHERE s.status = 'убит' AND EXTRACT(YEAR FROM ms.end_date) = 1942
            """
        )
        self.assertGreaterEqual(months_1942, 4)
        # Multiple medals per soldier & (unit, medal) awarded >= 2 (Tasks 2.1, 2.10)
        self.assertGreaterEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM (SELECT soldier_id FROM soldier_medal GROUP BY soldier_id HAVING COUNT(*) >= 2) t"
            ),
            3,
        )
        self.assertGreaterEqual(
            await self.conn.fetchval(
                """
                SELECT COUNT(*) FROM (
                    SELECT ms.unit_id, sm.medal_id FROM soldier_medal sm
                    JOIN military_service ms ON ms.soldier_id = sm.soldier_id
                    GROUP BY ms.unit_id, sm.medal_id HAVING COUNT(*) >= 2
                ) t
                """
            ),
            2,
        )
        # Task 1.10 issues on 1943-01-11, 12 (>=2), 13
        self.assertGreaterEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM equipment_assignment WHERE issue_date = '1943-01-12'"
            ),
            2,
        )
        self.assertGreaterEqual(
            await self.conn.fetchval(
                "SELECT COUNT(*) FROM equipment_assignment WHERE issue_date IN ('1943-01-11', '1943-01-13')"
            ),
            2,
        )
        # Task 2.9: one equipment_type issued in >= 4 consecutive years
        max_years = await self.conn.fetchval(
            """
            SELECT MAX(ycnt) FROM (
                SELECT e.equipment_type, COUNT(DISTINCT EXTRACT(YEAR FROM ea.issue_date)) AS ycnt
                FROM equipment_assignment ea JOIN equipment e ON e.id = ea.equipment_id
                GROUP BY e.equipment_type
            ) t
            """
        )
        self.assertGreaterEqual(max_years, 4)
        # Task 2.7: at least one equipment item in [1.0*sd, 1.2*sd) and one in [1.2*sd, 1.5*sd)
        in_1_0_to_1_2 = await self.conn.fetchval(
            """
            WITH stats AS (SELECT AVG(quantity) AS mu, STDDEV(quantity) AS sd FROM equipment)
            SELECT COUNT(*) FROM equipment e CROSS JOIN stats s
            WHERE (e.quantity - s.mu) / NULLIF(s.sd, 0) >= 1.0
              AND (e.quantity - s.mu) / NULLIF(s.sd, 0) < 1.2
            """
        )
        in_1_2_to_1_5 = await self.conn.fetchval(
            """
            WITH stats AS (SELECT AVG(quantity) AS mu, STDDEV(quantity) AS sd FROM equipment)
            SELECT COUNT(*) FROM equipment e CROSS JOIN stats s
            WHERE (e.quantity - s.mu) / NULLIF(s.sd, 0) >= 1.2
              AND (e.quantity - s.mu) / NULLIF(s.sd, 0) < 1.5
            """
        )
        self.assertGreaterEqual(in_1_0_to_1_2, 1)
        self.assertGreaterEqual(in_1_2_to_1_5, 1)

        # Mission 5 invariants
        s1 = await self.conn.fetchrow(
            "SELECT birth_year, enlistment_date FROM soldier WHERE id = 1"
        )
        self.assertEqual(s1["birth_year"], 1923)
        self.assertEqual(str(s1["enlistment_date"]), "1941-08-01")
        s1_open = await self.conn.fetchval(
            "SELECT COUNT(*) FROM military_service WHERE soldier_id = 1 AND unit_id = 1 AND end_date IS NULL"
        )
        self.assertEqual(s1_open, 1)
        self.assertEqual(
            await self.conn.fetchval("SELECT unit_name FROM military_unit WHERE id = 12"),
            "1-я морская бригада",
        )
        seq_val = await self.conn.fetchval("SELECT last_value FROM public.military_service_id_seq")
        max_ms_id = await self.conn.fetchval("SELECT MAX(id) FROM public.military_service")
        self.assertGreaterEqual(seq_val, max_ms_id)
