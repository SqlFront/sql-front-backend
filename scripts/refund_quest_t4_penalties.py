"""One-shot idempotent CLI script to refund Q-01 chapter_4 penalty points.

Finds users with ``quest_task_failed`` events for quest ``hope`` / scene
``chapter_4`` occurring before migration ``001_grant_sql_runner_permissions.sql``
was applied (or ``--before-ts``), and refunds ``+10 * failed_count`` points to
``users.total_score`` with a ``quest_penalty_refund`` marker event in
``users_db.user_events`` inside a single transaction per user.

Tracks idempotency exclusively via ``users_db.user_events`` marker rows.
"""

from __future__ import annotations

import argparse
import asyncio
import json
import re
import sys
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable, Optional
from urllib.parse import urlparse, urlunparse

BACKEND_ROOT = Path(__file__).resolve().parent.parent
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

PENALTY_PER_FAILURE = 10
QUEST_ID = "hope"
SCENE_ID = "chapter_4"
MIGRATION_VERSION = "001_grant_sql_runner_permissions.sql"
REFUND_EVENT_TYPE = "quest_penalty_refund"


def _to_asyncpg_dsn(url: str, db_name: Optional[str] = None) -> str:
    clean_url = re.sub(r"^postgresql\+[a-zA-Z0-9_]+:", "postgresql:", url)
    if db_name:
        parsed = urlparse(clean_url)
        clean_url = urlunparse(parsed._replace(path=f"/{db_name}"))
    return clean_url


def _parse_payload(payload: Any) -> dict[str, Any]:
    if isinstance(payload, dict):
        return payload
    if isinstance(payload, str):
        try:
            parsed = json.loads(payload)
            return parsed if isinstance(parsed, dict) else {}
        except ValueError:
            return {}
    return {}


def _parse_timestamp(value: Any) -> datetime:
    if isinstance(value, datetime):
        return value if value.tzinfo is not None else value.replace(tzinfo=timezone.utc)
    dt = datetime.fromisoformat(str(value).replace("Z", "+00:00"))
    return dt if dt.tzinfo is not None else dt.replace(tzinfo=timezone.utc)


def build_refund_plan(
    events: Iterable[dict[str, Any]],
    before_ts: datetime,
    refunded_user_ids: Optional[set[int]] = None,
) -> list[dict[str, Any]]:
    """Aggregate eligible chapter_4 failure events per user, skipping refunded users."""
    cutoff = _parse_timestamp(before_ts)
    already_refunded = set(refunded_user_ids or set())
    grouped: dict[int, list[int]] = defaultdict(list)

    for event in events:
        if event.get("event_type") != "quest_task_failed":
            continue
        user_id = event.get("user_id")
        if user_id is None or user_id in already_refunded:
            continue
        payload = _parse_payload(event.get("payload"))
        if payload.get("quest_id") != QUEST_ID or payload.get("scene_id") != SCENE_ID:
            continue
        ts = _parse_timestamp(event["timestamp"])
        if ts >= cutoff:
            continue
        grouped[int(user_id)].append(int(event["id"]))

    plan: list[dict[str, Any]] = []
    for user_id in sorted(grouped):
        event_ids = sorted(grouped[user_id])
        failed_count = len(event_ids)
        plan.append(
            {
                "user_id": user_id,
                "failed_count": failed_count,
                "refund_points": failed_count * PENALTY_PER_FAILURE,
                "source_event_ids": event_ids,
            }
        )
    return plan


async def apply_refunds(
    conn: Any,
    plan: list[dict[str, Any]],
    before_ts: datetime,
    dry_run: bool = True,
) -> dict[str, int]:
    """Apply refund plan idempotently using user_events marker rows."""
    if dry_run:
        return {"refunded_users": 0, "total_points": 0, "planned_users": len(plan)}

    cutoff_iso = _parse_timestamp(before_ts).isoformat()
    refunded_users = 0
    total_points = 0

    for entry in plan:
        user_id = int(entry["user_id"])
        refund_points = int(entry["refund_points"])
        if refund_points <= 0:
            continue

        async with conn.transaction():
            await conn.execute(
                "SELECT 1 FROM users WHERE user_id = $1 FOR UPDATE",
                user_id,
            )
            exists = await conn.fetchval(
                """
                SELECT EXISTS (
                    SELECT 1
                    FROM user_events
                    WHERE user_id = $1
                      AND event_type = $2
                      AND payload->>'quest_id' = $3
                      AND payload->>'source_scene' = $4
                )
                """,
                user_id,
                REFUND_EVENT_TYPE,
                QUEST_ID,
                SCENE_ID,
            )
            if exists:
                continue

            marker_payload = json.dumps(
                {
                    "quest_id": QUEST_ID,
                    "source_scene": SCENE_ID,
                    "failed_count": int(entry["failed_count"]),
                    "refund_points": refund_points,
                    "before_ts": cutoff_iso,
                    "source_event_ids": entry["source_event_ids"],
                }
            )
            await conn.execute(
                """
                UPDATE users
                SET total_score = COALESCE(total_score, 0) + $1
                WHERE user_id = $2
                """,
                refund_points,
                user_id,
            )
            await conn.execute(
                """
                INSERT INTO user_events (user_id, event_type, payload)
                VALUES ($1, $2, $3::json)
                """,
                user_id,
                REFUND_EVENT_TYPE,
                marker_payload,
            )
            refunded_users += 1
            total_points += refund_points

    return {
        "refunded_users": refunded_users,
        "total_points": total_points,
        "planned_users": len(plan),
    }


async def _fetch_before_ts_from_quest_db(quest_db_dsn: str) -> datetime:
    import asyncpg

    conn = await asyncpg.connect(quest_db_dsn, timeout=10)
    try:
        applied_at = await conn.fetchval(
            "SELECT applied_at FROM schema_migrations WHERE version = $1",
            MIGRATION_VERSION,
        )
    finally:
        await conn.close()
    if applied_at is None:
        raise RuntimeError(
            f"Migration {MIGRATION_VERSION!r} not found in quest_db.schema_migrations; pass --before-ts explicitly."
        )
    return _parse_timestamp(applied_at)


async def _run_cli(args: argparse.Namespace) -> int:
    import asyncpg

    from config import settings

    users_dsn = _to_asyncpg_dsn(args.users_db_url or settings.DATABASE_URL, db_name=None if args.users_db_url else "users_db")
    quest_dsn = _to_asyncpg_dsn(args.quest_db_url or settings.DATABASE_URL, db_name=None if args.quest_db_url else "quest_db")

    before_ts = (
        _parse_timestamp(args.before_ts)
        if args.before_ts
        else await _fetch_before_ts_from_quest_db(quest_dsn)
    )
    dry_run = not args.apply

    conn = await asyncpg.connect(users_dsn, timeout=10)
    try:
        event_rows = await conn.fetch(
            """
            SELECT id, user_id, event_type, timestamp, payload
            FROM user_events
            WHERE event_type = 'quest_task_failed'
              AND payload->>'quest_id' = $1
              AND payload->>'scene_id' = $2
              AND timestamp < $3
            ORDER BY id
            """,
            QUEST_ID,
            SCENE_ID,
            before_ts,
        )
        refunded_rows = await conn.fetch(
            """
            SELECT DISTINCT user_id
            FROM user_events
            WHERE event_type = $1
              AND payload->>'quest_id' = $2
              AND payload->>'source_scene' = $3
            """,
            REFUND_EVENT_TYPE,
            QUEST_ID,
            SCENE_ID,
        )
        events = [dict(row) for row in event_rows]
        refunded_user_ids = {int(row["user_id"]) for row in refunded_rows}
        plan = build_refund_plan(events, before_ts=before_ts, refunded_user_ids=refunded_user_ids)

        mode = "DRY-RUN" if dry_run else "APPLY"
        planned_points = sum(item["refund_points"] for item in plan)
        print(f"[{mode}] cutoff={before_ts.isoformat()} eligible_users={len(plan)} planned_points={planned_points}")
        for item in plan:
            print(
                f"  user_id={item['user_id']} failed_count={item['failed_count']} "
                f"refund_points={item['refund_points']} events={item['source_event_ids']}"
            )

        summary = await apply_refunds(conn, plan, before_ts=before_ts, dry_run=dry_run)
        print(
            f"[{mode}] refunded_users={summary['refunded_users']} "
            f"total_points={summary['total_points']}"
        )
    finally:
        await conn.close()
    return 0


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Refund Q-01 chapter_4 penalty points in users_db.")
    mode_group = parser.add_mutually_exclusive_group()
    mode_group.add_argument("--dry-run", action="store_true", help="Print refund plan without modifying DB (default).")
    mode_group.add_argument("--apply", action="store_true", help="Apply refunds atomically in users_db.")
    parser.add_argument("--before-ts", type=str, default=None, help="ISO-8601 UTC cutoff timestamp.")
    parser.add_argument("--users-db-url", type=str, default=None, help="Override users_db connection URL.")
    parser.add_argument("--quest-db-url", type=str, default=None, help="Override quest_db connection URL.")
    args = parser.parse_args(argv)
    return asyncio.run(_run_cli(args))


if __name__ == "__main__":
    raise SystemExit(main())
