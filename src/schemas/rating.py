from typing import List

from pydantic import BaseModel


class RatingAchievement(BaseModel):
    achievement_id: int
    name: str


class UserRating(BaseModel):
    login: str
    fullname: str | None
    group: str | None
    total_score: int
    place: int
    achievements: List[RatingAchievement] = []

    class Config:
        from_attributes = True


class RatingResponse(BaseModel):
    top_users: list[UserRating]
