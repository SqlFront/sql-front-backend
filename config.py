import os
from pathlib import Path
from typing import Optional
from urllib.parse import urlsplit, urlunsplit

from dotenv import load_dotenv
from pydantic_settings import BaseSettings, SettingsConfigDict

ENV_PATH = Path(__file__).resolve().parent / ".env"
load_dotenv(ENV_PATH)
load_dotenv()


def get_env(*names: str):
    for name in names:
        value = os.getenv(name)
        if value:
            return value
    return None


class Settings(BaseSettings):
    DATABASE_URL: str = get_env("DATABASE_URL", "DB_URL")
    GAME_DATABASE_URL: str = get_env("GAME_DATABASE_URL")
    QUEST_DATABASE_URL: str = get_env("QUEST_DATABASE_URL")
    SANDBOX_DATABASE_URL: Optional[str] = get_env("SANDBOX_DATABASE_URL")
    DDL_SANDBOX_BACKEND: str = get_env("DDL_SANDBOX_BACKEND") or "pg_sandbox"
    SECRET_KEY: str = get_env("SECRET_KEY", "ACCESS_TOKEN_SECRET") or "secret"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    TASK_POINTS: list = [100, 300, 500, 300, 500, 500]
    ADMIN_USERNAME: str = get_env("ADMIN_USERNAME") or "admin"
    ADMIN_PASSWORD: str = get_env("ADMIN_PASSWORD") or "admin"
    FRONTEND_URL: str = get_env("FRONTEND_URL")
    BACKEND_URL: str = get_env("BACKEND_URL")
    CORS_ORIGINS: str = get_env("CORS_ORIGINS") or ""

    model_config = SettingsConfigDict(env_file=str(ENV_PATH), extra="ignore")


settings = Settings()


def get_sandbox_database_url() -> str:
    if settings.SANDBOX_DATABASE_URL:
        return settings.SANDBOX_DATABASE_URL
    base_url = settings.DATABASE_URL or ""
    if not base_url:
        return ""
    parts = urlsplit(base_url)
    return urlunsplit((parts.scheme, parts.netloc, "/quest_sandbox", parts.query, parts.fragment))
