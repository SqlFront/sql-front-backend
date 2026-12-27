from datetime import datetime
from pathlib import Path
from typing import Dict, Optional

from fastapi import HTTPException
from sqlalchemy import and_, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from src.models.quest import QuestTaskSolved, UserQuestProgress
from src.utils.quest_loader import QuestLoader


class QuestRepository:
    def __init__(self, session: AsyncSession):
        self.session = session

    async def _get_user_progress(
        self, user_id: int, quest_id: str
    ) -> Optional[UserQuestProgress]:
        """Внутренний метод получения прогресса"""
        result = await self.session.execute(
            select(UserQuestProgress).where(
                and_(
                    UserQuestProgress.user_id == user_id,
                    UserQuestProgress.quest_id == quest_id,
                )
            )
        )
        return result.scalars().first()

    async def start_quest(self, user_id: int, quest_id: str) -> UserQuestProgress:
        quest_data = QuestLoader.get_quest(quest_id)

        existing = await self._get_user_progress(user_id, quest_id)
        if existing:
            raise HTTPException(status_code=400, detail="Квест уже начат")

        progress = UserQuestProgress(
            user_id=user_id,
            quest_id=quest_id,
            current_scene_id=quest_data["start_scene_id"],
        )
        self.session.add(progress)
        await self.session.commit()
        return progress

    async def get_user_current_scene(self, user_id: int, quest_id: str) -> Dict:
        progress = await self._get_user_progress(user_id, quest_id)
        if not progress:
            raise HTTPException(status_code=404, detail="Квест не начат")

        scene_data = QuestLoader.get_scene(quest_id, progress.current_scene_id)

        return {
            "scene_id": progress.current_scene_id,
            "legend": scene_data.get("legend", ""),
            "task": scene_data.get("task"),
            "has_clue": scene_data.get("has_clue", False),
            "is_branching": scene_data.get("is_branching", False),
            "expected_result": scene_data.get("expected_result"),
            "branches": scene_data.get("branches", {}),
            "default_fail_scene": scene_data.get("default_fail_scene"),
            "next_scene_id": scene_data.get("next_scene_id"),
        }

    async def submit_answer(
        self, user_id: int, quest_id: str, user_answer: str, is_correct: bool
    ) -> Dict:
        progress = await self._get_user_progress(user_id, quest_id)
        if not progress:
            raise HTTPException(status_code=404, detail="Квест не начат")

        scene_data = QuestLoader.get_scene(quest_id, progress.current_scene_id)

        if scene_data.get("is_branching"):
            next_scene_id = scene_data.get("branches", {}).get(
                user_answer, scene_data.get("default_fail_scene")
            )
        else:
            next_scene_id = scene_data.get("next_scene_id")

        if not next_scene_id:
            progress.completed_at = datetime.now()
            await self.session.commit()
            return {"status": "completed"}

        progress.current_scene_id = next_scene_id
        await self.session.commit()

        return {"status": "success", "next_scene_id": next_scene_id}

    async def restart_quest(self, user_id: int, quest_id: str) -> UserQuestProgress:
        quest_data = QuestLoader.get_quest(quest_id)
        progress = await self._get_user_progress(user_id, quest_id)
        if not progress:
            raise HTTPException(status_code=404, detail="Квест не начат")
        if progress.completed_at is None:
            raise HTTPException(status_code=400, detail="Квест ещё не пройден")

        progress.current_scene_id = quest_data["start_scene_id"]
        progress.completed_at = None
        await self.session.commit()
        return progress

    async def _validate_quest_exists(self, quest_id: str):
        json_path = Path(f"quests/{quest_id}.json")
        if not json_path.exists():
            raise HTTPException(status_code=404, detail="Квест не найден")

    async def get_user_completed_quests(self, user_id: int) -> set[str]:
        """Возвращает множество ID завершенных квестов для пользователя."""
        result = await self.session.execute(
            select(UserQuestProgress.quest_id).where(
                and_(
                    UserQuestProgress.user_id == user_id,
                    UserQuestProgress.completed_at.isnot(None),
                )
            )
        )
        return set(result.scalars().all())

    async def get_user_quests_progress(
        self, user_id: int
    ) -> Dict[str, UserQuestProgress]:
        """Возвращает прогресс всех начатых пользователем квестов по quest_id."""
        result = await self.session.execute(
            select(UserQuestProgress).where(UserQuestProgress.user_id == user_id)
        )
        return {p.quest_id: p for p in result.scalars().all()}

    async def get_solved_counts_by_quest(self, user_id: int) -> Dict[str, int]:
        """Возвращает количество уникальных решённых сцен по каждому quest_id."""
        result = await self.session.execute(
            select(
                QuestTaskSolved.quest_id,
                func.count(func.distinct(QuestTaskSolved.scene_id)),
            )
            .where(QuestTaskSolved.user_id == user_id)
            .group_by(QuestTaskSolved.quest_id)
        )
        return {quest_id: int(count) for quest_id, count in result.all()}

    async def is_task_solved(self, user_id: int, quest_id: str, scene_id: str) -> bool:
        result = await self.session.execute(
            select(QuestTaskSolved).where(
                and_(
                    QuestTaskSolved.user_id == user_id,
                    QuestTaskSolved.quest_id == quest_id,
                    QuestTaskSolved.scene_id == scene_id,
                )
            )
        )
        return result.scalars().first() is not None

    async def mark_task_solved(
        self, user_id: int, quest_id: str, scene_id: str, user_query: str
    ):
        solved = QuestTaskSolved(
            user_id=user_id,
            quest_id=quest_id,
            scene_id=scene_id,
            user_query=user_query,
        )
        self.session.add(solved)

    async def get_history(self, user_id: int, quest_id: str):
        result = await self.session.execute(
            select(QuestTaskSolved)
            .where(
                and_(
                    QuestTaskSolved.user_id == user_id,
                    QuestTaskSolved.quest_id == quest_id,
                )
            )
            .order_by(QuestTaskSolved.created_at)
        )
        return result.scalars().all()
