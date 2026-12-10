from typing import List, Literal, Optional

from pydantic import BaseModel, Field


class AchievementProgress(BaseModel):
    current: int
    required: int


class AchievementTier(BaseModel):
    level: int
    max_level: int
    next_fraction: Optional[float] = None
    dates: List[Optional[str]] = []


class AchievementInfo(BaseModel):
    achievement_id: int
    category: str
    name: Optional[str] = None
    description: Optional[str] = None
    historical_info: Optional[str] = None
    hint: Optional[str] = None
    is_secret: bool
    is_earned: bool
    awarded_at: Optional[str] = None
    progress: Optional[AchievementProgress] = None
    tier: Optional[AchievementTier] = None


class AchievementCategory(BaseModel):
    name: str
    achievements: List[AchievementInfo]


class AchievementsResponse(BaseModel):
    categories: List[AchievementCategory]
    earned: int
    total: int


class AchievementAward(BaseModel):
    achievement_id: int
    name: str
    description: str
    level: Optional[int] = None
    max_level: Optional[int] = None
    reason: Optional[str] = None


class AchievementEventRequest(BaseModel):
    event_type: Literal["history_source_opened", "theory_doc_opened"]
    key: str = Field(min_length=1, max_length=120)


class AchievementEventResponse(BaseModel):
    awarded_achievements: List[AchievementAward] = []
