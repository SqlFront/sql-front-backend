import logging
from datetime import datetime
from typing import Any, Dict, List, Optional

from sqlalchemy import func, select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncSession

from src.models.achievement import Achievement, UsersAchievements
from src.models.clue import PurchasedClue
from src.models.quest import QuestTaskSolved
from src.models.task import Task, TaskSolved
from src.models.user_event import UserEvent
from src.utils.achievement_rules import (
    RuleResult,
    SolvedTask,
    UserActivity,
    evaluate_rule,
    next_tier_fraction,
    to_naive_utc,
)

CATEGORY_ORDER = [
    "Путь по курсу",
    "Мастерство",
    "История",
    "Квест «Надежда»",
    "Засекречено",
]

TRACKED_EVENTS = ("history_source_opened", "theory_doc_opened")

TIER_REASONS = {
    "no_clue": "Решено {count} задач без подсказок",
    "first_try": "Решено {count} задач с первой попытки",
    "event_keys": "Открыто {count} ссылок на документацию",
}

EPOCH = datetime(1970, 1, 1)

logger = logging.getLogger("achievements")


def _iso(value: Optional[datetime]) -> Optional[str]:
    return value.isoformat() if value else None


class AchievementRepository:
    def __init__(self, session: AsyncSession):
        self.session = session

    async def _rows_or_empty(self, statement, source: str) -> list:
        try:
            async with self.session.begin_nested():
                result = await self.session.execute(statement)
                return list(result.all())
        except SQLAlchemyError:
            logger.warning("Achievement data source %s is unavailable", source, exc_info=True)
            return []

    async def load_activity(self, user_id: int) -> UserActivity:
        activity = UserActivity()

        solved_rows = await self.session.execute(
            select(
                TaskSolved.task_global_id,
                TaskSolved.solved_at,
                TaskSolved.updated_at,
                Task.mission_id,
                Task.task_id,
                Task.tags,
                TaskSolved.user_query,
            )
            .join(Task, Task.task_global_id == TaskSolved.task_global_id)
            .where(TaskSolved.user_id == user_id)
        )
        for row in solved_rows.all():
            activity.solved.append(
                SolvedTask(
                    task_global_id=row.task_global_id,
                    mission_id=row.mission_id,
                    task_id=row.task_id,
                    tags=row.tags or [],
                    solved_at=to_naive_utc(row.solved_at or row.updated_at) or EPOCH,
                    query=row.user_query or "",
                )
            )

        submission_rows = await self._rows_or_empty(
            select(UserEvent.timestamp, UserEvent.task_id, UserEvent.payload)
            .where(
                (UserEvent.user_id == user_id)
                & (UserEvent.event_type == "task_submitted")
            )
            .order_by(UserEvent.timestamp),
            "user_events",
        )
        for row in submission_rows:
            if row.task_id is None:
                continue
            payload = row.payload or {}
            activity.submissions.setdefault(row.task_id, []).append(
                (to_naive_utc(row.timestamp), bool(payload.get("is_correct")))
            )

        clue_rows = await self.session.execute(
            select(PurchasedClue.task_global_id).where(PurchasedClue.user_id == user_id)
        )
        activity.clue_tasks = {row.task_global_id for row in clue_rows.all()}

        event_rows = await self._rows_or_empty(
            select(UserEvent.timestamp, UserEvent.event_type, UserEvent.payload)
            .where(
                (UserEvent.user_id == user_id)
                & (UserEvent.event_type.in_(TRACKED_EVENTS))
            )
            .order_by(UserEvent.timestamp),
            "user_events",
        )
        for row in event_rows:
            key = str((row.payload or {}).get("key") or "")
            if not key:
                continue
            keys = activity.event_keys.setdefault(row.event_type, {})
            keys.setdefault(key, to_naive_utc(row.timestamp))

        quest_rows = await self.session.execute(
            select(
                QuestTaskSolved.quest_id,
                QuestTaskSolved.scene_id,
                QuestTaskSolved.created_at,
            ).where(QuestTaskSolved.user_id == user_id)
        )
        for row in quest_rows.all():
            key = (row.quest_id, row.scene_id)
            moment = to_naive_utc(row.created_at) or EPOCH
            if key not in activity.quest_scenes or moment < activity.quest_scenes[key]:
                activity.quest_scenes[key] = moment

        count_rows = await self.session.execute(
            select(Task.mission_id, func.count(Task.task_global_id)).group_by(Task.mission_id)
        )
        activity.mission_task_counts = {mission: count for mission, count in count_rows.all()}

        return activity

    async def _visible_achievements(self) -> List[Achievement]:
        result = await self.session.execute(
            select(Achievement)
            .where(Achievement.is_hidden.is_(False))
            .order_by(Achievement.achievement_id)
        )
        return list(result.scalars().all())

    async def _user_rows(self, user_id: int) -> Dict[int, UsersAchievements]:
        result = await self.session.execute(
            select(UsersAchievements).where(UsersAchievements.user_id == user_id)
        )
        rows: Dict[int, UsersAchievements] = {}
        for row in result.scalars().all():
            rows.setdefault(row.achievement_id, row)
        return rows

    @staticmethod
    def _evaluate(achievement: Achievement, activity: UserActivity) -> RuleResult:
        return evaluate_rule(
            achievement.rule_type,
            achievement.rule_params or {},
            achievement.required_count,
            achievement.tiers,
            activity,
        )

    @staticmethod
    def _award_reason(achievement: Achievement, level: int) -> Optional[str]:
        tiers = sorted(int(value) for value in (achievement.tiers or []))
        template = TIER_REASONS.get(achievement.rule_type or "")
        if tiers and template and 0 < level <= len(tiers):
            return template.format(count=tiers[level - 1])
        return achievement.description

    @classmethod
    def _award_payload(cls, achievement: Achievement, level: int) -> Dict[str, Any]:
        return {
            "achievement_id": achievement.achievement_id,
            "name": achievement.name,
            "description": achievement.description,
            "level": level if achievement.tiers else None,
            "max_level": len(achievement.tiers) if achievement.tiers else None,
            "reason": cls._award_reason(achievement, level),
        }

    async def evaluate(self, user_id: int) -> List[Dict[str, Any]]:
        awarded, _, _, _ = await self._evaluate_all(user_id)
        return awarded

    async def _evaluate_all(self, user_id: int):
        activity = await self.load_activity(user_id)
        achievements = await self._visible_achievements()
        rows = await self._user_rows(user_id)
        results: Dict[int, RuleResult] = {}
        awarded: List[Dict[str, Any]] = []

        for achievement in achievements:
            if not achievement.rule_type:
                continue
            result = self._evaluate(achievement, activity)
            results[achievement.achievement_id] = result
            if result.level == 0:
                continue

            dates = {str(level): moment.isoformat() for level, moment in result.level_dates.items()}
            row = rows.get(achievement.achievement_id)

            if row is None:
                row = UsersAchievements(
                    user_id=user_id,
                    achievement_id=achievement.achievement_id,
                    awarded_at=result.level_dates.get(1),
                    level=result.level,
                    level_dates=dates,
                )
                self.session.add(row)
                rows[achievement.achievement_id] = row
                awarded.append(self._award_payload(achievement, result.level))
                continue

            stored_level = row.level or 1
            merged_dates = dict(dates)
            merged_dates.update(row.level_dates or {})
            if result.level > stored_level:
                row.level = result.level
                awarded.append(self._award_payload(achievement, result.level))
            if merged_dates != (row.level_dates or {}):
                row.level_dates = merged_dates
            if row.awarded_at is None and 1 in result.level_dates:
                row.awarded_at = result.level_dates[1]

        await self.session.commit()
        return awarded, activity, achievements, (rows, results)

    async def get_catalog(self, user_id: int) -> Dict[str, Any]:
        _, _, achievements, (rows, results) = await self._evaluate_all(user_id)

        grouped: Dict[str, List[Dict[str, Any]]] = {}
        earned_total = 0

        for achievement in achievements:
            row = rows.get(achievement.achievement_id)
            result = results.get(achievement.achievement_id)
            is_earned = row is not None
            earned_total += int(is_earned)
            is_hidden_secret = achievement.is_secret and not is_earned

            progress = None
            tier = None
            if achievement.tiers and result is not None:
                thresholds = result.tiers or []
                level = max(row.level or 1, result.level) if row else result.level
                stored_dates = (row.level_dates or {}) if row else {}
                tier = {
                    "level": level,
                    "max_level": len(thresholds),
                    "next_fraction": next_tier_fraction(result.current, thresholds),
                    "dates": [stored_dates.get(str(index + 1)) for index in range(len(thresholds))],
                }
            elif (
                not is_hidden_secret
                and result is not None
                and result.required
                and result.required > 1
            ):
                progress = {
                    "current": min(result.current, result.required),
                    "required": result.required,
                }

            grouped.setdefault(achievement.category_name, []).append(
                {
                    "achievement_id": achievement.achievement_id,
                    "category": achievement.category_name,
                    "name": None if is_hidden_secret else achievement.name,
                    "description": None if is_hidden_secret else achievement.description,
                    "historical_info": None if is_hidden_secret else achievement.historical_info,
                    "hint": achievement.hint if achievement.is_secret else None,
                    "is_secret": achievement.is_secret,
                    "is_earned": is_earned,
                    "awarded_at": _iso(row.awarded_at) if row else None,
                    "progress": progress,
                    "tier": tier,
                }
            )

        order = CATEGORY_ORDER + [name for name in grouped if name not in CATEGORY_ORDER]
        categories = [
            {"name": name, "achievements": grouped[name]}
            for name in order
            if name in grouped
        ]

        return {
            "categories": categories,
            "earned": earned_total,
            "total": len(achievements),
        }
