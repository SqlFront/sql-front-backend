import unittest
from datetime import date, datetime, timedelta, timezone

from src.utils.achievement_rules import (
    SolvedTask,
    UserActivity,
    evaluate_rule,
    next_tier_fraction,
    rule_items,
    to_naive_utc,
)

BASE = datetime(2026, 11, 1, 12, 0, 0)


def at(minutes: int) -> datetime:
    return BASE + timedelta(minutes=minutes)


def solved(gid: int, mission: int, task: int, tags=(), minute: int = 0, query: str = "") -> SolvedTask:
    return SolvedTask(
        task_global_id=gid,
        mission_id=mission,
        task_id=task,
        tags=list(tags),
        solved_at=at(minute),
        query=query,
    )


class TestAchievementRules(unittest.TestCase):
    def test_solved_query_counts_any_join_in_user_solution(self):
        activity = UserActivity(solved=[
            solved(1, 1, 21, (), 1, "SELECT s.full_name FROM soldier s JOIN military_service ms ON ms.soldier_id = s.id"),
            solved(2, 2, 1, (), 2, "select * from soldier s\nleft join medal m on true"),
            solved(3, 0, 1, (), 3, "SELECT joined_at FROM soldier"),
            solved(4, 0, 2, (), 4, ""),
        ])
        result = evaluate_rule("solved_query", {"pattern": "join"}, 2, None, activity)
        self.assertEqual(result.current, 2)
        self.assertEqual(result.level, 1)
        self.assertEqual(result.level_dates[1], at(2))

    def test_solved_query_ignores_join_in_comments_and_strings(self):
        activity = UserActivity(solved=[
            solved(1, 0, 1, (), 1, "SELECT * FROM soldier -- join"),
            solved(2, 0, 2, (), 2, "SELECT * FROM soldier /* JOIN medal */"),
            solved(3, 0, 3, (), 3, "SELECT 'join' AS word FROM soldier"),
            solved(4, 0, 4, (), 4, "SELECT 'it''s -- fine' FROM soldier s JOIN medal m ON true"),
        ])
        result = evaluate_rule("solved_query", {"pattern": "join"}, 1, None, activity)
        self.assertEqual(result.current, 1)
        self.assertEqual(result.level_dates[1], at(4))

    def test_solved_query_falls_back_to_tag_when_query_is_missing(self):
        activity = UserActivity(solved=[
            solved(1, 1, 4, ["join"], 1, ""),
            solved(2, 1, 5, [], 2, ""),
            solved(3, 1, 6, ["join"], 3, "SELECT * FROM soldier"),
        ])
        params = {"pattern": "join", "fallback_tag": "join"}
        result = evaluate_rule("solved_query", params, 1, None, activity)
        self.assertEqual(result.current, 1)
        self.assertEqual(result.level_dates[1], at(1))

    def test_solved_tag_counts_only_tagged_tasks(self):
        activity = UserActivity(solved=[
            solved(1, 0, 1, ["easy"], 1),
            solved(2, 0, 2, ["easy", "supply"], 2),
            solved(3, 1, 1, ["medium"], 3),
        ])
        result = evaluate_rule("solved_tag", {"tag": "easy"}, 2, None, activity)
        self.assertEqual(result.level, 1)
        self.assertEqual(result.level_dates[1], at(2))

    def test_required_not_reached_gives_progress_only(self):
        activity = UserActivity(solved=[solved(1, 2, 1, ["hard"], 1)])
        result = evaluate_rule("solved_tag", {"tag": "hard"}, 10, None, activity)
        self.assertEqual(result.level, 0)
        self.assertEqual(result.current, 1)
        self.assertEqual(result.required, 10)

    def test_solved_missions_requires_every_task(self):
        activity = UserActivity(
            solved=[solved(i, 3, i, [], i) for i in range(1, 4)],
            mission_task_counts={3: 3, 4: 1},
        )
        self.assertEqual(evaluate_rule("solved_missions", {"missions": [3, 4]}, None, None, activity).level, 0)
        activity.solved.append(solved(10, 4, 1, [], 10))
        result = evaluate_rule("solved_missions", {"missions": [3, 4]}, None, None, activity)
        self.assertEqual(result.level, 1)
        self.assertEqual(result.level_dates[1], at(10))

    def test_first_try_ignores_excluded_missions_and_failed_attempts(self):
        activity = UserActivity(
            solved=[solved(1, 0, 1, [], 1), solved(2, 1, 1, [], 2), solved(3, 1, 2, [], 3), solved(4, 1, 3, [], 4)],
            submissions={
                1: [(at(1), True)],
                2: [(at(2), True)],
                3: [(at(2), False), (at(3), True)],
            },
        )
        items = rule_items("first_try", {"exclude_missions": [0]}, activity)
        self.assertEqual(items, [at(2)])

    def test_persistence_needs_enough_failures_before_success(self):
        attempts = [(at(i), False) for i in range(7)] + [(at(8), True)]
        activity = UserActivity(solved=[solved(5, 1, 5, [], 8)], submissions={5: attempts})
        self.assertEqual(evaluate_rule("persistence", {"failures": 7}, 1, None, activity).level, 1)
        activity.submissions[5] = attempts[1:]
        self.assertEqual(evaluate_rule("persistence", {"failures": 7}, 1, None, activity).level, 0)

    def test_no_clue_skips_tasks_with_purchased_clues(self):
        activity = UserActivity(solved=[solved(1, 0, 1, [], 1), solved(2, 0, 2, [], 2)], clue_tasks={2})
        self.assertEqual(rule_items("no_clue", {}, activity), [at(1)])

    def test_tiers_give_levels_and_dates(self):
        activity = UserActivity(event_keys={"theory_doc_opened": {f"t{i}": at(i) for i in range(1, 8)}})
        result = evaluate_rule("event_keys", {"event": "theory_doc_opened"}, None, [5, 15, 40], activity)
        self.assertEqual(result.level, 1)
        self.assertEqual(result.level_dates, {1: at(5)})
        self.assertEqual(next_tier_fraction(result.current, result.tiers), 0.2)
        self.assertIsNone(next_tier_fraction(40, [5, 15, 40]))

    def test_quest_scenes_and_combined_rule(self):
        scenes = ["chapter_5_1_10_6", "chapter_5_1_20_end", "chapter_5_2_end"]
        activity = UserActivity(quest_scenes={("hope", "chapter_5_2_end"): at(30)})
        self.assertEqual(evaluate_rule("quest_scenes", {"quest_id": "hope", "scenes": scenes}, 3, None, activity).level, 0)
        self.assertEqual(evaluate_rule("quest_scenes", {"quest_id": "hope", "scenes": ["chapter_5_2_end"]}, 1, None, activity).level, 1)
        combo = {"task": [4, 6], "quest_id": "hope", "scenes": scenes}
        self.assertEqual(evaluate_rule("task_and_quest", combo, 1, None, activity).level, 0)
        activity.solved.append(solved(80, 4, 6, [], 40))
        result = evaluate_rule("task_and_quest", combo, 1, None, activity)
        self.assertEqual(result.level_dates[1], at(40))

    def test_aware_and_naive_datetimes_are_comparable(self):
        aware = datetime(2026, 11, 1, 15, 0, tzinfo=timezone(timedelta(hours=3)))
        activity = UserActivity(
            solved=[solved(1, 4, 6, [], 0)],
            quest_scenes={("hope", "chapter_5_2_end"): aware},
        )
        combo = {"task": [4, 6], "quest_id": "hope", "scenes": ["chapter_5_2_end"]}
        result = evaluate_rule("task_and_quest", combo, 1, None, activity)
        self.assertEqual(result.level_dates[1], datetime(2026, 11, 1, 12, 0))

    def test_plain_dates_are_converted_to_midnight(self):
        self.assertEqual(to_naive_utc(date(2026, 11, 14)), datetime(2026, 11, 14, 0, 0))
        activity = UserActivity(solved=[
            SolvedTask(task_global_id=1, mission_id=0, task_id=1, tags=["easy"], solved_at=to_naive_utc(date(2026, 11, 14))),
        ])
        self.assertEqual(evaluate_rule("solved_tag", {"tag": "easy"}, 1, None, activity).level, 1)


if __name__ == "__main__":
    unittest.main()
