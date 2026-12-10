from typing import List

from pydantic import BaseModel, ConfigDict


class RatingAchievement(BaseModel):
    achievement_id: int
    name: str


class UserRating(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    login: str
    fullname: str | None
    group: str | None
    total_score: int
    place: int
    achievements: List[RatingAchievement] = []


class RatingResponse(BaseModel):
    top_users: list[UserRating]
