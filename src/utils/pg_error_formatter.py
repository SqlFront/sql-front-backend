import logging
import re

from asyncpg.exceptions import QueryCanceledError

_default_logger = logging.getLogger("utils.pg_error_formatter")

_FORBIDDEN_LEAK_TOKENS = ("asyncpg", "sqlalchemy", "<class", "traceback", ".py")

_SQLSTATE_MESSAGES: dict[str, str] = {
    "42601": "Ошибка синтаксиса SQL-запроса",
    "42501": "Недостаточно прав для выполнения операции",
    "42883": "Функция или оператор с указанными типами аргументов не найдены",
    "22P02": "Неверный формат или тип данных",
    "23505": "Нарушение ограничения уникальности (значение уже существует)",
    "23503": "Нарушение ограничения внешнего ключа",
    "23514": "Нарушение ограничения проверки (CHECK)",
    "23502": "Нарушение ограничения NOT NULL: обязательное поле не может быть пустым",
    "57014": "Время выполнения запроса превышено",
    "22012": "Деление на ноль (division by zero)",
}

_SAFE_IDENTIFIER_RE = re.compile(r"^[a-zA-Z0-9_.$а-яА-ЯёЁ-]+$")
_VALID_SQLSTATE_RE = re.compile(r"^[0-9A-Z]{5}$")
_CLASS_PREFIX_RE = re.compile(r"^(?:<class\s+['\"][^'\"]+['\"]>\s*:\s*)+")
_DRIVER_PREFIX_RE = re.compile(r"^(?:(?:asyncpg|sqlalchemy)\.[a-zA-Z0-9_.]+\s*:\s*)+", re.IGNORECASE)
_SQLALCHEMY_NOISE_RE = re.compile(
    r"(?:\(SQLAlchemy\s+asyncpg\s+dialect.*|\[SQL:.*|\[parameters:.*|\(Background on this error at:.*)",
    re.DOTALL | re.IGNORECASE,
)
_PY_PATH_RE = re.compile(r"(?:[A-Za-z]:)?(?:[\\/][^\s'\"]+)*\.py\b|\b[\w.-]+\.py\b")


def _has_forbidden_leak(text: str) -> bool:
    lowered = text.lower()
    return any(token in lowered for token in _FORBIDDEN_LEAK_TOKENS)


def _strip_noise(raw: str) -> str:
    if not raw:
        return ""
    text = raw.replace("\r\n", "\n").strip()

    tb_idx = text.find("Traceback (most recent call last):")
    if tb_idx > 0:
        text = text[:tb_idx].strip()
    elif tb_idx == 0:
        lines = [line.strip() for line in text.splitlines() if line.strip()]
        text = lines[-1] if lines else ""

    text = _SQLALCHEMY_NOISE_RE.sub("", text).strip()
    text = _CLASS_PREFIX_RE.sub("", text).strip()
    text = _DRIVER_PREFIX_RE.sub("", text).strip()

    if ".py" in text.lower():
        text = _PY_PATH_RE.sub("", text)
        text = re.sub(r"\s{2,}", " ", text).strip()

    return text


def _extract_safe_identifier(message: str, patterns: tuple[str, ...]) -> str | None:
    for pattern in patterns:
        match = re.search(pattern, message, re.IGNORECASE)
        if not match:
            continue
        candidate = match.group(1).strip()
        if (
            candidate
            and len(candidate) <= 128
            and _SAFE_IDENTIFIER_RE.fullmatch(candidate)
            and not _has_forbidden_leak(candidate)
        ):
            return candidate
    return None


def extract_sqlstate(exc: BaseException) -> str | None:
    """Извлекает SQLSTATE/pgcode из исключения, SQLAlchemy orig или asyncpg __cause__."""
    orig = getattr(exc, "orig", None)
    candidates = (
        exc,
        orig,
        getattr(orig, "__cause__", None) if orig is not None else None,
        getattr(exc, "__cause__", None),
    )
    for candidate in candidates:
        if candidate is None:
            continue
        if isinstance(candidate, QueryCanceledError):
            return "57014"
        for attr in ("sqlstate", "pgcode"):
            code = getattr(candidate, attr, None)
            if isinstance(code, str) and code.strip():
                return code.strip().upper()
    return None


def extract_pg_message(exc: BaseException) -> str:
    """Извлекает очищенное сообщение PostgreSQL без классов драйвера, примечаний SQLAlchemy и трейсбека."""
    orig = getattr(exc, "orig", exc)
    candidates = (
        getattr(orig, "__cause__", None),
        orig,
        exc,
    )
    for candidate in candidates:
        if candidate is None:
            continue
        msg = getattr(candidate, "message", None)
        if isinstance(msg, str) and msg.strip():
            cleaned = _strip_noise(msg)
            if cleaned:
                return cleaned
    return _strip_noise(str(orig))


def format_pg_error(
    exc: BaseException, *, logger: logging.Logger | None = None
) -> str:
    """Форматирует ошибку БД в безопасное русское сообщение без префикса 'Ошибка выполнения:'."""
    active_logger = logger if logger is not None else _default_logger
    orig = getattr(exc, "orig", exc)
    sqlstate = extract_sqlstate(exc)
    active_logger.warning("SQL execution error [sqlstate=%s]: %r", sqlstate, orig)

    if sqlstate == "42P01":
        raw_msg = extract_pg_message(exc)
        table_name = _extract_safe_identifier(
            raw_msg,
            (
                r'\brelation\s+"([^"]+)"\s+does\s+not\s+exist',
                r"\brelation\s+'([^']+)'\s+does\s+not\s+exist",
            ),
        )
        result = f"Таблица «{table_name}» не найдена" if table_name else "Таблица или отношение не найдены"
    elif sqlstate == "42703":
        raw_msg = extract_pg_message(exc)
        col_name = _extract_safe_identifier(
            raw_msg,
            (
                r'\bcolumn\s+"([^"]+)"\s+does\s+not\s+exist',
                r"\bcolumn\s+'([^']+)'\s+does\s+not\s+exist",
                r"\bcolumn\s+([a-zA-Z0-9_.$]+)\s+does\s+not\s+exist",
            ),
        )
        result = f"Столбец «{col_name}» не найден" if col_name else "Столбец не найден"
    elif sqlstate == "P0001":
        cleaned = extract_pg_message(exc)
        result = cleaned if cleaned else "Ошибка выполнения SQL-запроса"
    elif sqlstate in _SQLSTATE_MESSAGES:
        result = _SQLSTATE_MESSAGES[sqlstate]
    elif sqlstate and _VALID_SQLSTATE_RE.fullmatch(sqlstate):
        result = f"Ошибка выполнения SQL-запроса (код {sqlstate})"
    else:
        result = "Ошибка выполнения SQL-запроса"

    if _has_forbidden_leak(result):
        return "Ошибка выполнения SQL-запроса"
    return result
