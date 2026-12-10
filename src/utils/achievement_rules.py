import re
from dataclasses import dataclass, field
from datetime import date, datetime, time, timezone
from typing import Any, Dict, List, Optional, Sequence, Set, Tuple


NON_CODE_PATTERN = re.compile(r"'(?:[^']|'')*'|--[^\n]*|/\*.*?\*/", re.DOTALL)


def strip_non_code(query: str) -> str:
    return NON_CODE_PATTERN.sub(" ", query or "")


def to_naive_utc(value: Optional[date]) -> Optional[datetime]:
    if value is None:
        return None
    if not isinstance(value, datetime):
        return datetime.combine(value, time.min)
    if value.tzinfo is not None:
        return value.astimezone(timezone.utc).replace(tzinfo=None)
    return value


@dataclass
class SolvedTask:
    task_global_id: int
    mission_id: int
    task_id: int
    tags: Sequence[str]
    solved_at: datetime
    query: str = ""


@dataclass
class UserActivity:
    solved: List[SolvedTask] = field(default_factory=list)
    submissions: Dict[int, List[Tuple[datetime, bool]]] = field(default_factory=dict)
    clue_tasks: Set[int] = field(default_factory=set)
    event_keys: Dict[str, Dict[str, datetime]] = field(default_factory=dict)
    quest_scenes: Dict[Tuple[str, str], datetime] = field(default_factory=dict)
    mission_task_counts: Dict[int, int] = field(default_factory=dict)


@dataclass
class RuleResult:
    level: int
    current: int
    required: Optional[int]
    tiers: Optional[List[int]]
    level_dates: Dict[int, datetime]


def _first_correct_index(attempts: List[Tuple[datetime, bool]]) -> Optional[int]:
    for index, (_, is_correct) in enumerate(attempts):
        if is_correct:
            return index
    return None


def _solved_items(activity: UserActivity, predicate) -> List[datetime]:
    return [task.solved_at for task in activity.solved if predicate(task)]


def rule_items(rule_type: Optional[str], params: Dict[str, Any], activity: UserActivity) -> List[datetime]:
    params = params or {}

    if rule_type == "solved_count":
        items = _solved_items(activity, lambda task: True)
    elif rule_type == "solved_tag":
        tag = params.get("tag")
        items = _solved_items(activity, lambda task: tag in (task.tags or []))
    elif rule_type == "solved_query":
        pattern = str(params.get("pattern") or "")
        fallback_tag = params.get("fallback_tag")
        regex = re.compile(rf"\b{re.escape(pattern)}\b", re.IGNORECASE) if pattern else None

        def matches(task: SolvedTask) -> bool:
            if not task.query:
                return bool(fallback_tag) and fallback_tag in (task.tags or [])
            return bool(regex and regex.search(strip_non_code(task.query)))

        items = _solved_items(activity, matches)
    elif rule_type == "solved_tasks":
        targets = {tuple(pair) for pair in params.get("tasks", [])}
        items = _solved_items(activity, lambda task: (task.mission_id, task.task_id) in targets)
    elif rule_type == "solved_missions":
        missions = set(params.get("missions", []))
        items = _solved_items(activity, lambda task: task.mission_id in missions)
    elif rule_type == "no_clue":
        items = _solved_items(activity, lambda task: task.task_global_id not in activity.clue_tasks)
    elif rule_type == "first_try":
        excluded = set(params.get("exclude_missions", []))
        items = []
        for task in activity.solved:
            if task.mission_id in excluded:
                continue
            attempts = activity.submissions.get(task.task_global_id, [])
            if attempts and attempts[0][1]:
                items.append(attempts[0][0])
    elif rule_type == "persistence":
        failures_needed = int(params.get("failures", 1))
        items = []
        for task in activity.solved:
            attempts = activity.submissions.get(task.task_global_id, [])
            index = _first_correct_index(attempts)
            if index is not None and index >= failures_needed:
                items.append(attempts[index][0])
    elif rule_type == "event_keys":
        items = list(activity.event_keys.get(params.get("event", ""), {}).values())
    elif rule_type == "quest_scenes":
        quest_id = params.get("quest_id")
        items = [
            activity.quest_scenes[(quest_id, scene)]
            for scene in params.get("scenes", [])
            if (quest_id, scene) in activity.quest_scenes
        ]
    elif rule_type == "task_and_quest":
        mission_id, task_id = params.get("task", [None, None])
        task_times = [
            to_naive_utc(task.solved_at)
            for task in activity.solved
            if task.mission_id == mission_id and task.task_id == task_id
        ]
        quest_id = params.get("quest_id")
        quest_times = [
            to_naive_utc(activity.quest_scenes[(quest_id, scene)])
            for scene in params.get("scenes", [])
            if (quest_id, scene) in activity.quest_scenes
        ]
        items = [max(min(task_times), min(quest_times))] if task_times and quest_times else []
    else:
        items = []

    return sorted(to_naive_utc(item) for item in items if item is not None)


def rule_required(
    rule_type: Optional[str],
    params: Dict[str, Any],
    required_count: Optional[int],
    activity: UserActivity,
) -> Optional[int]:
    params = params or {}
    if rule_type == "solved_missions":
        return sum(activity.mission_task_counts.get(mission, 0) for mission in params.get("missions", []))
    if rule_type == "solved_tasks":
        return len(params.get("tasks", []))
    if rule_type == "quest_scenes" and required_count is None:
        return len(params.get("scenes", []))
    return required_count


def evaluate_rule(
    rule_type: Optional[str],
    params: Dict[str, Any],
    required_count: Optional[int],
    tiers: Optional[List[int]],
    activity: UserActivity,
) -> RuleResult:
    items = rule_items(rule_type, params, activity)
    current = len(items)

    if tiers:
        thresholds = sorted(int(value) for value in tiers)
        level_dates = {
            index + 1: items[threshold - 1]
            for index, threshold in enumerate(thresholds)
            if threshold > 0 and current >= threshold
        }
        return RuleResult(
            level=len(level_dates),
            current=current,
            required=None,
            tiers=thresholds,
            level_dates=level_dates,
        )

    required = rule_required(rule_type, params, required_count, activity)
    if not required or required <= 0:
        return RuleResult(level=0, current=current, required=required, tiers=None, level_dates={})

    if current >= required:
        return RuleResult(
            level=1,
            current=current,
            required=required,
            tiers=None,
            level_dates={1: items[required - 1]},
        )
    return RuleResult(level=0, current=current, required=required, tiers=None, level_dates={})


def next_tier_fraction(current: int, tiers: List[int]) -> Optional[float]:
    previous = 0
    for threshold in tiers:
        if current < threshold:
            span = threshold - previous
            return round((current - previous) / span, 3) if span > 0 else 0.0
        previous = threshold
    return None
