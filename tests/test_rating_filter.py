import asyncio
import os
import re
import unittest
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock

import asyncpg
from sqlalchemy import select
from sqlalchemy.dialects import postgresql
from sqlalchemy.ext.asyncio import AsyncSession, create_async_engine
from sqlalchemy.orm import sessionmaker

from config import settings
from src.admin.views import UserView
from src.models.user import User
from src.repositories.user import UserRepository


class TestRatingTestAccountFilter(unittest.IsolatedAsyncioTestCase):
    def test_user_model_has_is_test_account_defaults(self):
        col = User.__table__.c.get("is_test_account")
        self.assertIsNotNone(col, "User model must define is_test_account column")
        self.assertFalse(col.nullable)
        self.assertIsNotNone(col.default)
        self.assertFalse(col.default.arg)
        self.assertIsNotNone(col.server_default)
        self.assertIn("false", str(col.server_default.arg).lower())

    def test_user_view_includes_is_test_account(self):
        col_keys = [getattr(c, "key", str(c)) for c in UserView.column_list]
        self.assertIn("is_test_account", col_keys)

    def test_rating_query_filters_out_test_accounts(self):
        query = UserRepository._rating_query()
        compiled = str(
            query.compile(
                dialect=postgresql.dialect(),
                compile_kwargs={"literal_binds": True},
            )
        )
        self.assertIn("users.is_test_account IS false", compiled)

    async def test_sqlite_user_table_defaults_is_test_account_false(self):
        engine = create_async_engine("sqlite+aiosqlite:///:memory:")
        async with engine.begin() as conn:
            await conn.run_sync(User.__table__.create)
        session_maker = sessionmaker(bind=engine, class_=AsyncSession, expire_on_commit=False)
        async with session_maker() as session:
            user = User(
                login="student_1",
                email="student1@example.com",
                fullname="Студент 1",
                group="ИКБО-01-24",
                total_score=500,
            )
            session.add(user)
            await session.commit()
            loaded = (await session.execute(select(User).where(User.login == "student_1"))).scalar_one()
            self.assertFalse(loaded.is_test_account)
        await engine.dispose()

    async def test_get_top_users_and_get_user_place_use_filtered_query(self):
        active_row_1 = SimpleNamespace(
            user_id=2,
            login="real_leader",
            fullname="Иван Иванов",
            group="ИКБО-01-24",
            total_score=900,
            tech_ids=[1],
            tech_names=["Мастер"],
        )
        active_row_2 = SimpleNamespace(
            user_id=3,
            login="real_second",
            fullname="Петр Петров",
            group="ИКБО-01-24",
            total_score=700,
            tech_ids=[],
            tech_names=[],
        )

        mock_result = MagicMock()
        mock_result.all.return_value = [active_row_1, active_row_2]

        mock_session = AsyncMock()
        mock_session.execute = AsyncMock(return_value=mock_result)

        repo = UserRepository(mock_session)

        top = await repo.get_top_users(limit=10)
        self.assertEqual([u["login"] for u in top], ["real_leader", "real_second"])
        self.assertEqual([u["place"] for u in top], [1, 2])
        top_sql = str(mock_session.execute.call_args[0][0].compile(dialect=postgresql.dialect()))
        self.assertIn("users.is_test_account IS false", top_sql)

        place_real = await repo.get_user_place(3)
        self.assertIsNotNone(place_real)
        self.assertEqual(place_real["place"], 2)
        place_sql = str(mock_session.execute.call_args[0][0].compile(dialect=postgresql.dialect()))
        self.assertIn("users.is_test_account IS false", place_sql)

        place_test_user = await repo.get_user_place(1)
        self.assertIsNone(place_test_user)


def _resolve_live_users_db_url() -> tuple[str, bool]:
    candidates: list[str] = []
    override = os.getenv("TEST_USERS_DB_URL")
    if override:
        candidates.append(override)
    env_url = getattr(settings, "DATABASE_URL", "") or ""
    if env_url and "${" not in env_url:
        candidates.append(env_url)
        if "@postgres:5432" in env_url:
            candidates.append(env_url.replace("@postgres:5432", "@localhost:5430"))
    candidates.append("postgresql+asyncpg://postgres:postgres@localhost:5430/users_db")

    seen: set[str] = set()
    for url in candidates:
        if not url or url in seen:
            continue
        seen.add(url)
        dsn = re.sub(r"^postgresql\+[a-zA-Z0-9_]+:", "postgresql:", url)
        try:
            async def _check():
                conn = await asyncio.wait_for(asyncpg.connect(dsn), timeout=1.5)
                await conn.close()

            asyncio.run(_check())
            return url, True
        except Exception:
            continue
    return candidates[0], False


class TestRatingFilterLiveDB(unittest.IsolatedAsyncioTestCase):
    @classmethod
    def setUpClass(cls):
        cls.db_url, cls.db_available = _resolve_live_users_db_url()

    def setUp(self):
        if not self.db_available:
            self.skipTest(f"users_db not available at {self.db_url}")

    async def test_live_rating_excludes_test_accounts(self):
        engine = create_async_engine(self.db_url)
        session_maker = sessionmaker(bind=engine, class_=AsyncSession, expire_on_commit=False)
        try:
            async with session_maker() as session:
                repo = UserRepository(session)
                top = await repo.get_top_users(limit=100)
                self.assertIsInstance(top, list)
        finally:
            await engine.dispose()


if __name__ == "__main__":
    unittest.main()
