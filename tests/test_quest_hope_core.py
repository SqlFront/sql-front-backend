import importlib.util
import json
import re
import unittest
from datetime import datetime, timezone
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock

from src.repositories.quest import QuestRepository
from src.schemas.quest import QuestItem, QuestSubmitResponse

BACKEND_ROOT = Path(__file__).resolve().parent.parent
BACKUP_SQL = BACKEND_ROOT / "backups" / "quest_db.sql"
MIGRATION_002 = BACKEND_ROOT / "migrations" / "quest_db" / "002_qa_quest_hope_data_hygiene.sql"
HOPE_JSON = BACKEND_ROOT / "content" / "quests" / "hope.json"
REFUND_SCRIPT = BACKEND_ROOT / "scripts" / "refund_quest_t4_penalties.py"


def _parse_inserts(sql_text: str, table: str) -> list[list]:
    rows = []
    pat = re.compile(rf"INSERT INTO public\.{table} VALUES\((.*?)\);", re.S)
    for m in pat.finditer(sql_text):
        raw = m.group(1)
        vals = []
        i = 0
        while i < len(raw):
            if raw[i] in " \t\n":
                i += 1
                continue
            if raw[i] == "'":
                i += 1
                buf = []
                while i < len(raw):
                    if raw[i] == "'" and i + 1 < len(raw) and raw[i + 1] == "'":
                        buf.append("'")
                        i += 2
                    elif raw[i] == "'":
                        i += 1
                        break
                    else:
                        buf.append(raw[i])
                        i += 1
                vals.append("".join(buf))
            else:
                j = raw.find(",", i)
                if j == -1:
                    j = len(raw)
                tok = raw[i:j].strip()
                vals.append(int(tok) if tok.lstrip("-").isdigit() else tok)
                i = j
            if i < len(raw) and raw[i] == ",":
                i += 1
        rows.append(vals)
    return rows


def _load_backup_tables():
    text = BACKUP_SQL.read_text(encoding="utf-8")
    map_rows = _parse_inserts(text, "map")
    sens_rows = _parse_inserts(text, "is_sensitive")
    crit_rows = _parse_inserts(text, "critical_objects")
    return text, map_rows, sens_rows, crit_rows


class TestQuestHopeDataHygiene(unittest.TestCase):
    def test_migration_002_exists_and_is_idempotent(self):
        self.assertTrue(MIGRATION_002.exists(), "002_qa_quest_hope_data_hygiene.sql is missing")
        sql = MIGRATION_002.read_text(encoding="utf-8")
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
            self.assertNotIn(forbidden, sql)
        # is_sensitive has no UNIQUE/PK constraint, so ON CONFLICT would fail in PostgreSQL
        self.assertNotIn("ON CONFLICT", sql.upper())
        self.assertIn("WHERE NOT EXISTS", sql.upper())
        self.assertIn("COMMENT ON TABLE public.is_sensitive", sql)

    def test_q19_is_sensitive_has_100_rows(self):
        sql_text, map_rows, sens_rows, _ = _load_backup_tables()
        self.assertEqual(len(map_rows), 100)
        self.assertEqual(len(sens_rows), 100)
        sens_ids = [r[0] for r in sens_rows]
        self.assertEqual(len(set(sens_ids)), 100)
        self.assertEqual(set(sens_ids), set(range(1, 101)))
        self.assertIn("COMMENT ON TABLE public.is_sensitive", sql_text)

    def test_q02_top_5_has_no_boundary_tie(self):
        _, map_rows, sens_rows, _ = _load_backup_tables()
        ranked = sorted(sens_rows, key=lambda r: (-r[1], r[0]))
        self.assertEqual(ranked[:5], [[1, 50], [2, 50], [3, 48], [4, 47], [27, 46]])
        self.assertLess(ranked[5][1], 46)
        # Old tie objects must be strictly below 46
        sens_by_id = {r[0]: r[1] for r in sens_rows}
        for oid in (29, 34, 38, 39, 40, 41, 42, 44, 45, 54):
            self.assertLess(sens_by_id[oid], 46, f"id={oid} still tied at >= 46")
            self.assertGreaterEqual(sens_by_id[oid], 41, f"id={oid} outside 41..45")
        # Military objects newly added/reclassified must stay in 15..42 (< 46)
        for oid in (30, 66, 68, 69, 70, 76, 77, 78, 79, 96, 98):
            self.assertGreaterEqual(sens_by_id[oid], 15, f"military id={oid} too low")
            self.assertLessEqual(sens_by_id[oid], 42, f"military id={oid} too high")
        # Civilian objects 67..100 must stay in 1..12
        map_status = {r[0]: r[4] for r in map_rows}
        for oid in range(66, 101):
            if map_status[oid] == "civilian":
                self.assertGreaterEqual(sens_by_id[oid], 1, f"civilian id={oid} too low")
                self.assertLessEqual(sens_by_id[oid], 12, f"civilian id={oid} too high")

    def test_q07_no_anachronisms_in_map_or_critical_objects(self):
        _, map_rows, _, crit_rows = _load_backup_tables()
        forbidden = [
            "Ракетная шахта",
            "Пусковая установка",
            "Супермаркет",
            "Гольф-клуб",
            "Парк Победы",
            "Торговый центр",
        ]
        all_names = " ".join(r[1] for r in map_rows)
        all_crits = " ".join(r[1] for r in crit_rows)
        for term in forbidden:
            self.assertNotIn(term, all_names)
            self.assertNotIn(term, all_crits)

    def test_q08_all_critical_objects_match_map_name_prefix(self):
        _, map_rows, _, crit_rows = _load_backup_tables()
        crit_by_id = {r[0]: r[1] for r in crit_rows}
        self.assertEqual(len(crit_rows), 100)
        for mid, name, *_ in map_rows:
            self.assertTrue(
                crit_by_id[mid].startswith(name),
                f"id={mid}: critical_objects={crit_by_id[mid]!r} does not start with {name!r}",
            )
        self.assertTrue(crit_by_id[3].startswith("Арсенал №1:"))

    def test_q17_no_latin_homoglyphs_unique_belarus_coords_and_distinct_names(self):
        _, map_rows, _, _ = _load_backup_tables()
        for mid, name, _, coord, _ in map_rows:
            self.assertIsNone(
                re.search(r"[A-Za-z]", name),
                f"id={mid} has Latin letter in name: {name!r}",
            )
            self.assertRegex(
                coord,
                r"^53\.\d{3} N 30\.\d{3} E$",
                f"id={mid} has non-shifted coordinates: {coord!r}",
            )
        coords = [r[3] for r in map_rows]
        self.assertEqual(len(set(coords)), 100)
        by_id = {r[0]: r for r in map_rows}
        self.assertEqual(by_id[15][1], "Товарная ж/д станция")
        self.assertEqual(by_id[57][1], "База ГСМ бронетехники")
        self.assertEqual(by_id[59][1], "Узел шифрованной связи")
        self.assertEqual(by_id[77][1], "Склад боеприпасов №2")

    def test_q18_status_consistency(self):
        _, map_rows, _, crit_rows = _load_backup_tables()
        by_id = {r[0]: r for r in map_rows}
        crit_by_id = {r[0]: r[1] for r in crit_rows}
        for mid in (30, 66, 68, 69, 70, 76, 96, 98):
            self.assertEqual(by_id[mid][4], "military", f"id={mid} should be military")
        for mid in (35, 36, 86):
            self.assertEqual(by_id[mid][4], "civilian", f"id={mid} should remain civilian")
            self.assertIn("реквизируется", crit_by_id[mid])
        self.assertIn("военный склад", crit_by_id[98])


class TestQuestHopeContent(unittest.TestCase):
    def setUp(self):
        self.quest = json.loads(HOPE_JSON.read_text(encoding="utf-8"))
        self.scenes = self.quest["scenes"]

    def test_q03_q06_q09_q10_q14_copy_and_historical_fixes(self):
        self.assertIn("«Надежда»", self.quest["description"])
        self.assertNotIn("'Надежда'", self.quest["description"])

        c1 = self.scenes["chapter_1"]
        self.assertNotIn("базы данных map", c1["task"])
        self.assertIn("таблицы map", c1["task"])

        c2 = self.scenes["chapter_2"]
        self.assertNotIn("диверсию.На", c2["legend"])
        self.assertIn("диверсию. На", c2["legend"])
        self.assertIn("map.id = is_sensitive.id", c2["task"])
        self.assertIn("ORDER BY", c2["task"])
        self.assertIn("по убыванию is_sensitive.importance", c2["task"])
        self.assertIn("по возрастанию map.id", c2["task"])

        c3 = self.scenes["chapter_3"]
        self.assertNotIn("Две наиболее подходящих варианта", c3["legend"])
        self.assertNotIn("по производству новейших танков Тигр", c3["legend"])
        self.assertIn("танкоремонтный завод", c3["legend"])

        c4 = self.scenes["chapter_4"]
        self.assertNotIn("танковый мост", c4["task"])
        self.assertIn("железнодорожный мост", c4["task"])
        self.assertIn("менее рискованный и более быстрый", c4["task"])
        self.assertNotIn("остается за главным - Семеном", c4["legend"])

        end_20 = self.scenes["chapter_5_1_20_end"]
        self.assertNotIn("заводов Германии по производству новейших танков", end_20["legend"])
        self.assertIn("танкоремонтных заводов", end_20["legend"])

        # LegendBlock splits strictly on ". " — verify no missing space in L1-L4
        for sid in ("chapter_1", "chapter_2", "chapter_3", "chapter_4"):
            self.assertIsNone(
                re.search(r"[а-яА-ЯёЁ]\.[А-ЯЁ]", self.scenes[sid]["legend"]),
                f"{sid}.legend has missing space after period",
            )

    def test_q04_all_task_scenes_have_clue(self):
        for sid, scene in self.scenes.items():
            if scene.get("task"):
                self.assertTrue(scene.get("has_clue"), f"{sid} has_clue must be True")
                clue = scene.get("clue")
                self.assertIsInstance(clue, str, f"{sid} missing clue")
                self.assertGreater(len(clue.strip()), 15, f"{sid} clue too short")

    def test_expected_results_match_backup_quest_db(self):
        _, map_rows, sens_rows, crit_rows = _load_backup_tables()
        map_by_id = {r[0]: r for r in map_rows}
        crit_by_id = {r[0]: r[1] for r in crit_rows}

        # T1: military rows ordered by id
        expected_t1 = [
            [r[0], r[1], r[2], r[3]]
            for r in sorted(map_rows, key=lambda x: x[0])
            if r[4] == "military"
        ]
        t1 = self.scenes["chapter_1"]["expected_result"]
        self.assertEqual(t1["row_count"], len(expected_t1))
        self.assertEqual(t1["data"], expected_t1)

        # T2: top 5 with order_required: true
        top5 = sorted(sens_rows, key=lambda r: (-r[1], r[0]))[:5]
        expected_t2 = [
            [mid, map_by_id[mid][1], map_by_id[mid][2], map_by_id[mid][3], imp]
            for mid, imp in top5
        ]
        t2 = self.scenes["chapter_2"]["expected_result"]
        self.assertTrue(t2.get("order_required"), "chapter_2 must set order_required=true")
        self.assertEqual(t2["row_count"], 5)
        self.assertEqual(t2["data"], expected_t2)

        # T3: id in (1, 2) unchanged
        t3 = self.scenes["chapter_3"]["expected_result"]
        expected_t3 = [
            [1, map_by_id[1][1], crit_by_id[1]],
            [2, map_by_id[2][1], crit_by_id[2]],
        ]
        self.assertEqual(t3["data"], expected_t3)


class TestQuestRepositoryAndSchemas(unittest.IsolatedAsyncioTestCase):
    def test_repository_has_no_duplicate_method_defs(self):
        src = (BACKEND_ROOT / "src" / "repositories" / "quest.py").read_text(encoding="utf-8")
        self.assertEqual(len(re.findall(r"async def get_user_current_scene\(", src)), 1)
        self.assertEqual(len(re.findall(r"async def submit_answer\(", src)), 1)

    async def test_get_user_quests_progress_and_solved_counts(self):
        session = MagicMock()
        p1 = SimpleNamespace(quest_id="hope", current_scene_id="chapter_2", completed_at=None)
        res_prog = MagicMock()
        res_prog.scalars.return_value.all.return_value = [p1]
        res_counts = MagicMock()
        res_counts.all.return_value = [("hope", 3)]
        session.execute = AsyncMock(side_effect=[res_prog, res_counts])

        repo = QuestRepository(session)
        progress = await repo.get_user_quests_progress(42)
        counts = await repo.get_solved_counts_by_quest(42)

        self.assertEqual(progress, {"hope": p1})
        self.assertEqual(counts, {"hope": 3})

    def test_schemas_preserve_pr12_and_add_change8_fields(self):
        resp = QuestSubmitResponse(
            is_correct=False,
            points={"earned": 0, "penalty": 10},
            is_quest_completed=False,
            awarded_achievements=[],
            hint="Неверное число строк",
            message="Проверьте WHERE",
            execution_result={"columns": ["id"], "data": [[1]], "row_count": 1},
            current_points=90,
        )
        self.assertEqual(resp.hint, "Неверное число строк")
        self.assertEqual(resp.current_points, 90)
        self.assertEqual(resp.awarded_achievements, [])

        item = QuestItem(
            id="hope",
            title="Надежда",
            description="...",
            is_completed=False,
            is_started=True,
            current_scene_id="chapter_2",
            completed_scenes=1,
            total_scenes=15,
            percent_completed=7,
        )
        self.assertTrue(item.is_started)
        self.assertEqual(item.percent_completed, 7)


class TestRefundQuestT4PenaltiesScript(unittest.IsolatedAsyncioTestCase):
    def _load_script_module(self):
        self.assertTrue(REFUND_SCRIPT.exists(), "refund_quest_t4_penalties.py is missing")
        spec = importlib.util.spec_from_file_location("refund_quest_t4_penalties", REFUND_SCRIPT)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        return mod

    def test_script_does_not_use_qa_score_refunds(self):
        mod = self._load_script_module()
        src = REFUND_SCRIPT.read_text(encoding="utf-8")
        self.assertNotIn("qa_score_refunds", src)
        self.assertTrue(hasattr(mod, "build_refund_plan"))
        self.assertTrue(hasattr(mod, "apply_refunds"))

    def test_build_refund_plan_filters_and_is_idempotent(self):
        mod = self._load_script_module()
        cutoff = datetime(2026, 12, 6, 12, 0, 0, tzinfo=timezone.utc)
        events = [
            {"id": 1, "user_id": 10, "event_type": "quest_task_failed", "timestamp": datetime(2026, 12, 1, 10, 0, tzinfo=timezone.utc), "payload": {"quest_id": "hope", "scene_id": "chapter_4"}},
            {"id": 2, "user_id": 10, "event_type": "quest_task_failed", "timestamp": datetime(2026, 12, 2, 10, 0, tzinfo=timezone.utc), "payload": {"quest_id": "hope", "scene_id": "chapter_4"}},
            {"id": 3, "user_id": 10, "event_type": "quest_task_failed", "timestamp": datetime(2026, 12, 5, 10, 0, tzinfo=timezone.utc), "payload": {"quest_id": "hope", "scene_id": "chapter_2"}},
            {"id": 4, "user_id": 20, "event_type": "quest_task_failed", "timestamp": datetime(2026, 12, 7, 10, 0, tzinfo=timezone.utc), "payload": {"quest_id": "hope", "scene_id": "chapter_4"}},
            {"id": 5, "user_id": 30, "event_type": "quest_task_failed", "timestamp": datetime(2026, 12, 3, 10, 0, tzinfo=timezone.utc), "payload": {"quest_id": "hope", "scene_id": "chapter_4"}},
        ]
        # User 30 already refunded
        already_refunded = {30}
        plan = mod.build_refund_plan(events, before_ts=cutoff, refunded_user_ids=already_refunded)
        self.assertEqual(len(plan), 1)
        self.assertEqual(plan[0]["user_id"], 10)
        self.assertEqual(plan[0]["failed_count"], 2)
        self.assertEqual(plan[0]["refund_points"], 20)
        self.assertEqual(plan[0]["source_event_ids"], [1, 2])

    async def test_apply_refunds_dry_run_and_apply_idempotent(self):
        mod = self._load_script_module()
        cutoff = datetime(2026, 12, 6, 12, 0, 0, tzinfo=timezone.utc)
        plan = [{"user_id": 10, "failed_count": 2, "refund_points": 20, "source_event_ids": [1, 2]}]

        # Dry run executes no writes
        conn_dry = MagicMock()
        conn_dry.execute = AsyncMock()
        res_dry = await mod.apply_refunds(conn_dry, plan, before_ts=cutoff, dry_run=True)
        self.assertEqual(res_dry["refunded_users"], 0)
        self.assertEqual(res_dry["total_points"], 0)
        conn_dry.execute.assert_not_awaited()

        # Apply executes score update + marker insert inside transaction
        conn_apply = MagicMock()
        conn_apply.execute = AsyncMock()
        conn_apply.fetchval = AsyncMock(side_effect=[False, True])
        tx = MagicMock()
        tx.__aenter__ = AsyncMock(return_value=tx)
        tx.__aexit__ = AsyncMock(return_value=False)
        conn_apply.transaction = MagicMock(return_value=tx)

        res1 = await mod.apply_refunds(conn_apply, plan, before_ts=cutoff, dry_run=False)
        self.assertEqual(res1["refunded_users"], 1)
        self.assertEqual(res1["total_points"], 20)
        self.assertEqual(conn_apply.execute.await_count, 3)
        first_sql = conn_apply.execute.await_args_list[0].args[0]
        self.assertIn("FOR UPDATE", first_sql)

        # Second apply locks user row and skips because marker now exists (no UPDATE/INSERT)
        res2 = await mod.apply_refunds(conn_apply, plan, before_ts=cutoff, dry_run=False)
        self.assertEqual(res2["refunded_users"], 0)
        self.assertEqual(res2["total_points"], 0)
        self.assertEqual(conn_apply.execute.await_count, 4)
        for call in conn_apply.execute.await_args_list[3:]:
            self.assertNotIn("UPDATE users", call.args[0])
            self.assertNotIn("INSERT INTO user_events", call.args[0])


if __name__ == "__main__":
    unittest.main()
