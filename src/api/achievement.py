import logging

from fastapi import APIRouter, Depends

from src.api.dependencies import get_achievement_repository
from src.models.user import User
from src.repositories.achievement import AchievementRepository
from src.schemas.achievement import (
    AchievementEventRequest,
    AchievementEventResponse,
    AchievementsResponse,
)
from src.utils.analytics import log_user_event
from src.utils.auth import get_current_user

logger = logging.getLogger("api.achievement")

router = APIRouter(prefix="/api/achievements", tags=["Достижения"])

EVENT_REASONS = {
    "history_source_opened": "За изученную историческую справку",
    "theory_doc_opened": "За изученную документацию",
}


@router.get(
    "/", summary="Каталог достижений со статусом и прогрессом", response_model=AchievementsResponse
)
async def get_achievements_grouped(
    current_user: User = Depends(get_current_user),
    repo: AchievementRepository = Depends(get_achievement_repository),
):
    return await repo.get_catalog(current_user.user_id)


@router.post(
    "/events",
    summary="Учёт изученных справок и документации",
    response_model=AchievementEventResponse,
)
async def log_achievement_event(
    data: AchievementEventRequest,
    current_user: User = Depends(get_current_user),
    repo: AchievementRepository = Depends(get_achievement_repository),
):
    await log_user_event(
        session=repo.session,
        user_id=current_user.user_id,
        event_type=data.event_type,
        payload={"key": data.key},
    )
    try:
        awarded = await repo.evaluate(current_user.user_id, reason=EVENT_REASONS[data.event_type])
    except Exception:
        logger.exception("Achievement evaluation failed")
        await repo.session.rollback()
        awarded = []
    return {"awarded_achievements": awarded}
