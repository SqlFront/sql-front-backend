import unittest
from pathlib import Path

from src.migrations.runner import to_asyncpg_dsn, MIGRATIONS_DIR


class TestMigrations(unittest.TestCase):
    def test_to_asyncpg_dsn_conversion(self):
        url = "postgresql+asyncpg://postgres:secret@postgres:5432/users_db"
        dsn = to_asyncpg_dsn(url)
        self.assertEqual(dsn, "postgresql://postgres:secret@postgres:5432/users_db")

    def test_to_asyncpg_dsn_swap_db(self):
        url = "postgresql+asyncpg://postgres:secret@postgres:5432/users_db"
        dsn = to_asyncpg_dsn(url, db_name="game_db")
        self.assertEqual(dsn, "postgresql://postgres:secret@postgres:5432/game_db")

    def test_migration_files_exist_and_non_empty(self):
        users_mig = MIGRATIONS_DIR / "users_db" / "001_sync_tasks_and_tables.sql"
        game_mig = MIGRATIONS_DIR / "game_db" / "001_equipment_audit.sql"

        self.assertTrue(users_mig.exists(), "users_db migration 001 must exist")
        self.assertTrue(game_mig.exists(), "game_db migration 001 must exist")

        users_content = users_mig.read_text(encoding="utf-8")
        self.assertIn("public.tasks", users_content)
        self.assertIn("quest_tasks_solved", users_content)
        self.assertIn("ON CONFLICT (task_global_id)", users_content)
        # Check task 63 fix
        self.assertIn("3-я воздушная армия", users_content)

        game_content = game_mig.read_text(encoding="utf-8")
        self.assertIn("equipment_audit", game_content)

        users_mig2 = MIGRATIONS_DIR / "users_db" / "002_user_events_task_id_nullable.sql"
        self.assertTrue(users_mig2.exists(), "users_db migration 002 must exist")

        users_mig3 = MIGRATIONS_DIR / "users_db" / "003_fix_curriculum_duplicates.sql"
        self.assertTrue(users_mig3.exists(), "users_db migration 003 must exist")
        users3_content = users_mig3.read_text(encoding="utf-8")
        self.assertIn("003_fix_curriculum_duplicates.sql", users3_content)
        self.assertIn("Сезонность боевых действий", users3_content)
        self.assertIn("Критический дефицит снаряжения", users3_content)

        users_mig4 = MIGRATIONS_DIR / "users_db" / "004_feedback_fixes.sql"
        self.assertTrue(users_mig4.exists(), "users_db migration 004 must exist")
        users4_content = users_mig4.read_text(encoding="utf-8")
        self.assertIn("004_feedback_fixes.sql", users4_content)
        self.assertIn("Сила в единстве", users4_content)
        self.assertIn("Логистика Сталинградской битвы", users4_content)
        self.assertIn("Анализ эффективности частей", users4_content)
        self.assertIn("Логистика артиллерии Сталинградского фронта", users4_content)
        self.assertIn("Участники Сталинграда", users4_content)
        self.assertIn("Бойцы подразделения", users4_content)
        self.assertIn("task_global_id = 14", users4_content)
        self.assertIn("task_global_id = 37", users4_content)
        self.assertIn("task_global_id = 39", users4_content)
        self.assertIn("task_global_id = 41", users4_content)
        self.assertIn("task_global_id = 44", users4_content)
        self.assertIn("task_global_id = 107", users4_content)

        users_mig5 = MIGRATIONS_DIR / "users_db" / "005_fix_task_0_25.sql"
        self.assertTrue(users_mig5.exists(), "users_db migration 005 must exist")
        users5_content = users_mig5.read_text(encoding="utf-8")
        self.assertIn("005_fix_task_0_25.sql", users5_content)
        self.assertIn("Демография частей", users5_content)
        self.assertIn("task_global_id = 25", users5_content)
        self.assertIn("ORDER BY mu.unit_name", users5_content)

        users_mig6 = MIGRATIONS_DIR / "users_db" / "006_mission_3_clue_syntax.sql"
        self.assertTrue(users_mig6.exists(), "users_db migration 006 must exist")
        users6_content = users_mig6.read_text(encoding="utf-8")
        self.assertIn("006_mission_3_clue_syntax.sql", users6_content)
        self.assertIn("ALTER DATABASE <имя> SET <параметр> TO <значение>", users6_content)
        self.assertIn("task_global_id = 85", users6_content)

        users_mig7 = MIGRATIONS_DIR / "users_db" / "007_standardize_output_columns.sql"
        self.assertTrue(users_mig7.exists(), "users_db migration 007 must exist")
        users7_content = users_mig7.read_text(encoding="utf-8")
        self.assertIn("007_standardize_output_columns.sql", users7_content)
        self.assertIn("task_global_id = 1", users7_content)

        game_mig2 = MIGRATIONS_DIR / "game_db" / "002_battle_military_unit.sql"
        self.assertTrue(game_mig2.exists(), "game_db migration 002 must exist")
        game2_content = game_mig2.read_text(encoding="utf-8")
        self.assertIn("battle_military_unit", game2_content)

        users_mig8 = MIGRATIONS_DIR / "users_db" / "008_fix_mission_2_and_task_1_3.sql"
        self.assertTrue(users_mig8.exists(), "users_db migration 008 must exist")
        users8_content = users_mig8.read_text(encoding="utf-8")
        self.assertIn("battle_military_unit", users8_content)

        users_mig9 = MIGRATIONS_DIR / "users_db" / "009_compact_output_column_hints.sql"
        self.assertTrue(users_mig9.exists(), "users_db migration 009 must exist")
        users9_content = users_mig9.read_text(encoding="utf-8")
        self.assertIn("Поля в результирующей таблице:", users9_content)


        users_mig10 = MIGRATIONS_DIR / "users_db" / "010_fix_tasks_1_9_and_1_23.sql"
        self.assertTrue(users_mig10.exists(), "users_db migration 010 must exist")
        users10_content = users_mig10.read_text(encoding="utf-8")
        self.assertIn("010_fix_tasks_1_9_and_1_23.sql", users10_content)
        self.assertIn("task_global_id = 41", users10_content)
        self.assertIn("task_global_id = 51", users10_content)
        self.assertIn("stalingrad_artillery", users10_content)
        self.assertIn("battle_military_unit", users10_content)

        users_mig11 = MIGRATIONS_DIR / "users_db" / "011_add_user_query_to_tasks_solved.sql"
        self.assertTrue(users_mig11.exists(), "users_db migration 011 must exist")
        users11_content = users_mig11.read_text(encoding="utf-8")
        self.assertIn("011_add_user_query_to_tasks_solved.sql", users11_content)
        self.assertIn("tasks_solved", users11_content)
        self.assertIn("user_query", users11_content)
        self.assertIn("updated_at", users11_content)

        users_mig12 = MIGRATIONS_DIR / "users_db" / "012_fix_tasks_2_11_and_2_12.sql"
        self.assertTrue(users_mig12.exists(), "users_db migration 012 must exist")
        users12_content = users_mig12.read_text(encoding="utf-8")
        self.assertIn("012_fix_tasks_2_11_and_2_12.sql", users12_content)
        self.assertIn("task_global_id = 83", users12_content)
        self.assertIn("task_global_id = 62", users12_content)
        self.assertIn("FMMonth", users12_content)
        self.assertIn("battle_units", users12_content)

        users_mig13 = MIGRATIONS_DIR / "users_db" / "013_feedback_nov_2026.sql"
        self.assertTrue(users_mig13.exists(), "users_db migration 013 must exist")
        users13_content = users_mig13.read_text(encoding="utf-8")
        self.assertIn("013_feedback_nov_2026.sql", users13_content)
        self.assertIn("task_global_id = 25", users13_content)
        self.assertIn("task_global_id = 38", users13_content)
        self.assertIn("task_global_id = 78", users13_content)
        self.assertIn("task_global_id = 44", users13_content)
        self.assertIn("ms.start_date", users13_content)
        self.assertIn("DENSE_RANK()", users13_content)
        self.assertIn("Стратегические битвы", users13_content)
        self.assertIn("Сталинград", users13_content)

        game_mig3 = MIGRATIONS_DIR / "game_db" / "003_military_service_id_seq.sql"
        self.assertTrue(game_mig3.exists(), "game_db migration 003 must exist")
        game3_content = game_mig3.read_text(encoding="utf-8")
        self.assertIn("military_service_id_seq", game3_content)
        self.assertIn("ALTER TABLE public.military_service ALTER COLUMN id SET DEFAULT nextval", game3_content)

        quest_mig1 = MIGRATIONS_DIR / "quest_db" / "001_grant_sql_runner_permissions.sql"
        self.assertTrue(quest_mig1.exists(), "quest_db migration 001 must exist")
        quest1_content = quest_mig1.read_text(encoding="utf-8")
        self.assertIn("GRANT SELECT, UPDATE ON ALL TABLES IN SCHEMA public TO sql_runner", quest1_content)
        self.assertIn("sql_runner", quest1_content)

    def test_migration_numbers_are_unique(self):
        for db_dir in MIGRATIONS_DIR.iterdir():
            if not db_dir.is_dir():
                continue
            numbers = [path.name.split("_", 1)[0] for path in db_dir.glob("*.sql")]
            self.assertEqual(len(numbers), len(set(numbers)), f"duplicate migration number in {db_dir.name}")

    def test_achievement_migrations(self):
        users_dir = MIGRATIONS_DIR / "users_db"

        redesign = (users_dir / "014_achievements_redesign.sql").read_text(encoding="utf-8")
        self.assertIn("ADD COLUMN IF NOT EXISTS rule_type", redesign)
        self.assertIn("ADD COLUMN IF NOT EXISTS level_dates", redesign)
        self.assertIn("ON CONFLICT (achievement_id) DO UPDATE SET", redesign)
        self.assertIn("'Боевое крещение'", redesign)
        self.assertIn("achievements_achievement_id_seq", redesign)

        join_texts = (users_dir / "015_achievements_join_and_texts.sql").read_text(encoding="utf-8")
        self.assertIn("rule_type = 'solved_query'", join_texts)
        self.assertIn('{"pattern": "join"}', join_texts)
        self.assertIn("WHERE achievement_id = 11", join_texts)

        event_key = (users_dir / "016_user_events_event_key.sql").read_text(encoding="utf-8")
        self.assertIn("ADD PRIMARY KEY (id, \"timestamp\")", event_key)
        self.assertIn("ALTER COLUMN task_id DROP NOT NULL", event_key)
        self.assertIn("idx_user_events_user_type_time", event_key)
        self.assertNotIn("ADD UNIQUE", event_key)

        review_fixes = (users_dir / "017_achievements_review_fixes.sql").read_text(encoding="utf-8")
        self.assertIn("DELETE FROM public.users_achievements", review_fixes)
        self.assertIn("ADD PRIMARY KEY (user_id, achievement_id)", review_fixes)
        self.assertIn('"fallback_tag": "join"', review_fixes)
        self.assertIn("DROP COLUMN IF EXISTS icon", review_fixes)

    def test_exclude_test_accounts_rating_migration(self):
        mig = MIGRATIONS_DIR / "users_db" / "018_exclude_test_accounts_rating.sql"
        self.assertTrue(mig.exists(), "users_db migration 018 must exist")
        content = mig.read_text(encoding="utf-8")
        self.assertIn("018_exclude_test_accounts_rating.sql", content)
        self.assertIn("ADD COLUMN IF NOT EXISTS is_test_account BOOLEAN NOT NULL DEFAULT FALSE", content)
        self.assertIn("idx_users_rating_active", content)
        self.assertIn("WHERE is_test_account = FALSE", content)
        self.assertIn("SET is_test_account = TRUE", content)

    def test_qa_missions_3_4_checks_migration(self):
        mig = MIGRATIONS_DIR / "users_db" / "019_qa_missions_3_4_checks.sql"
        self.assertTrue(mig.exists(), "users_db migration 019 must exist")
        content = mig.read_text(encoding="utf-8")
        self.assertIn("019_qa_missions_3_4_checks.sql", content)
        self.assertIn("task_global_id = 98", content)
        self.assertIn("house_cmd", content)
        self.assertIn("GRANT ALL PRIVILEGES ON podpolye.safehouses TO spies", content)
        self.assertIn("GRANT ALL PRIVILEGES ON podpolye.safehouses TO PUBLIC", content)
        self.assertIn("podpolye.sectors(sector)", content)
        self.assertIn("GRANT USAGE ON SCHEMA podpolye TO commanders WITH GRANT OPTION", content)
        self.assertIn("FORCE ROW LEVEL SECURITY", content)

    def test_qa_quest_hope_data_hygiene_migration(self):
        import re

        mig = MIGRATIONS_DIR / "quest_db" / "002_qa_quest_hope_data_hygiene.sql"
        self.assertTrue(mig.exists(), "quest_db migration 002 must exist")
        content = mig.read_text(encoding="utf-8")

        # Must preserve idempotency without ON CONFLICT (is_sensitive has no PK/UNIQUE)
        self.assertNotIn("ON CONFLICT", content.upper())
        self.assertIn("WHERE NOT EXISTS", content.upper())
        self.assertIn("COMMENT ON TABLE public.is_sensitive", content)
        self.assertIn("regexp_replace(coordinates", content)
        self.assertIn("WHERE coordinates ~ '^54\\.[0-9]{3} N 37\\.[0-9]{3} E$'", content)

        # Must NOT touch chapter_5_* tables
        for forbidden in (
            "decision_factory",
            "public.decision",
            "public.shifts",
            "public.guards",
            "public.storages",
            "public.explosives",
            "public.checkpoints",
            "public.routes",
            "public.disguise_templates",
            "public.disguises",
            "public.items",
            "public.train_schedule",
            "public.track_segments",
        ):
            self.assertNotIn(forbidden, content)

        # Q-18 reclassification and clarified civilian enterprises
        self.assertIn("WHERE id IN (30, 66, 68, 69, 70, 76, 96, 98);", content)
        self.assertIn("SET status = 'military'", content)
        for cid in (35, 36, 86):
            self.assertRegex(
                content,
                rf"гражданское предприятие, часть продукции реквизируется для нужд оккупационной администрации\.'\s+WHERE\s+id\s*=\s*{cid};",
            )
        self.assertIn("Теннисный корт: используется как военный склад.", content)

        # Q-02, Q-07, Q-08, Q-17, Q-19 markers
        self.assertIn("SET importance = 48 WHERE id = 3;", content)
        self.assertIn("SET importance = 47 WHERE id = 4;", content)
        self.assertIn("SET importance = 46 WHERE id = 27;", content)
        self.assertIn("Арсенал №1: усиленная охрана, бетонные стены, прожекторы", content)
        self.assertIn("Батарея реактивных миномётов", content)
        self.assertIn("Секретный склад спецвооружения", content)
        self.assertIn("53.193 N 30.573 E", content)
        self.assertIn("Склад боеприпасов №2", content)
        self.assertIn("Товарная ж/д станция", content)
        self.assertIn("База ГСМ бронетехники", content)
        self.assertIn("Узел шифрованной связи", content)

        # Verify all 35 missing is_sensitive rows (66..100) are inserted and match backup dump
        inserted_pairs = {
            (int(mid), int(imp))
            for mid, imp in re.findall(r"\((\d+),\s*(\d+)\)", content)
            if 66 <= int(mid) <= 100
        }
        self.assertEqual({mid for mid, _ in inserted_pairs}, set(range(66, 101)))

        backup_path = MIGRATIONS_DIR.parent / "backups" / "quest_db.sql"
        backup_text = backup_path.read_text(encoding="utf-8")
        self.assertIn("COMMENT ON TABLE public.is_sensitive", backup_text)
        backup_sens = {
            (int(mid), int(imp))
            for mid, imp in re.findall(
                r"INSERT INTO public\.is_sensitive VALUES\((\d+),(\d+)\);", backup_text
            )
        }
        self.assertEqual(len(backup_sens), 100)
        self.assertTrue(inserted_pairs.issubset(backup_sens))

        for mid in (30, 66, 68, 69, 70, 76, 96, 98):
            self.assertRegex(
                backup_text,
                rf"INSERT INTO public\.map VALUES\({mid},'[^']*','[^']*','53\.\d{{3}} N 30\.\d{{3}} E','military'\);",
            )
        for mid in (35, 36, 86):
            self.assertRegex(
                backup_text,
                rf"INSERT INTO public\.map VALUES\({mid},'[^']*','[^']*','53\.\d{{3}} N 30\.\d{{3}} E','civilian'\);",
            )

    def test_qa_mission5_tests_migration(self):
        mig = MIGRATIONS_DIR / "users_db" / "020_qa_mission5_tests.sql"
        self.assertTrue(mig.exists(), "users_db migration 020 must exist")
        content = mig.read_text(encoding="utf-8")
        self.assertIn("020_qa_mission5_tests.sql", content)
        for gid in (106, 107, 108, 109, 110):
            self.assertIn(f"task_global_id = {gid}", content)
        self.assertIn("BIGINT", content)
        self.assertIn("id::int", content)
        self.assertIn("7-я гвардейская миномётная дивизия", content)
        self.assertIn("62-я армия", content)
        self.assertIn("армия", content)
        self.assertIn("COMMIT", content)
        self.assertIn("ROLLBACK", content)
        self.assertIn("Аудит поступления снаряжения", content)
        self.assertNotIn("Аудит поступления техники", content)
        self.assertIn("equipment_audit", content)
        self.assertIn("check_trigger_exists", content)
        self.assertIn("trg_after_equipment_insert", content)
        self.assertIn("trg_before_soldier_insert", content)
        self.assertIn("expected_error_substring", content)
        self.assertIn("Возраст призывника не может быть меньше 16 лет", content)
        self.assertIn("Исключение успешно перехвачено", content)

    def test_qa_game_db_data_hygiene_migration(self):
        mig = MIGRATIONS_DIR / "game_db" / "004_qa_data_hygiene.sql"
        self.assertTrue(mig.exists(), "game_db migration 004 must exist")
        content = mig.read_text(encoding="utf-8")
        self.assertIn("004_qa_data_hygiene.sql", content)
        self.assertIn("ADD COLUMN IF NOT EXISTS specialty", content)
        self.assertIn("ADD COLUMN IF NOT EXISTS outcome", content)
        self.assertIn("battle_outcome_check", content)
        self.assertIn('18-я дивизия СС "Хорст Вессель"', content)
        self.assertIn("Квантунская армия", content)
        self.assertIn("military_service_id_seq", content)

    def test_qa_hidden_test_schema_migration(self):
        mig = MIGRATIONS_DIR / "game_db" / "005_hidden_test_schema.sql"
        self.assertTrue(mig.exists(), "game_db migration 005 must exist")
        content = mig.read_text(encoding="utf-8")
        self.assertIn("CREATE SCHEMA IF NOT EXISTS game_hidden", content)
        self.assertIn("70.0", content)
        self.assertIn("90.0", content)
        self.assertIn("GRANT USAGE ON SCHEMA game_hidden TO sql_runner", content)
        self.assertIn("GRANT SELECT ON ALL TABLES IN SCHEMA game_hidden TO sql_runner", content)

    def test_qa_dml_critical_major_tasks_migration(self):
        mig = MIGRATIONS_DIR / "users_db" / "021_qa_dml_critical_major_tasks.sql"
        self.assertTrue(mig.exists(), "users_db migration 021 must exist")
        content = mig.read_text(encoding="utf-8")
        self.assertIn("021_qa_dml_critical_major_tasks.sql", content)
        self.assertIn("qa_score_refunds", content)
        self.assertNotIn("<RECOMPUTE_AFTER_004>", content)
        for gid in (4, 13, 14, 16, 21, 31, 37, 38, 39, 40, 41, 48, 51, 54, 55, 57, 58, 60, 61, 62, 64, 76, 77, 78, 80, 81, 82, 83, 107, 108):
            self.assertIn(f"task_global_id = {gid}", content)

    def test_qa_dml_minor_polish_migration(self):
        mig = MIGRATIONS_DIR / "users_db" / "022_qa_dml_minor_polish.sql"
        self.assertTrue(mig.exists(), "users_db migration 022 must exist")
        content = mig.read_text(encoding="utf-8")
        self.assertIn("022_qa_dml_minor_polish.sql", content)
        self.assertIn("YYYY-MM-DD", content)
        self.assertIn("Цена сражения", content)
        self.assertIn("LEFT JOIN", content)
        self.assertIn("task_global_id = 14", content)
        self.assertNotIn("`battles`", content)


if __name__ == "__main__":
    unittest.main()
