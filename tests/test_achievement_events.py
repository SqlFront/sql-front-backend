import unittest
from datetime import datetime
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock, patch

from fastapi import HTTPException

from src.api.achievement import log_achievement_event
from src.repositories.achievement import AchievementRepository
from src.schemas.achievement import AchievementEventRequest
from src.utils.achievement_keys import HISTORY_SOURCE_KEYS, THEORY_DOC_KEYS, is_known_event_key
from src.utils.achievement_rules import RuleResult

FIRST_DAY = datetime(2026, 12, 1, 10, 0, 0)
SECOND_DAY = datetime(2026, 12, 2, 10, 0, 0)


def event_repo(has_event: bool = False, awarded=None):
    repo = MagicMock()
    repo.session = AsyncMock()
    repo.has_event = AsyncMock(return_value=has_event)
    repo.evaluate = AsyncMock(return_value=awarded or [])
    return repo


def achievement(achievement_id: int, tiers=None, rule_type: str = "solved_count", is_secret: bool = False):
    return SimpleNamespace(
        achievement_id=achievement_id,
        category_name="Мастерство",
        name=f"Награда {achievement_id}",
        description=f"Условие {achievement_id}",
        historical_info=None,
        hint=None,
        is_secret=is_secret,
        tiers=tiers,
        rule_type=rule_type,
    )


def rule_result(level: int, dates, tiers=None, current: int = 1, required=1):
    return RuleResult(level=level, current=current, required=required, tiers=tiers, level_dates=dates)


class TestAchievementEventKeys(unittest.TestCase):
    def test_every_history_note_is_known_for_keeper_of_memory(self):
        self.assertEqual(len(HISTORY_SOURCE_KEYS), 11)
        self.assertEqual(len(THEORY_DOC_KEYS), 73)

    def test_keys_are_checked_per_event_type(self):
        self.assertTrue(is_known_event_key("theory_doc_opened", "join"))
        self.assertTrue(is_known_event_key("history_source_opened", "Курская битва"))
        self.assertFalse(is_known_event_key("history_source_opened", "fake_1"))
        self.assertFalse(is_known_event_key("theory_doc_opened", "Курская битва"))
        self.assertFalse(is_known_event_key("task_submitted", "join"))


class TestAchievementEventEndpoint(unittest.IsolatedAsyncioTestCase):
    @patch("src.api.achievement.log_user_event", new_callable=AsyncMock)
    async def test_unknown_key_is_rejected(self, mock_log):
        repo = event_repo()
        request = AchievementEventRequest(event_type="history_source_opened", key="fake_1")

        with self.assertRaises(HTTPException) as ctx:
            await log_achievement_event(request, SimpleNamespace(user_id=1), repo)

        self.assertEqual(ctx.exception.status_code, 400)
        repo.has_event.assert_not_awaited()
        mock_log.assert_not_awaited()
        repo.evaluate.assert_not_awaited()

    @patch("src.api.achievement.log_user_event", new_callable=AsyncMock)
    async def test_repeated_key_is_not_logged_again(self, mock_log):
        repo = event_repo(has_event=True)
        request = AchievementEventRequest(event_type="theory_doc_opened", key="join")

        result = await log_achievement_event(request, SimpleNamespace(user_id=1), repo)

        self.assertEqual(result, {"awarded_achievements": []})
        repo.has_event.assert_awaited_once_with(1, "theory_doc_opened", "join")
        mock_log.assert_not_awaited()
        repo.evaluate.assert_not_awaited()

    @patch("src.api.achievement.log_user_event", new_callable=AsyncMock)
    async def test_new_key_is_logged_and_evaluated(self, mock_log):
        award = {"achievement_id": 17, "name": "Хранитель памяти"}
        repo = event_repo(awarded=[award])
        request = AchievementEventRequest(event_type="history_source_opened", key="Курская битва")

        result = await log_achievement_event(request, SimpleNamespace(user_id=1), repo)

        self.assertEqual(result, {"awarded_achievements": [award]})
        mock_log.assert_awaited_once_with(
            session=repo.session,
            user_id=1,
            event_type="history_source_opened",
            payload={"key": "Курская битва"},
        )
        repo.evaluate.assert_awaited_once_with(1)


class TestAchievementAwarding(unittest.IsolatedAsyncioTestCase):
    def make_repo(self, achievements, rows, results, saved_level=None):
        repo = AchievementRepository(AsyncMock())
        repo._compute = AsyncMock(return_value=(achievements, rows, results))
        repo._save_award = AsyncMock(return_value=saved_level)
        return repo

    async def test_new_award_is_reported(self):
        repo = self.make_repo([achievement(1)], {}, {1: rule_result(1, {1: FIRST_DAY})}, saved_level=1)

        awarded = await repo.evaluate(7)

        self.assertEqual([item["achievement_id"] for item in awarded], [1])
        repo._save_award.assert_awaited_once_with(7, 1, 1, FIRST_DAY, {"1": FIRST_DAY.isoformat()})
        repo.session.commit.assert_awaited_once()

    async def test_award_saved_by_parallel_request_is_not_reported_twice(self):
        repo = self.make_repo([achievement(1)], {}, {1: rule_result(1, {1: FIRST_DAY})}, saved_level=None)

        self.assertEqual(await repo.evaluate(7), [])

    async def test_level_up_is_reported_with_new_level(self):
        tiered = achievement(15, tiers=[5, 15, 40], rule_type="event_keys")
        row = SimpleNamespace(level=1, level_dates={"1": FIRST_DAY.isoformat()}, awarded_at=FIRST_DAY)
        result = rule_result(2, {1: FIRST_DAY, 2: SECOND_DAY}, tiers=[5, 15, 40], current=15, required=None)
        repo = self.make_repo([tiered], {15: row}, {15: result}, saved_level=2)

        awarded = await repo.evaluate(7)

        self.assertEqual(len(awarded), 1)
        self.assertEqual(awarded[0]["level"], 2)
        self.assertEqual(awarded[0]["max_level"], 3)
        self.assertEqual(awarded[0]["reason"], "Открыто 15 ссылок на документацию")

    async def test_unchanged_award_is_not_written(self):
        row = SimpleNamespace(level=1, level_dates={"1": FIRST_DAY.isoformat()}, awarded_at=FIRST_DAY)
        repo = self.make_repo([achievement(1)], {1: row}, {1: rule_result(1, {1: FIRST_DAY})})

        self.assertEqual(await repo.evaluate(7), [])
        repo._save_award.assert_not_awaited()

    async def test_catalog_only_reads_and_shows_computed_awards(self):
        repo = self.make_repo([achievement(1), achievement(2, is_secret=True)], {}, {
            1: rule_result(1, {1: FIRST_DAY}),
            2: rule_result(0, {}, current=0, required=1),
        })

        catalog = await repo.get_catalog(7)

        items = {item["achievement_id"]: item for item in catalog["categories"][0]["achievements"]}
        self.assertTrue(items[1]["is_earned"])
        self.assertEqual(items[1]["awarded_at"], FIRST_DAY.isoformat())
        self.assertFalse(items[2]["is_earned"])
        self.assertIsNone(items[2]["name"])
        self.assertEqual(catalog["earned"], 1)
        repo._save_award.assert_not_awaited()
        repo.session.commit.assert_not_awaited()
        repo.session.execute.assert_not_awaited()


if __name__ == "__main__":
    unittest.main()
