from typing import Any, List, Optional

from pydantic import BaseModel

from src.schemas.achievement import AchievementAward


class SQLResponse(BaseModel):
    columns: List[str]
    data: List[List[Any]]
    row_count: int


class QuestProgressResponse(BaseModel):
    scene_id: str
    legend: str
    task: Optional[str] = None
    has_clue: bool
    total_scenes: int = 0
    completed_scenes: int = 0
    percent_completed: int = 0


class QuestRunRequest(BaseModel):
    scene_id: str
    sql_query: str


class QuestSubmitRequest(BaseModel):
    scene_id: str
    sql_query: str


class PointsInfo(BaseModel):
    earned: int
    penalty: int


class QuestSubmitResponse(BaseModel):
    is_correct: bool
    points: PointsInfo
    is_quest_completed: bool
    awarded_achievements: List[AchievementAward] = []
    message: Optional[str] = None
    hint: Optional[str] = None
    execution_result: Optional[SQLResponse] = None
    current_points: Optional[int] = None
    expected_result: Optional[SQLResponse] = None


class QuestItem(BaseModel):
    id: str
    title: str
    description: str
    is_completed: bool
    is_started: bool = False
    current_scene_id: Optional[str] = None
    completed_scenes: int = 0
    total_scenes: int = 0
    percent_completed: int = 0


class QuestsListResponse(BaseModel):
    quests: List[QuestItem]


class QuestClueResponse(BaseModel):
    scene_id: str
    clue: str


class QuestHistoryItem(BaseModel):
    scene_id: str
    user_query: Optional[str] = None
    created_at: Optional[Any] = None
    legend: Optional[str] = None
    task: Optional[str] = None
    is_branching: bool = False
    expected_result: Optional[dict] = None


class QuestHistoryResponse(BaseModel):
    history: List[QuestHistoryItem]
