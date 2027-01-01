# -*- coding: utf-8 -*-
"""PostgreSQL 15 Rollback Sandbox для задач DDL, DCL и RLS (Миссии 3–4).

- Обычные задачи исполняются в единственной транзакции ``BEGIN ... ROLLBACK``
  внутри ``quest_sandbox`` под непривилегированной ролью-владельцем
  ``sbx_<hex>_uzel`` с префиксацией пользовательских ролей и схем.
- Задачи с ``ALTER DATABASE`` / ``db_settings`` (например 3.2) используют
  одноразовую базу ``sbx_<hex>`` с проверкой настроек в новой сессии и
  безусловным ``DROP DATABASE IF EXISTS ... WITH (FORCE)`` и удалением
  временных ролей в ``finally``.
"""

from __future__ import annotations

import logging
import os
import re
import secrets
from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal
from typing import Any, Dict, List, Optional, Sequence, Set, Tuple
from urllib.parse import quote, unquote, urlsplit, urlunsplit

import asyncpg
from fastapi import HTTPException

from config import get_sandbox_database_url, settings
from src.utils.catalog_model import (
    _format_probe_mismatch,
    _on_delete_ru,
    types_compatible,
)
from src.utils.pg_error_formatter import extract_sqlstate, format_pg_error

logger = logging.getLogger("utils.pg_ddl_sandbox")

_CONNECT_TIMEOUT_SEC = 3.0
_STATEMENT_TIMEOUT_MS = 5000
_LOCK_TIMEOUT_MS = 1000
_CREATOR_ROLE = "quest_sandbox_creator"
_RUNNER_ROLE = "quest_sandbox_runner"

_SYSTEM_ROLES = frozenset(
    {
        "public",
        "current_user",
        "current_role",
        "session_user",
        "user",
        "none",
        "postgres",
    }
)
_PROTECTED_ROLES = frozenset(
    {
        "sql_runner",
        "postgres",
        "quest_sandbox_creator",
        "quest_sandbox_runner",
        "pg_database_owner",
    }
)
_SYSTEM_SCHEMAS = frozenset(
    {
        "public",
        "pg_catalog",
        "information_schema",
        "pg_toast",
        "pg_temp",
    }
)
_ROLE_OPTION_KEYWORDS = frozenset(
    {
        "superuser",
        "nosuperuser",
        "createdb",
        "nocreatedb",
        "createrole",
        "nocreaterole",
        "inherit",
        "noinherit",
        "login",
        "nologin",
        "replication",
        "noreplication",
        "bypassrls",
        "nobypassrls",
        "connection",
        "limit",
        "encrypted",
        "unencrypted",
        "password",
        "valid",
        "until",
        "in",
        "role",
        "admin",
        "user",
        "sysid",
        "group",
    }
)
_GRANT_OBJ_KINDS = frozenset(
    {
        "table",
        "sequence",
        "view",
        "function",
        "procedure",
        "routine",
        "type",
        "domain",
        "language",
        "foreign",
        "data",
        "wrapper",
        "server",
        "tablespace",
        "parameter",
        "large",
        "object",
    }
)
_CONF_DELTYPE_MAP = {
    "a": "NO ACTION",
    "r": "RESTRICT",
    "c": "CASCADE",
    "n": "SET NULL",
    "d": "SET DEFAULT",
}
_DEFAULT_TIME_FUNCS = (
    "now",
    "current_date",
    "current_timestamp",
    "localtimestamp",
    "clock_timestamp",
    "statement_timestamp",
    "transaction_timestamp",
    "current_time",
)

_UNAVAILABLE_EXCEPTIONS = (
    OSError,
    TimeoutError,
    asyncpg.InvalidCatalogNameError,
    asyncpg.CannotConnectNowError,
    asyncpg.ConnectionDoesNotExistError,
    asyncpg.InvalidAuthorizationSpecificationError,
    asyncpg.InvalidPasswordError,
    asyncpg.TooManyConnectionsError,
)


class SandboxUnavailableError(Exception):
    """Подключение к БД песочницы невозможно (ошибки SQL сюда не попадают)."""


class _DatabaseNotFoundError(Exception):
    def __init__(self, db_name: str):
        super().__init__(f'database "{db_name}" does not exist')
        self.db_name = db_name
        self.sqlstate = "3D000"


class _SandboxSafetyError(Exception):
    pass


class _ProbeError(Exception):
    pass


# =====================================================================
#  Лексер, разбиение на операторы и защитные проверки
# =====================================================================

@dataclass
class _Tok:
    kind: str  # ws | comment | str | ident | word | num | op
    text: str
    start: int
    end: int

    @property
    def low(self) -> str:
        return self.text.lower()

    @property
    def up(self) -> str:
        return self.text.upper()

    def unquoted(self) -> str:
        if self.kind == "ident":
            return self.text[1:-1].replace('""', '"')
        if self.kind == "str":
            if self.text[:1] in ("E", "e") and self.text[1:2] == "'":
                return self.text[2:-1].replace("''", "'")
            if self.text[:1] == "'":
                return self.text[1:-1].replace("''", "'")
        return self.text


_DOLLAR_TAG_RE = re.compile(r"\$[A-Za-z_][A-Za-z0-9_]*\$|\$\$")
_WORD_RE = re.compile(r"[A-Za-z_Ѐ-ӿ][A-Za-z0-9_$Ѐ-ӿ]*")
_NUM_RE = re.compile(r"\d+(?:\.\d+)?")


def _lex(sql: str) -> List[_Tok]:
    toks: List[_Tok] = []
    i, n = 0, len(sql)
    while i < n:
        ch = sql[i]
        if ch in " \t\r\n\f\v":
            j = i + 1
            while j < n and sql[j] in " \t\r\n\f\v":
                j += 1
            toks.append(_Tok("ws", sql[i:j], i, j))
            i = j
            continue
        if ch == "-" and sql.startswith("--", i):
            j = sql.find("\n", i + 2)
            end = n if j == -1 else j
            toks.append(_Tok("comment", sql[i:end], i, end))
            i = end
            continue
        if ch == "/" and sql.startswith("/*", i):
            depth, j = 1, i + 2
            while j < n and depth > 0:
                if sql.startswith("/*", j):
                    depth += 1
                    j += 2
                elif sql.startswith("*/", j):
                    depth -= 1
                    j += 2
                else:
                    j += 1
            toks.append(_Tok("comment", sql[i:j], i, j))
            i = j
            continue
        if ch in ("U", "u") and sql[i : i + 3].lower() in ('u&"', "u&'"):
            q = sql[i + 2]
            j = i + 3
            while j < n:
                if sql[j] == q:
                    if j + 1 < n and sql[j + 1] == q:
                        j += 2
                        continue
                    j += 1
                    break
                j += 1
            toks.append(_Tok("u_escape", sql[i:j], i, j))
            i = j
            continue
        if ch in ("E", "e") and i + 1 < n and sql[i + 1] == "'":
            j = i + 2
            while j < n:
                if sql[j] == "\\" and j + 1 < n:
                    j += 2
                    continue
                if sql[j] == "'":
                    if j + 1 < n and sql[j + 1] == "'":
                        j += 2
                        continue
                    j += 1
                    break
                j += 1
            toks.append(_Tok("str", sql[i:j], i, j))
            i = j
            continue
        if ch == "'":
            j = i + 1
            while j < n:
                if sql[j] == "'":
                    if j + 1 < n and sql[j + 1] == "'":
                        j += 2
                        continue
                    j += 1
                    break
                j += 1
            toks.append(_Tok("str", sql[i:j], i, j))
            i = j
            continue
        if ch == '"':
            j = i + 1
            while j < n:
                if sql[j] == '"':
                    if j + 1 < n and sql[j + 1] == '"':
                        j += 2
                        continue
                    j += 1
                    break
                j += 1
            toks.append(_Tok("ident", sql[i:j], i, j))
            i = j
            continue
        if ch == "$":
            m = _DOLLAR_TAG_RE.match(sql, i)
            if m:
                tag = m.group(0)
                close = sql.find(tag, m.end())
                end = n if close == -1 else close + len(tag)
                toks.append(_Tok("dollar", sql[i:end], i, end))
                i = end
                continue
        m_num = _NUM_RE.match(sql, i)
        if m_num:
            j = m_num.end()
            toks.append(_Tok("num", sql[i:j], i, j))
            i = j
            continue
        m_word = _WORD_RE.match(sql, i)
        if m_word:
            j = m_word.end()
            toks.append(_Tok("word", sql[i:j], i, j))
            i = j
            continue
        two = sql[i : i + 2]
        if two in ("::", "!=", "<>", "<=", ">="):
            toks.append(_Tok("op", two, i, i + 2))
            i += 2
            continue
        toks.append(_Tok("op", ch, i, i + 1))
        i += 1
    return toks


def _split_statements(sql: str) -> List[str]:
    """Разбивает SQL строго по точкам с запятой верхнего уровня."""
    toks = _lex(sql)
    stmts: List[str] = []
    start = 0
    for tok in toks:
        if tok.kind == "op" and tok.text == ";":
            piece = sql[start : tok.start].strip()
            if piece and _has_code_tokens(piece):
                stmts.append(piece)
            start = tok.end
    tail = sql[start:].strip()
    if tail and _has_code_tokens(tail):
        stmts.append(tail)
    return stmts


def _has_code_tokens(sql: str) -> bool:
    return any(t.kind not in ("ws", "comment") for t in _lex(sql))


def _sanitized_for_guard(sql: str) -> str:
    """Оставляет идентификаторы и ключевые слова без комментариев и строковых литералов."""
    parts: List[str] = []
    for tok in _lex(sql):
        if tok.kind in ("comment", "str"):
            parts.append(" ")
        elif tok.kind == "ident":
            parts.append(" " + tok.unquoted() + " ")
        else:
            parts.append(tok.text)
    return "".join(parts)


_FORBIDDEN_PATTERNS: Tuple[Tuple[re.Pattern[str], str], ...] = (
    (re.compile(r"\bdrop\s+database\b", re.I), "DROP DATABASE запрещён"),
    (re.compile(r"\bcreate\s+database\b", re.I), "CREATE DATABASE запрещён"),
    (re.compile(r"\balter\s+system\b", re.I), "ALTER SYSTEM запрещён"),
    (re.compile(r"\bcopy\b", re.I), "оператор COPY запрещён"),
    (re.compile(r"\bset_config\b", re.I), "функция set_config запрещена"),
    (re.compile(r"\b(?:query|table|schema|database|cursor)_to_xml\w*\b", re.I), "XML-запросы к каталогу запрещены"),
    (
        re.compile(
            r"\b(?:create|alter|drop)\s+(?:or\s+replace\s+)?(?:function|procedure|routine|trigger|event\s+trigger)\b",
            re.I,
        ),
        "создание и изменение функций/процедур/триггеров запрещено",
    ),
    (re.compile(r"\b(?:create|alter)\s+(?:or\s+replace\s+)?rule\b", re.I), "CREATE/ALTER RULE запрещён"),
    (re.compile(r"\bpg_read_\w*\b", re.I), "чтение файлов сервера запрещено"),
    (re.compile(r"\bpg_write_\w*\b", re.I), "запись файлов сервера запрещена"),
    (re.compile(r"\bpg_ls_\w*\b", re.I), "чтение каталогов сервера запрещено"),
    (re.compile(r"\bpg_stat_file\b", re.I), "чтение метаданных файлов запрещено"),
    (re.compile(r"\bpg_file_\w*\b", re.I), "работа с файлами сервера запрещена"),
    (re.compile(r"\bpg_terminate_backend\b", re.I), "pg_terminate_backend запрещён"),
    (re.compile(r"\bpg_cancel_backend\b", re.I), "pg_cancel_backend запрещён"),
    (re.compile(r"\bpg_reload_conf\b", re.I), "pg_reload_conf запрещён"),
    (re.compile(r"\bpg_rotate_logfile\b", re.I), "pg_rotate_logfile запрещён"),
    (re.compile(r"\bpg_switch_wal\b", re.I), "pg_switch_wal запрещён"),
    (re.compile(r"\bpg_stat_activity\b", re.I), "доступ к pg_stat_activity запрещён"),
    (re.compile(r"\bpg_stat_ssl\b", re.I), "доступ к pg_stat_ssl запрещён"),
    (re.compile(r"\bpg_export_snapshot\b", re.I), "pg_export_snapshot запрещён"),
    (re.compile(r"\bpg_import_system_collations\b", re.I), "pg_import_system_collations запрещён"),
    (re.compile(r"\bdblink\w*\b", re.I), "dblink запрещён"),
    (re.compile(r"\blo_import\b", re.I), "lo_import запрещён"),
    (re.compile(r"\blo_export\b", re.I), "lo_export запрещён"),
    (re.compile(r"\bsuperuser\b", re.I), "привилегия SUPERUSER запрещена"),
    (re.compile(r"\bbypassrls\b", re.I), "привилегия BYPASSRLS запрещена"),
    (re.compile(r"\breplication\b", re.I), "привилегия REPLICATION запрещена"),
    (re.compile(r"\bcreatedb\b", re.I), "привилегия CREATEDB запрещена"),
    (re.compile(r"\bcreaterole\b", re.I), "привилегия CREATEROLE запрещена"),
    (re.compile(r"\breset\s+role\b", re.I), "RESET ROLE запрещён"),
    (re.compile(r"\bset\s+(?:local\s+|session\s+)?role\b", re.I), "SET ROLE запрещён"),
    (
        re.compile(r"\b(?:set|reset)\s+(?:local\s+|session\s+)?session\s+authorization\b", re.I),
        "SET/RESET SESSION AUTHORIZATION запрещён",
    ),
    (re.compile(r"\bpg_shadow\b", re.I), "доступ к pg_shadow запрещён"),
    (re.compile(r"\bpg_authid\b", re.I), "доступ к pg_authid запрещён"),
    (re.compile(r"\bpg_roles\b", re.I), "доступ к pg_roles запрещён"),
    (re.compile(r"\bpg_auth_members\b", re.I), "доступ к pg_auth_members запрещён"),
    (re.compile(r"\bpg_db_role_setting\b", re.I), "доступ к pg_db_role_setting запрещён"),
)

_ALLOWED_SET_RE = re.compile(
    r"^\s*set\s+(?:local\s+|session\s+)?(?:search_path|timezone)\s*(?:to\b|=)",
    re.I,
)
_ALLOWED_ALTER_DB_RE = re.compile(
    r'^\s*alter\s+database\s+(?:"[^"]*"|\S+)\s+(?:set|reset)\b',
    re.I,
)
_BLOCKED_HEAD_RE = re.compile(
    r"^\s*(?:load|do|call|prepare|execute|deallocate|reset)\b",
    re.I,
)
_DB_MODE_BLOCKED_ROLE_RE = re.compile(
    r"^\s*(?:create|alter|drop)\s+(?:role|user|group)\b|^\s*(?:grant|revoke)\b|\balter\s+default\s+privileges\b",
    re.I,
)


def _validate_sandbox_sql(sql: str, *, db_mode: bool = False) -> None:
    for tok in _lex(sql):
        if tok.kind == "u_escape":
            raise _SandboxSafetyError("Unicode-экранирование U& запрещено")
        if tok.kind == "dollar":
            raise _SandboxSafetyError("долларовые кавычки ($$) запрещены")
        if tok.kind in ("word", "ident") and tok.unquoted().lower() in _PROTECTED_ROLES:
            raise _SandboxSafetyError(f"обращение к защищённой роли «{tok.unquoted()}» запрещено")

    for stmt in _split_statements(sql):
        cleaned = _sanitized_for_guard(stmt)
        if _BLOCKED_HEAD_RE.match(cleaned):
            head = cleaned.strip().split()[0].upper()
            raise _SandboxSafetyError(f"оператор {head} запрещён")
        if re.match(r"^\s*set\b", cleaned, re.I) and not _ALLOWED_SET_RE.match(cleaned):
            raise _SandboxSafetyError("SET разрешён только для search_path и timezone")
        if re.search(r"\balter\s+database\b", cleaned, re.I):
            if not db_mode:
                raise _SandboxSafetyError("ALTER DATABASE допустим только в задачах настройки базы")
            if not _ALLOWED_ALTER_DB_RE.match(cleaned):
                raise _SandboxSafetyError("в задачах настройки базы ALTER DATABASE разрешён только для SET/RESET")
        if db_mode and _DB_MODE_BLOCKED_ROLE_RE.search(cleaned):
            raise _SandboxSafetyError("изменение ролей и прав в задачах настройки базы запрещено")
        for pat, reason in _FORBIDDEN_PATTERNS:
            if pat.search(cleaned):
                raise _SandboxSafetyError(reason)


def _is_db_settings_mode(expected_result: Dict[str, Any]) -> bool:
    return any(item.get("probe") == "db_settings" for item in expected_result.get("expect", []))


# =====================================================================
#  Префиксация ролей и схем
# =====================================================================

def _quote_ident(name: str) -> str:
    return '"' + name.replace('"', '""') + '"'


def _format_prefixed_tok(tok: _Tok, prefix: str) -> str:
    raw = tok.unquoted()
    if tok.kind == "ident":
        return _quote_ident(prefix + raw)
    return prefix + raw.lower()


def _is_system_role(name: str, prefix: str, *, is_quoted: bool = False) -> bool:
    low = name.lower()
    if low.startswith("pg_") or low.startswith(prefix):
        return True
    if is_quoted:
        return False
    return low in _SYSTEM_ROLES


def _is_system_schema(name: str, prefix: str) -> bool:
    low = name.lower()
    return low in _SYSTEM_SCHEMAS or low.startswith("pg_") or low.startswith(prefix)


def _map_role_tok(tok: _Tok, prefix: str) -> str:
    if tok.kind not in ("word", "ident"):
        return tok.text
    raw = tok.unquoted()
    if _is_system_role(raw, prefix, is_quoted=(tok.kind == "ident")):
        return tok.text
    return _format_prefixed_tok(tok, prefix)


def _map_schema_tok(tok: _Tok, prefix: str) -> str:
    if tok.kind not in ("word", "ident"):
        return tok.text
    raw = tok.unquoted()
    if _is_system_schema(raw, prefix):
        return tok.text
    return _format_prefixed_tok(tok, prefix)


def _map_schema_name(schema: str, prefix: str) -> str:
    if _is_system_schema(schema, prefix):
        return schema.lower()
    return prefix + schema.lower()


def _strip_prefix(name: str, prefix: str) -> str:
    if name.startswith(prefix):
        return name[len(prefix) :]
    return name


def _sig_indices(toks: Sequence[_Tok]) -> List[int]:
    return [i for i, t in enumerate(toks) if t.kind not in ("ws", "comment")]


def _collect_known_schemas(stmts: Sequence[str], prefix: str) -> Set[str]:
    schemas: Set[str] = set()
    for stmt in stmts:
        toks = _lex(stmt)
        sig = _sig_indices(toks)
        if not sig:
            continue

        def up(pos: int) -> str:
            return toks[sig[pos]].up if 0 <= pos < len(sig) else ""

        def kind(pos: int) -> str:
            return toks[sig[pos]].kind if 0 <= pos < len(sig) else ""

        def tok(pos: int) -> _Tok:
            return toks[sig[pos]]

        if up(0) == "CREATE" and len(sig) >= 3:
            p = 1
            if up(p) == "OR" and up(p + 1) == "REPLACE":
                p += 2
            if up(p) == "SCHEMA":
                p += 1
                if up(p) == "IF" and up(p + 1) == "NOT" and up(p + 2) == "EXISTS":
                    p += 3
                if p < len(sig) and kind(p) in ("word", "ident") and up(p) != "AUTHORIZATION":
                    raw = tok(p).unquoted()
                    if not _is_system_schema(raw, prefix):
                        schemas.add(raw.lower())
        # Collect schema names from IN SCHEMA / ON SCHEMA
        for p in range(len(sig) - 2):
            if up(p) in ("IN", "ON") and up(p + 1) == "SCHEMA":
                q = p + 2
                while q < len(sig):
                    if kind(q) in ("word", "ident"):
                        raw = tok(q).unquoted()
                        if not _is_system_schema(raw, prefix):
                            schemas.add(raw.lower())
                    q += 1
                    if q < len(sig) and up(q) == ",":
                        q += 1
                        continue
                    break
        # Collect schema qualifiers in DDL targets (schema.obj) and comma-separated FROM lists
        for p in range(len(sig) - 2):
            if up(p) in ("TABLE", "VIEW", "INTO", "FROM", "JOIN", "UPDATE", "REFERENCES", "USING"):
                q = p + 1
                while q < len(sig):
                    while q < len(sig) and up(q) in ("IF", "NOT", "EXISTS", "ONLY", "LATERAL"):
                        q += 1
                    if (
                        q + 2 < len(sig)
                        and kind(q) in ("word", "ident")
                        and tok(q + 1).kind == "op"
                        and tok(q + 1).text == "."
                    ):
                        raw = tok(q).unquoted()
                        if not _is_system_schema(raw, prefix):
                            schemas.add(raw.lower())
                        q += 3
                    elif q < len(sig) and kind(q) in ("word", "ident"):
                        q += 1
                    else:
                        break
                    if up(p) not in ("FROM", "USING"):
                        break
                    # Skip optional [AS] alias in FROM / USING comma list
                    if q < len(sig) and up(q) == "AS":
                        q += 2
                    elif q < len(sig) and kind(q) in ("word", "ident") and up(q) not in _FROM_STOP_WORDS:
                        q += 1
                    if q < len(sig) and tok(q).kind == "op" and tok(q).text == ",":
                        q += 1
                        continue
                    break
    return schemas


def _rewrite_search_path_rhs(
    toks: List[_Tok],
    repl: Dict[int, str],
    sig: Sequence[int],
    start_pos: int,
    prefix: str,
) -> int:
    pos = start_pos
    while pos < len(sig):
        idx = sig[pos]
        t = toks[idx]
        if t.kind == "op" and t.text == ",":
            pos += 1
            continue
        if t.kind == "op" and t.text == ";":
            break
        if t.kind == "word" and t.up == "DEFAULT":
            pos += 1
            break
        if t.kind == "str":
            val = t.unquoted()
            # Одиночный литерал со списком ('podpolye, public') оставляем нетронутым,
            # чтобы PostgreSQL сохранил его как один элемент с кавычками.
            if (
                "," not in val
                and not any(ch.isspace() for ch in val)
                and val
                and val.lower() != "$user"
                and not _is_system_schema(val, prefix)
            ):
                repl[idx] = "'" + (prefix + val).replace("'", "''") + "'"
        elif t.kind in ("word", "ident"):
            raw = t.unquoted()
            if raw.lower() != "$user" and not _is_system_schema(raw, prefix):
                repl[idx] = _format_prefixed_tok(t, prefix)
        pos += 1
        if pos < len(sig) and toks[sig[pos]].kind == "op" and toks[sig[pos]].text == ",":
            pos += 1
            continue
        break
    return pos


def _rewrite_role_list(
    toks: List[_Tok],
    repl: Dict[int, str],
    sig: Sequence[int],
    start_pos: int,
    prefix: str,
    stop_words: Set[str] | frozenset[str] = frozenset(),
) -> int:
    pos = start_pos
    while pos < len(sig):
        t = toks[sig[pos]]
        if t.kind == "word" and t.up in stop_words:
            break
        if t.kind == "word" and t.up in ("ROLE", "GROUP"):
            pos += 1
            if pos >= len(sig):
                break
            t = toks[sig[pos]]
        if t.kind in ("word", "ident"):
            repl[sig[pos]] = _map_role_tok(t, prefix)
            pos += 1
        else:
            break
        if pos < len(sig) and toks[sig[pos]].kind == "op" and toks[sig[pos]].text == ",":
            pos += 1
            continue
        break
    return pos


def _rewrite_schema_list(
    toks: List[_Tok],
    repl: Dict[int, str],
    sig: Sequence[int],
    start_pos: int,
    prefix: str,
) -> int:
    pos = start_pos
    while pos < len(sig):
        t = toks[sig[pos]]
        if t.kind in ("word", "ident"):
            repl[sig[pos]] = _map_schema_tok(t, prefix)
            pos += 1
        else:
            break
        if pos < len(sig) and toks[sig[pos]].kind == "op" and toks[sig[pos]].text == ",":
            pos += 1
            continue
        break
    return pos


def _rewrite_qualified_obj(
    toks: List[_Tok],
    repl: Dict[int, str],
    sig: Sequence[int],
    pos: int,
    prefix: str,
    known_schemas: Optional[Set[str]] = None,
) -> int:
    if pos + 2 < len(sig):
        t0 = toks[sig[pos]]
        t1 = toks[sig[pos + 1]]
        t2 = toks[sig[pos + 2]]
        if (
            t0.kind in ("word", "ident")
            and t1.kind == "op"
            and t1.text == "."
            and t2.kind in ("word", "ident")
        ):
            raw0 = t0.unquoted()
            if known_schemas is None or raw0.lower() in known_schemas:
                if not _is_system_schema(raw0, prefix):
                    repl[sig[pos]] = _format_prefixed_tok(t0, prefix)
            return pos + 3
    if pos < len(sig) and toks[sig[pos]].kind in ("word", "ident"):
        return pos + 1
    return pos


_FROM_STOP_WORDS = frozenset(
    {
        "WHERE",
        "GROUP",
        "HAVING",
        "ORDER",
        "LIMIT",
        "OFFSET",
        "FETCH",
        "WINDOW",
        "UNION",
        "INTERSECT",
        "EXCEPT",
        "SET",
        "USING",
        "WITH",
        "ON",
        "INNER",
        "LEFT",
        "RIGHT",
        "FULL",
        "CROSS",
        "NATURAL",
        "JOIN",
        "RETURNING",
        "VALUES",
        "FOR",
        "DO",
    }
)


def _rewrite_from_list(
    toks: List[_Tok],
    repl: Dict[int, str],
    sig: Sequence[int],
    start_pos: int,
    prefix: str,
    known_schemas: Set[str],
) -> int:
    pos = start_pos
    while pos < len(sig):
        t = toks[sig[pos]]
        if t.kind == "op" and t.text in (")", ";"):
            break
        if t.kind == "word" and t.up in _FROM_STOP_WORDS:
            break
        if t.kind == "word" and t.up in ("ONLY", "LATERAL"):
            pos += 1
            continue
        if t.kind == "op" and t.text == "(":
            # Подзапрос/группа — обработается общим проходом
            return pos
        if t.kind in ("word", "ident"):
            pos = _rewrite_qualified_obj(toks, repl, sig, pos, prefix, known_schemas=known_schemas)
            # Пропускаем необязательный алиас [AS] alias [(col1, ...)]
            if pos < len(sig) and toks[sig[pos]].kind == "word" and toks[sig[pos]].up == "AS":
                pos += 1
                if pos < len(sig) and toks[sig[pos]].kind in ("word", "ident"):
                    pos += 1
            elif (
                pos < len(sig)
                and toks[sig[pos]].kind in ("word", "ident")
                and toks[sig[pos]].up not in _FROM_STOP_WORDS
            ):
                pos += 1
            if pos < len(sig) and toks[sig[pos]].kind == "op" and toks[sig[pos]].text == "(":
                depth = 1
                pos += 1
                while pos < len(sig) and depth > 0:
                    if toks[sig[pos]].kind == "op" and toks[sig[pos]].text == "(":
                        depth += 1
                    elif toks[sig[pos]].kind == "op" and toks[sig[pos]].text == ")":
                        depth -= 1
                    pos += 1
        if pos < len(sig) and toks[sig[pos]].kind == "op" and toks[sig[pos]].text == ",":
            pos += 1
            continue
        break
    return pos


def _rewrite_grant_or_revoke(
    toks: List[_Tok],
    repl: Dict[int, str],
    sig: Sequence[int],
    prefix: str,
    expected_db: str,
    temp_db: Optional[str],
) -> None:
    def up(pos: int) -> str:
        return toks[sig[pos]].up if 0 <= pos < len(sig) else ""

    head = up(0)
    pos = 1
    if head == "REVOKE":
        if up(pos) in ("GRANT", "ADMIN") and up(pos + 1) == "OPTION" and up(pos + 2) == "FOR":
            pos += 3

    # Ищем верхнеуровневый ON, TO или FROM (пропуская списки столбцов в скобках)
    depth = 0
    on_pos = -1
    dir_pos = -1
    scan = pos
    while scan < len(sig):
        t = toks[sig[scan]]
        if t.kind == "op" and t.text == "(":
            depth += 1
        elif t.kind == "op" and t.text == ")":
            depth = max(0, depth - 1)
        elif depth == 0 and t.kind == "word":
            if t.up == "ON" and on_pos == -1:
                on_pos = scan
                break
            if t.up in ("TO", "FROM"):
                dir_pos = scan
                break
        scan += 1

    if on_pos != -1:
        p = on_pos + 1
        if up(p) == "SCHEMA":
            p = _rewrite_schema_list(toks, repl, sig, p + 1, prefix)
        elif up(p) == "DATABASE":
            p += 1
            while p < len(sig) and toks[sig[p]].up not in ("TO", "FROM"):
                if toks[sig[p]].kind in ("word", "ident"):
                    db_raw = toks[sig[p]].unquoted()
                    if temp_db and db_raw.lower() == expected_db.lower():
                        repl[sig[p]] = temp_db
                    elif db_raw.lower() != expected_db.lower():
                        raise _DatabaseNotFoundError(db_raw)
                p += 1
        elif up(p) == "ALL" and up(p + 1) in (
            "TABLES",
            "SEQUENCES",
            "FUNCTIONS",
            "PROCEDURES",
            "ROUTINES",
        ):
            p += 2
            if up(p) == "IN" and up(p + 1) == "SCHEMA":
                p = _rewrite_schema_list(toks, repl, sig, p + 2, prefix)
        else:
            while p < len(sig) and toks[sig[p]].kind == "word" and toks[sig[p]].up.lower() in _GRANT_OBJ_KINDS:
                p += 1
            while p < len(sig) and not (toks[sig[p]].kind == "word" and toks[sig[p]].up in ("TO", "FROM")):
                if toks[sig[p]].kind == "op" and toks[sig[p]].text == "(":
                    d = 1
                    p += 1
                    while p < len(sig) and d > 0:
                        if toks[sig[p]].kind == "op" and toks[sig[p]].text == "(":
                            d += 1
                        elif toks[sig[p]].kind == "op" and toks[sig[p]].text == ")":
                            d -= 1
                        p += 1
                    continue
                if toks[sig[p]].kind == "op" and toks[sig[p]].text == ",":
                    p += 1
                    continue
                p = _rewrite_qualified_obj(toks, repl, sig, p, prefix, known_schemas=None)
        while p < len(sig) and not (toks[sig[p]].kind == "word" and toks[sig[p]].up in ("TO", "FROM")):
            p += 1
        if p < len(sig):
            p = _rewrite_role_list(
                toks,
                repl,
                sig,
                p + 1,
                prefix,
                stop_words={"WITH", "GRANTED", "CASCADE", "RESTRICT"},
            )
            if up(p) == "GRANTED" and up(p + 1) == "BY" and p + 2 < len(sig):
                repl[sig[p + 2]] = _map_role_tok(toks[sig[p + 2]], prefix)
    elif dir_pos != -1:
        # GRANT/REVOKE role TO/FROM member
        _rewrite_role_list(toks, repl, sig, pos, prefix, stop_words={"TO", "FROM"})
        p = _rewrite_role_list(
            toks,
            repl,
            sig,
            dir_pos + 1,
            prefix,
            stop_words={"WITH", "GRANTED", "CASCADE", "RESTRICT"},
        )
        if up(p) == "GRANTED" and up(p + 1) == "BY" and p + 2 < len(sig):
            repl[sig[p + 2]] = _map_role_tok(toks[sig[p + 2]], prefix)


def _rewrite_statement(
    stmt: str,
    prefix: str,
    known_schemas: Set[str],
    expected_db: str,
    temp_db: Optional[str] = None,
) -> str:
    toks = _lex(stmt)
    sig = _sig_indices(toks)
    if not sig:
        return stmt

    repl: Dict[int, str] = {}

    def up(pos: int) -> str:
        return toks[sig[pos]].up if 0 <= pos < len(sig) else ""

    def kind(pos: int) -> str:
        return toks[sig[pos]].kind if 0 <= pos < len(sig) else ""

    def tok(pos: int) -> _Tok:
        return toks[sig[pos]]

    head = up(0)

    if head == "ALTER" and up(1) == "DATABASE" and len(sig) >= 3:
        db_tok = tok(2)
        db_raw = db_tok.unquoted()
        if db_raw.lower() != expected_db.lower():
            raise _DatabaseNotFoundError(db_raw)
        if temp_db:
            repl[sig[2]] = temp_db
        if up(3) == "SET" and len(sig) >= 6:
            param = tok(4).unquoted().lower()
            if param == "search_path" and (up(5) == "TO" or (tok(5).kind == "op" and tok(5).text == "=")):
                _rewrite_search_path_rhs(toks, repl, sig, 6, prefix)
        elif up(3) == "OWNER" and up(4) == "TO" and len(sig) >= 6:
            repl[sig[5]] = _map_role_tok(tok(5), prefix)
        return _apply_replacements(toks, repl)

    if head == "SET":
        p = 1
        if up(p) in ("LOCAL", "SESSION"):
            p += 1
        if p + 2 < len(sig) and tok(p).unquoted().lower() == "search_path":
            if up(p + 1) == "TO" or (tok(p + 1).kind == "op" and tok(p + 1).text == "="):
                _rewrite_search_path_rhs(toks, repl, sig, p + 2, prefix)
        return _apply_replacements(toks, repl)

    if head == "CREATE":
        p = 1
        if up(p) == "OR" and up(p + 1) == "REPLACE":
            p += 2
        if up(p) == "SCHEMA":
            p += 1
            if up(p) == "IF" and up(p + 1) == "NOT" and up(p + 2) == "EXISTS":
                p += 3
            if p < len(sig) and up(p) != "AUTHORIZATION":
                repl[sig[p]] = _map_schema_tok(tok(p), prefix)
                p += 1
            if up(p) == "AUTHORIZATION" and p + 1 < len(sig):
                repl[sig[p + 1]] = _map_role_tok(tok(p + 1), prefix)
            return _apply_replacements(toks, repl)

        if up(p) in ("ROLE", "USER", "GROUP"):
            p += 1
            # Оставляем CREATE ROLE IF NOT EXISTS нетронутым, чтобы PG выдал 42601.
            if up(p) == "IF":
                return stmt
            if p < len(sig) and kind(p) in ("word", "ident"):
                repl[sig[p]] = _map_role_tok(tok(p), prefix)
                p += 1
            while p < len(sig):
                w = up(p)
                if w == "IN" and up(p + 1) in ("ROLE", "GROUP"):
                    p = _rewrite_role_list(toks, repl, sig, p + 2, prefix, stop_words={k.upper() for k in _ROLE_OPTION_KEYWORDS})
                    continue
                if w in ("ROLE", "ADMIN", "USER"):
                    p = _rewrite_role_list(toks, repl, sig, p + 1, prefix, stop_words={k.upper() for k in _ROLE_OPTION_KEYWORDS})
                    continue
                p += 1
            return _apply_replacements(toks, repl)

        if up(p) == "POLICY":
            p += 2  # skip POLICY <name>
            if up(p) == "ON":
                p += 1
                if up(p) == "ONLY":
                    p += 1
                p = _rewrite_qualified_obj(toks, repl, sig, p, prefix, known_schemas=None)
            while p < len(sig):
                if up(p) == "TO":
                    p = _rewrite_role_list(toks, repl, sig, p + 1, prefix, stop_words={"USING", "WITH"})
                    continue
                if up(p) == "FROM":
                    p = _rewrite_from_list(toks, repl, sig, p + 1, prefix, known_schemas=known_schemas)
                    continue
                if up(p) == "JOIN":
                    p = _rewrite_qualified_obj(toks, repl, sig, p + 1, prefix, known_schemas=known_schemas)
                    continue
                p += 1
            return _apply_replacements(toks, repl)

    if head == "ALTER":
        if up(1) == "SCHEMA" and len(sig) >= 3:
            repl[sig[2]] = _map_schema_tok(tok(2), prefix)
            if up(3) == "RENAME" and up(4) == "TO" and len(sig) >= 6:
                repl[sig[5]] = _map_schema_tok(tok(5), prefix)
            elif up(3) == "OWNER" and up(4) == "TO" and len(sig) >= 6:
                repl[sig[5]] = _map_role_tok(tok(5), prefix)
            return _apply_replacements(toks, repl)

        if up(1) in ("ROLE", "USER", "GROUP") and len(sig) >= 3:
            if up(2) != "ALL":
                repl[sig[2]] = _map_role_tok(tok(2), prefix)
            if up(3) == "RENAME" and up(4) == "TO" and len(sig) >= 6:
                repl[sig[5]] = _map_role_tok(tok(5), prefix)
            elif up(3) == "SET" and len(sig) >= 6 and tok(4).unquoted().lower() == "search_path":
                if up(5) == "TO" or (tok(5).kind == "op" and tok(5).text == "="):
                    _rewrite_search_path_rhs(toks, repl, sig, 6, prefix)
            return _apply_replacements(toks, repl)

        if up(1) == "DEFAULT" and up(2) == "PRIVILEGES":
            p = 3
            while p < len(sig):
                if up(p) == "FOR" and up(p + 1) in ("ROLE", "USER"):
                    p = _rewrite_role_list(toks, repl, sig, p + 2, prefix, stop_words={"IN", "GRANT", "REVOKE"})
                    continue
                if up(p) == "IN" and up(p + 1) == "SCHEMA":
                    p = _rewrite_schema_list(toks, repl, sig, p + 2, prefix)
                    continue
                if up(p) in ("TO", "FROM"):
                    p = _rewrite_role_list(toks, repl, sig, p + 1, prefix, stop_words={"WITH", "CASCADE", "RESTRICT"})
                    continue
                p += 1
            return _apply_replacements(toks, repl)

        if up(1) == "POLICY":
            p = 3
            if up(p) == "ON":
                p += 1
                p = _rewrite_qualified_obj(toks, repl, sig, p, prefix, known_schemas=None)
            while p < len(sig):
                if up(p) == "TO":
                    p = _rewrite_role_list(toks, repl, sig, p + 1, prefix, stop_words={"USING", "WITH"})
                    continue
                if up(p) == "FROM":
                    p = _rewrite_from_list(toks, repl, sig, p + 1, prefix, known_schemas=known_schemas)
                    continue
                if up(p) == "JOIN":
                    p = _rewrite_qualified_obj(toks, repl, sig, p + 1, prefix, known_schemas=known_schemas)
                    continue
                p += 1
            return _apply_replacements(toks, repl)

    if head == "DROP":
        p = 1
        if up(p) == "SCHEMA":
            p += 1
            if up(p) == "IF" and up(p + 1) == "EXISTS":
                p += 2
            _rewrite_schema_list(toks, repl, sig, p, prefix)
            return _apply_replacements(toks, repl)
        if up(p) in ("ROLE", "USER", "GROUP"):
            p += 1
            if up(p) == "IF" and up(p + 1) == "EXISTS":
                p += 2
            _rewrite_role_list(toks, repl, sig, p, prefix, stop_words=set())
            return _apply_replacements(toks, repl)
        if up(p) == "POLICY":
            p += 1
            if up(p) == "IF" and up(p + 1) == "EXISTS":
                p += 2
            p += 1
            if up(p) == "ON":
                _rewrite_qualified_obj(toks, repl, sig, p + 1, prefix, known_schemas=None)
            return _apply_replacements(toks, repl)
        if up(p) in ("TABLE", "VIEW", "INDEX"):
            p += 1
            if up(p) == "CONCURRENTLY":
                p += 1
            if up(p) == "IF" and up(p + 1) == "EXISTS":
                p += 2
            while p < len(sig) and up(p) not in ("CASCADE", "RESTRICT"):
                if tok(p).kind == "op" and tok(p).text == ",":
                    p += 1
                    continue
                p = _rewrite_qualified_obj(toks, repl, sig, p, prefix, known_schemas=None)
            return _apply_replacements(toks, repl)

    if head in ("GRANT", "REVOKE"):
        _rewrite_grant_or_revoke(toks, repl, sig, prefix, expected_db, temp_db)
        return _apply_replacements(toks, repl)

    # Общий проход для DDL/DML: квалификаторы схем в целях TABLE, VIEW, INDEX ON,
    # INSERT INTO, UPDATE, DELETE FROM, TRUNCATE, REFERENCES, FROM, JOIN, SET SCHEMA, OWNER TO.
    is_create_index = head == "CREATE" and any(up(i) == "INDEX" for i in range(min(4, len(sig))))
    p = 0
    while p < len(sig):
        w = up(p)
        if w in ("TABLE", "VIEW", "INTO", "UPDATE", "TRUNCATE", "REFERENCES"):
            q = p + 1
            while q < len(sig) and up(q) in ("TABLE", "IF", "NOT", "EXISTS", "ONLY"):
                q += 1
            if q < len(sig) and kind(q) in ("word", "ident"):
                _rewrite_qualified_obj(toks, repl, sig, q, prefix, known_schemas=None)
            p += 1
            continue
        if w == "ON" and is_create_index:
            q = p + 1
            if up(q) == "ONLY":
                q += 1
            _rewrite_qualified_obj(toks, repl, sig, q, prefix, known_schemas=None)
            p += 1
            continue
        if w == "FROM":
            p = _rewrite_from_list(toks, repl, sig, p + 1, prefix, known_schemas=known_schemas)
            continue
        if w == "USING" and head == "DELETE":
            p = _rewrite_from_list(toks, repl, sig, p + 1, prefix, known_schemas=known_schemas)
            continue
        if w == "JOIN":
            q = p + 1
            if up(q) == "ONLY":
                q += 1
            _rewrite_qualified_obj(toks, repl, sig, q, prefix, known_schemas=known_schemas)
            p += 1
            continue
        if w == "SET" and up(p + 1) == "SCHEMA" and p + 2 < len(sig):
            repl[sig[p + 2]] = _map_schema_tok(tok(p + 2), prefix)
            p += 3
            continue
        if w == "OWNER" and up(p + 1) == "TO" and p + 2 < len(sig):
            repl[sig[p + 2]] = _map_role_tok(tok(p + 2), prefix)
            p += 3
            continue
        # Трёхчастное имя schema.table.col
        if (
            p + 4 < len(sig)
            and kind(p) in ("word", "ident")
            and tok(p).unquoted().lower() in known_schemas
            and tok(p + 1).kind == "op"
            and tok(p + 1).text == "."
            and kind(p + 2) in ("word", "ident")
            and tok(p + 3).kind == "op"
            and tok(p + 3).text == "."
            and kind(p + 4) in ("word", "ident")
        ):
            repl[sig[p]] = _format_prefixed_tok(tok(p), prefix)
            p += 5
            continue
        p += 1

    return _apply_replacements(toks, repl)


def _apply_replacements(toks: Sequence[_Tok], repl: Dict[int, str]) -> str:
    if not repl:
        return "".join(t.text for t in toks)
    return "".join(repl.get(i, t.text) for i, t in enumerate(toks))


# =====================================================================
#  Подключение и форматирование ошибок
# =====================================================================

_SAFE_DB_NAME_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def _normalize_dsn(dsn: Optional[str]) -> str:
    raw = dsn if dsn is not None else get_sandbox_database_url()
    if not raw:
        raise SandboxUnavailableError("SANDBOX_DATABASE_URL не задан")
    return re.sub(r"^postgresql\+[a-zA-Z0-9_]+:", "postgresql:", raw)


def _extract_dsn_db(dsn: str) -> str:
    db_name = unquote((urlsplit(dsn).path or "").lstrip("/"))
    return db_name or "quest_sandbox"


def _replace_dsn_db(dsn: str, db_name: str) -> str:
    parts = urlsplit(dsn)
    return urlunsplit((parts.scheme, parts.netloc, f"/{db_name}", parts.query, parts.fragment))


def _quote_literal(val: str) -> str:
    return "'" + val.replace("'", "''") + "'"


def _get_runner_secret() -> str:
    env_pw = os.getenv("SANDBOX_RUNNER_PASSWORD") or os.getenv("RUNNER_PASSWORD")
    if env_pw:
        return env_pw
    game_url = getattr(settings, "GAME_DATABASE_URL", None) or ""
    if game_url:
        parts = urlsplit(game_url)
        if parts.password:
            return unquote(parts.password)
    return "secret"


def _derive_runner_dsn(admin_dsn: str) -> str:
    parts = urlsplit(admin_dsn)
    pw_enc = quote(_get_runner_secret(), safe="")
    host = parts.hostname or "localhost"
    if ":" in host and not host.startswith("["):
        host = f"[{host}]"
    port = f":{parts.port}" if parts.port is not None else ""
    netloc = f"{_RUNNER_ROLE}:{pw_enc}@{host}{port}"
    return urlunsplit((parts.scheme, netloc, parts.path, parts.query, parts.fragment))


async def _connect(dsn: str, *, database: Optional[str] = None) -> asyncpg.Connection:
    target = _replace_dsn_db(dsn, database) if database else dsn
    try:
        return await asyncpg.connect(
            target,
            statement_cache_size=0,
            timeout=_CONNECT_TIMEOUT_SEC,
        )
    except _UNAVAILABLE_EXCEPTIONS as exc:
        raise SandboxUnavailableError(f"БД песочницы недоступна: {exc}") from exc


async def _ensure_sandbox_database(admin_dsn: str) -> None:
    """Идемпотентно создаёт БД песочницы, если она отсутствует на существующем сервере."""
    probe: Optional[asyncpg.Connection] = None
    try:
        probe = await asyncpg.connect(
            admin_dsn,
            statement_cache_size=0,
            timeout=_CONNECT_TIMEOUT_SEC,
        )
        return
    except asyncpg.InvalidCatalogNameError:
        pass
    except _UNAVAILABLE_EXCEPTIONS as exc:
        raise SandboxUnavailableError(f"БД песочницы недоступна: {exc}") from exc
    finally:
        await _safe_close(probe)

    target_db = _extract_dsn_db(admin_dsn)
    if not _SAFE_DB_NAME_RE.fullmatch(target_db):
        raise SandboxUnavailableError(f"Некорректное имя БД песочницы: {target_db!r}")

    maint_conn: Optional[asyncpg.Connection] = None
    last_err: Optional[SandboxUnavailableError] = None
    for maint_db in ("postgres", "users_db", "template1"):
        try:
            maint_conn = await _connect(admin_dsn, database=maint_db)
            break
        except SandboxUnavailableError as exc:
            last_err = exc
    if maint_conn is None:
        raise last_err or SandboxUnavailableError("Не удалось подключиться к служебной БД для создания песочницы")

    lock_key = f"bootstrap_db:{target_db}"
    try:
        await maint_conn.execute("SELECT pg_advisory_lock(hashtext($1))", lock_key)
        try:
            exists = await maint_conn.fetchval(
                "SELECT EXISTS (SELECT 1 FROM pg_database WHERE datname = $1)",
                target_db,
            )
            if not exists:
                try:
                    await maint_conn.execute(f"CREATE DATABASE {_quote_ident(target_db)}")
                except asyncpg.DuplicateDatabaseError:
                    pass
                else:
                    logger.info("Created missing sandbox database %r", target_db)
        finally:
            await maint_conn.execute("SELECT pg_advisory_unlock(hashtext($1))", lock_key)
    finally:
        await _safe_close(maint_conn)


async def _ensure_sandbox_roles(admin_dsn: str) -> None:
    """Идемпотентно создаёт БД и не-суперпользовательские роли песочницы."""
    await _ensure_sandbox_database(admin_dsn)
    conn = await _connect(admin_dsn)
    try:
        await conn.execute("SELECT pg_advisory_lock(hashtext($1))", _RUNNER_ROLE)
        try:
            creator_exists = await conn.fetchval(
                "SELECT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = $1)",
                _CREATOR_ROLE,
            )
            if not creator_exists:
                await conn.execute(
                    f"CREATE ROLE {_quote_ident(_CREATOR_ROLE)} "
                    "NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS NOREPLICATION"
                )
            runner_exists = await conn.fetchval(
                "SELECT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = $1)",
                _RUNNER_ROLE,
            )
            runner_secret_sql = _quote_literal(_get_runner_secret())
            if not runner_exists:
                await conn.execute(
                    f"CREATE ROLE {_quote_ident(_RUNNER_ROLE)} "
                    f"LOGIN PASSWORD {runner_secret_sql} "
                    "NOSUPERUSER NOCREATEDB CREATEROLE NOBYPASSRLS NOREPLICATION"
                )
            else:
                await conn.execute(
                    f"ALTER ROLE {_quote_ident(_RUNNER_ROLE)} "
                    f"LOGIN PASSWORD {runner_secret_sql} "
                    "NOSUPERUSER NOCREATEDB CREATEROLE NOBYPASSRLS NOREPLICATION"
                )
            has_admin = await conn.fetchval(
                """
                SELECT EXISTS (
                    SELECT 1 FROM pg_auth_members am
                    JOIN pg_roles r ON r.oid = am.roleid
                    JOIN pg_roles m ON m.oid = am.member
                    WHERE r.rolname = $1 AND m.rolname = $2 AND am.admin_option
                )
                """,
                _CREATOR_ROLE,
                _RUNNER_ROLE,
            )
            if not has_admin:
                await conn.execute(
                    f"GRANT {_quote_ident(_CREATOR_ROLE)} TO {_quote_ident(_RUNNER_ROLE)} WITH ADMIN OPTION"
                )
            db_name = await conn.fetchval("SELECT current_database()")
            await conn.execute("REVOKE CREATE ON SCHEMA public FROM PUBLIC")
            if not await conn.fetchval(
                "SELECT has_database_privilege($1, $2, 'CREATE')",
                _CREATOR_ROLE,
                db_name,
            ):
                await conn.execute(
                    f"GRANT CREATE ON DATABASE {_quote_ident(db_name)} TO {_quote_ident(_CREATOR_ROLE)}"
                )
            if not await conn.fetchval(
                "SELECT has_database_privilege($1, $2, 'CONNECT')",
                _RUNNER_ROLE,
                db_name,
            ):
                await conn.execute(
                    f"GRANT CONNECT ON DATABASE {_quote_ident(db_name)} TO {_quote_ident(_RUNNER_ROLE)}"
                )
        finally:
            await conn.execute("SELECT pg_advisory_unlock(hashtext($1))", _RUNNER_ROLE)
    finally:
        await _safe_close(conn)


async def ensure_sandbox_ready(dsn: Optional[str] = None) -> None:
    """Идемпотентно создаёт БД quest_sandbox и роли песочницы при старте или по требованию."""
    plain_dsn = _normalize_dsn(dsn)
    await _ensure_sandbox_roles(plain_dsn)


async def _connect_runner(
    admin_dsn: str,
    *,
    database: Optional[str] = None,
) -> asyncpg.Connection:
    runner_dsn = _derive_runner_dsn(admin_dsn)
    target = _replace_dsn_db(runner_dsn, database) if database else runner_dsn
    retry_exceptions: Tuple[type[BaseException], ...] = (
        (
            asyncpg.InvalidCatalogNameError,
            asyncpg.InvalidPasswordError,
            asyncpg.InvalidAuthorizationSpecificationError,
        )
        if database is None
        else (
            asyncpg.InvalidPasswordError,
            asyncpg.InvalidAuthorizationSpecificationError,
        )
    )
    try:
        return await asyncpg.connect(
            target,
            statement_cache_size=0,
            timeout=_CONNECT_TIMEOUT_SEC,
        )
    except retry_exceptions:
        await _ensure_sandbox_roles(admin_dsn)
        try:
            return await asyncpg.connect(
                target,
                statement_cache_size=0,
                timeout=_CONNECT_TIMEOUT_SEC,
            )
        except _UNAVAILABLE_EXCEPTIONS as exc:
            raise SandboxUnavailableError(f"БД песочницы недоступна: {exc}") from exc
    except _UNAVAILABLE_EXCEPTIONS as exc:
        raise SandboxUnavailableError(f"БД песочницы недоступна: {exc}") from exc


def _format_sandbox_error(exc: BaseException, prefix: str) -> str:
    if isinstance(exc, _DatabaseNotFoundError):
        return f"База данных «{exc.db_name}» не существует [{exc.sqlstate}]"
    sqlstate = extract_sqlstate(exc)
    msg = format_pg_error(exc, logger=logger)
    if prefix:
        msg = msg.replace(prefix, "")
    if sqlstate and f"[{sqlstate}]" not in msg:
        msg = f"{msg} [{sqlstate}]"
    return msg


def _serialize_cell(value: Any, prefix: str) -> Any:
    if value is None:
        return None
    if isinstance(value, str):
        return value.replace(prefix, "") if prefix else value
    if isinstance(value, (int, float, bool)):
        return value
    if isinstance(value, Decimal):
        return int(value) if value == value.to_integral_value() else float(value)
    if isinstance(value, (datetime, date)):
        return value.isoformat()
    if isinstance(value, (bytes, bytearray)):
        return value.decode("utf-8", errors="replace")
    return str(value).replace(prefix, "") if prefix else str(value)


def _decode_char(val: Any) -> str:
    if isinstance(val, (bytes, bytearray)):
        return val.decode("ascii", errors="replace")
    return str(val)


def _parse_guc_search_path(raw: str) -> List[str]:
    """Разбирает строку search_path из pg_db_role_setting с учётом кавычек."""
    items: List[str] = []
    i, n = 0, len(raw)
    while i < n:
        while i < n and raw[i] in " \t":
            i += 1
        if i >= n:
            break
        if raw[i] == '"':
            i += 1
            buf: List[str] = []
            while i < n:
                if raw[i] == '"':
                    if i + 1 < n and raw[i + 1] == '"':
                        buf.append('"')
                        i += 2
                        continue
                    i += 1
                    break
                buf.append(raw[i])
                i += 1
            items.append("".join(buf))
            while i < n and raw[i] != ",":
                i += 1
            i += 1
        else:
            j = raw.find(",", i)
            part = raw[i:] if j == -1 else raw[i:j]
            items.append(part.strip())
            if j == -1:
                break
            i = j + 1
    return items


def _format_guc_search_path(items: Sequence[str], prefix: str) -> str:
    out: List[str] = []
    for item in items:
        if any(ch in item for ch in (",", " ", "\t", '"')):
            out.append('"' + item.replace('"', '""') + '"')
        else:
            out.append(_strip_prefix(item, prefix))
    return ",".join(out)


def _split_format_type(fmt: str) -> Tuple[str, Optional[int]]:
    s = fmt.strip().lower()
    m = re.match(r"^(character varying|character)\((\d+)\)$", s)
    if m:
        return m.group(1), int(m.group(2))
    if s.startswith("timestamp(") and s.endswith("without time zone"):
        return "timestamp without time zone", None
    if s.startswith("timestamp(") and s.endswith("with time zone"):
        return "timestamp with time zone", None
    if s.startswith("numeric("):
        return "numeric", None
    return s, None


def _matches_pg_columns(got: Any, expected: Any, serial_cols: Set[str]) -> bool:
    if not isinstance(got, list) or not isinstance(expected, list):
        return got == expected
    if len(got) != len(expected):
        return False
    for g, e in zip(got, expected):
        if not (isinstance(g, list) and isinstance(e, list) and len(g) == 5 and len(e) == 5):
            if g != e:
                return False
            continue
        g_name, g_type, g_len, g_nn, g_def = g
        e_name, e_type, e_len, e_nn, e_def = e
        if str(g_name).lower() != str(e_name).lower():
            return False
        if not types_compatible(g_type, e_type):
            return False
        if g_len != e_len:
            return False
        if g_nn != e_nn:
            return False
        if g_def != e_def:
            if g_def and not e_def and str(g_name).lower() in serial_cols:
                continue
            return False
    return True


def _coerce_param(val: Any, col_type: str) -> Any:
    if val is None or not isinstance(val, str):
        return val
    base = col_type.lower()
    if base == "date":
        return date.fromisoformat(val)
    if base.startswith("timestamp"):
        return datetime.fromisoformat(val)
    return val


def _default_kind_from_expr(expr: Optional[str]) -> str:
    if expr is None:
        return "нет"
    low = expr.lower()
    if any(w in low for w in _DEFAULT_TIME_FUNCS):
        return "текущий момент"
    if "nextval" in low:
        return "счётчик"
    return "постоянное значение"


# =====================================================================
#  Выполнение сценариев (обычный ROLLBACK и одноразовая БД для 3.2)
# =====================================================================

async def _safe_close(conn: Optional[asyncpg.Connection]) -> None:
    if conn is None:
        return
    try:
        await conn.close()
    except Exception:
        logger.warning("Failed to close sandbox connection cleanly", exc_info=True)


async def _setup_sandbox_role(
    conn: asyncpg.Connection,
    owner_role: str,
    pub_probe: str,
    *,
    use_creator_role: bool = True,
) -> None:
    await conn.execute(f"SET LOCAL statement_timeout = {_STATEMENT_TIMEOUT_MS}")
    await conn.execute(f"SET LOCAL lock_timeout = {_LOCK_TIMEOUT_MS}")
    await conn.execute(
        f"CREATE ROLE {_quote_ident(owner_role)} "
        "NOLOGIN CREATEROLE NOSUPERUSER NOCREATEDB NOBYPASSRLS NOREPLICATION"
    )
    await conn.execute(
        f"CREATE ROLE {_quote_ident(pub_probe)} "
        "NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS NOREPLICATION"
    )
    if use_creator_role:
        await conn.execute(
            f"GRANT {_quote_ident(_CREATOR_ROLE)} TO {_quote_ident(owner_role)}"
        )
    await conn.execute(
        f"GRANT {_quote_ident(owner_role)} TO {_quote_ident(_RUNNER_ROLE)}"
    )


def _prepare_rewritten_batches(
    setup_sqls: Sequence[str],
    student_sql: str,
    post_sqls: Sequence[str],
    prefix: str,
    expected_db: str,
    temp_db: Optional[str] = None,
) -> Tuple[List[str], List[str], List[str]]:
    setup_stmts = [s for raw in setup_sqls for s in _split_statements(raw)]
    student_stmts = _split_statements(student_sql)
    post_stmts = [s for raw in post_sqls for s in _split_statements(raw)]
    known_schemas = _collect_known_schemas(setup_stmts + student_stmts + post_stmts, prefix)

    rw_setup = [_rewrite_statement(s, prefix, known_schemas, expected_db, temp_db) for s in setup_stmts]
    rw_student = [_rewrite_statement(s, prefix, known_schemas, expected_db, temp_db) for s in student_stmts]
    rw_post = [_rewrite_statement(s, prefix, known_schemas, expected_db, temp_db) for s in post_stmts]
    return rw_setup, rw_student, rw_post


async def _cleanup_temp_db_and_roles(dsn: str, temp_db: str, prefix: str) -> None:
    cleanup_conn: Optional[asyncpg.Connection] = None
    try:
        cleanup_conn = await _connect(dsn)
        await cleanup_conn.execute(f"DROP DATABASE IF EXISTS {_quote_ident(temp_db)} WITH (FORCE)")
        role_rows = await cleanup_conn.fetch(
            "SELECT rolname FROM pg_roles WHERE starts_with(rolname, $1)",
            prefix,
        )
        for rr in role_rows:
            await cleanup_conn.execute(f"DROP ROLE IF EXISTS {_quote_ident(rr['rolname'])}")
    except Exception:
        logger.exception("Failed to clean up temporary sandbox DB %s / prefix %s", temp_db, prefix)
    finally:
        await _safe_close(cleanup_conn)


# =====================================================================
#  Публичный режим /run
# =====================================================================

async def _execute_run_statements(
    conn: asyncpg.Connection,
    rw_setup: Sequence[str],
    rw_student: Sequence[str],
    owner_role: Optional[str],
    prefix: str,
) -> Dict[str, Any]:
    if owner_role is not None:
        await conn.execute(f"SET LOCAL ROLE {_quote_ident(owner_role)}")
    for stmt in rw_setup:
        await conn.execute(stmt)

    executed_tags: List[str] = []
    last_select_result: Optional[Dict[str, Any]] = None
    last_was_select = False

    for stmt in rw_student:
        prepared = await conn.prepare(stmt)
        attrs = prepared.get_attributes()
        if attrs:
            rows = await prepared.fetch()
            columns = [a.name for a in attrs]
            data = [[_serialize_cell(val, prefix) for val in row] for row in rows]
            last_select_result = {
                "columns": columns,
                "data": data,
                "row_count": len(data),
            }
            last_was_select = True
            tag = prepared.get_statusmsg() or "SELECT"
        else:
            tag = await conn.execute(stmt)
            last_was_select = False
        executed_tags.append((tag or "OK").replace(prefix, ""))

    if last_was_select and last_select_result is not None:
        return last_select_result
    if len(executed_tags) == 1:
        return {
            "columns": ["Статус операции"],
            "data": [[f"Команда успешно выполнена: {executed_tags[0]}"]],
            "row_count": 1,
        }
    return {
        "columns": ["Статус операции"],
        "data": [[f"Команда {idx} выполнена: {tag}"] for idx, tag in enumerate(executed_tags, 1)],
        "row_count": len(executed_tags),
    }


async def run_ddl(
    sql_query: str,
    expected_result: Dict[str, Any],
    dsn: Optional[str] = None,
) -> Dict[str, Any]:
    """Выполняет DDL/DCL/DML скрипт в изолированной rollback-песочнице PostgreSQL."""
    raw_sql = (sql_query or "").strip()
    if not raw_sql:
        raise HTTPException(status_code=400, detail="Пустой запрос")

    db_mode = _is_db_settings_mode(expected_result)
    try:
        _validate_sandbox_sql(raw_sql, db_mode=db_mode)
    except _SandboxSafetyError as exc:
        raise HTTPException(
            status_code=400,
            detail=f"Запрещенная операция в песочнице: {exc}",
        )

    if not _split_statements(raw_sql):
        raise HTTPException(status_code=400, detail="Пустой запрос")

    plain_dsn = _normalize_dsn(dsn)
    expected_db = expected_result.get("database", "quest_sandbox")
    token = secrets.token_hex(4)
    prefix = f"sbx_{token}_"
    owner_role = f"{prefix}uzel"
    pub_probe = f"{prefix}public_probe"

    if db_mode:
        temp_db = f"sbx_{token}"
        try:
            rw_setup, rw_student, _ = _prepare_rewritten_batches(
                expected_result.get("setup", []),
                raw_sql,
                [],
                prefix,
                expected_db,
                temp_db=temp_db,
            )
        except _DatabaseNotFoundError as exc:
            raise HTTPException(status_code=400, detail=_format_sandbox_error(exc, prefix))

        await _ensure_sandbox_roles(plain_dsn)
        admin_conn = await _connect(plain_dsn)
        work_conn: Optional[asyncpg.Connection] = None
        try:
            await admin_conn.execute(
                f"CREATE DATABASE {_quote_ident(temp_db)} OWNER {_quote_ident(_RUNNER_ROLE)}"
            )
            work_conn = await _connect_runner(plain_dsn, database=temp_db)
            tx = work_conn.transaction()
            await tx.start()
            try:
                await work_conn.execute(f"SET LOCAL statement_timeout = {_STATEMENT_TIMEOUT_MS}")
                await work_conn.execute(f"SET LOCAL lock_timeout = {_LOCK_TIMEOUT_MS}")
                return await _execute_run_statements(work_conn, rw_setup, rw_student, None, prefix)
            finally:
                await tx.rollback()
        except asyncpg.PostgresError as exc:
            raise HTTPException(status_code=400, detail=_format_sandbox_error(exc, prefix))
        finally:
            await _safe_close(work_conn)
            await _safe_close(admin_conn)
            await _cleanup_temp_db_and_roles(plain_dsn, temp_db, prefix)

    try:
        rw_setup, rw_student, _ = _prepare_rewritten_batches(
            expected_result.get("setup", []),
            raw_sql,
            [],
            prefix,
            expected_db,
            temp_db=None,
        )
    except _DatabaseNotFoundError as exc:
        raise HTTPException(status_code=400, detail=_format_sandbox_error(exc, prefix))

    conn = await _connect_runner(plain_dsn)
    try:
        tx = conn.transaction()
        await tx.start()
        try:
            await _setup_sandbox_role(conn, owner_role, pub_probe, use_creator_role=True)
            return await _execute_run_statements(conn, rw_setup, rw_student, owner_role, prefix)
        finally:
            await tx.rollback()
    except asyncpg.PostgresError as exc:
        raise HTTPException(status_code=400, detail=_format_sandbox_error(exc, prefix))
    finally:
        await _safe_close(conn)


# =====================================================================
#  Нативные пробы каталогов и SAVEPOINT-проверки
# =====================================================================

async def _resolve_table(
    conn: asyncpg.Connection,
    raw_table: str,
    prefix: str,
    *,
    relkinds: Optional[Tuple[str, ...]] = None,
) -> Optional[Tuple[int, str, str, bool, bool]]:
    if "." in raw_table:
        schema, tbl = raw_table.split(".", 1)
    else:
        schema, tbl = "public", raw_table
    pg_schema = _map_schema_name(schema, prefix)
    if relkinds is not None:
        row = await conn.fetchrow(
            """
            SELECT c.oid, n.nspname, c.relname, c.relrowsecurity, c.relforcerowsecurity
            FROM pg_class c
            JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = $1 AND c.relname = $2 AND c.relkind::text = ANY($3::text[])
            """,
            pg_schema,
            tbl.lower(),
            list(relkinds),
        )
    else:
        row = await conn.fetchrow(
            """
            SELECT c.oid, n.nspname, c.relname, c.relrowsecurity, c.relforcerowsecurity
            FROM pg_class c
            JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = $1 AND c.relname = $2
            """,
            pg_schema,
            tbl.lower(),
        )
    if row is None:
        return None
    return (
        int(row["oid"]),
        str(row["nspname"]),
        str(row["relname"]),
        bool(row["relrowsecurity"]),
        bool(row["relforcerowsecurity"]),
    )


async def _resolve_grantee_oid(
    conn: asyncpg.Connection,
    grantee: str,
    prefix: str,
    owner_role: str,
) -> Optional[int]:
    if grantee == "PUBLIC":
        return 0
    role_name = owner_role if grantee == "owner" else f"{prefix}{grantee.lower()}"
    oid = await conn.fetchval("SELECT oid FROM pg_roles WHERE rolname = $1", role_name)
    return int(oid) if oid is not None else None


def _resolve_role_for_priv(grantee: str, prefix: str, owner_role: str, pub_probe: str) -> str:
    if grantee == "PUBLIC":
        return pub_probe
    if grantee == "owner":
        return owner_role
    return f"{prefix}{grantee.lower()}"


async def _role_exists(conn: asyncpg.Connection, role_name: str) -> bool:
    return bool(await conn.fetchval("SELECT 1 FROM pg_roles WHERE rolname = $1", role_name))


async def _run_probe(
    conn: asyncpg.Connection,
    name: str,
    args: Dict[str, Any],
    prefix: str,
    owner_role: str,
    pub_probe: str,
) -> Tuple[Any, Set[str]]:
    """Возвращает (результат_пробы, множество_serial_столбцов_для_columns)."""
    serial_cols: Set[str] = set()

    if name == "schema_exists":
        pg_schema = _map_schema_name(args["name"], prefix)
        exists = await conn.fetchval(
            "SELECT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = $1)",
            pg_schema,
        )
        return bool(exists), serial_cols

    if name == "db_settings":
        row = await conn.fetchrow(
            """
            SELECT s.setconfig
            FROM pg_db_role_setting s
            JOIN pg_database d ON d.oid = s.setdatabase
            WHERE d.datname = current_database() AND s.setrole = 0
            """
        )
        settings_dict: Dict[str, str] = {}
        if row and row["setconfig"]:
            for entry in row["setconfig"]:
                if "=" not in entry:
                    continue
                k, v = entry.split("=", 1)
                key = k.strip().lower()
                if key == "search_path":
                    parsed = _parse_guc_search_path(v)
                    settings_dict[key] = _format_guc_search_path(parsed, prefix)
                else:
                    settings_dict[key] = v
        # Сверяем реальное поведение новой сессии по timezone и current_schemas(false)
        if "timezone" in settings_dict:
            active_tz = await conn.fetchval("SHOW timezone")
            if str(active_tz).lower() != settings_dict["timezone"].lower():
                settings_dict["timezone"] = str(active_tz)
        if "search_path" in settings_dict:
            active_schemas = list(await conn.fetchval("SELECT current_schemas(false)") or [])
            expected_elems = [e for e in _parse_guc_search_path(settings_dict["search_path"]) if e]
            if any("," in e or any(ch.isspace() for ch in e) for e in expected_elems):
                # Одноэлементный литерал вроде 'podpolye, public' не разбивается PostgreSQL на схемы
                if not all(e in active_schemas for e in expected_elems):
                    raise _ProbeError(
                        f"search_path указан одной строкой ({settings_dict['search_path']}) "
                        f"и не активировал схемы (active={[_strip_prefix(s, prefix) for s in active_schemas]})"
                    )
            else:
                expected_pg = [
                    _map_schema_name(e, prefix)
                    for e in expected_elems
                    if e.lower() != "$user"
                ]
                for es in expected_pg:
                    exists = await conn.fetchval(
                        "SELECT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = $1)",
                        es,
                    )
                    if exists and es not in active_schemas:
                        raise _ProbeError(f"search_path не активировал схему {_strip_prefix(es, prefix)}")
        return sorted([k, v] for k, v in settings_dict.items()), serial_cols

    if name == "columns":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        rows = await conn.fetch(
            """
            SELECT a.attname,
                   format_type(a.atttypid, a.atttypmod) AS fmt_type,
                   a.attnotnull,
                   a.atthasdef,
                   a.attidentity,
                   pg_get_expr(ad.adbin, ad.adrelid) AS def_expr
            FROM pg_attribute a
            LEFT JOIN pg_attrdef ad ON ad.adrelid = a.attrelid AND ad.adnum = a.attnum
            WHERE a.attrelid = $1 AND a.attnum > 0 AND NOT a.attisdropped
            ORDER BY a.attnum
            """,
            tbl[0],
        )
        out = []
        for r in rows:
            base_type, length = _split_format_type(r["fmt_type"])
            def_expr = r["def_expr"]
            ident = _decode_char(r["attidentity"])
            if (def_expr and "nextval(" in def_expr.lower()) or ident in ("a", "d"):
                serial_cols.add(str(r["attname"]).lower())
            out.append([str(r["attname"]), base_type, length, bool(r["attnotnull"]), bool(r["atthasdef"])])
        return out, serial_cols

    if name == "primary_key":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        rows = await conn.fetch(
            """
            SELECT a.attname
            FROM pg_constraint con
            CROSS JOIN LATERAL unnest(con.conkey) WITH ORDINALITY AS k(attnum, ord)
            JOIN pg_attribute a ON a.attrelid = con.conrelid AND a.attnum = k.attnum
            WHERE con.conrelid = $1 AND con.contype = 'p'
            ORDER BY k.ord
            """,
            tbl[0],
        )
        return [str(r["attname"]) for r in rows], serial_cols

    if name == "foreign_keys":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        rows = await conn.fetch(
            """
            SELECT con.oid,
                   con.confdeltype,
                   rn.nspname AS ref_schema,
                   rc.relname AS ref_table,
                   (SELECT string_agg(a.attname, ',' ORDER BY k.ord)
                    FROM unnest(con.conkey) WITH ORDINALITY AS k(attnum, ord)
                    JOIN pg_attribute a ON a.attrelid = con.conrelid AND a.attnum = k.attnum) AS cols,
                   (SELECT string_agg(ra.attname, ',' ORDER BY rk.ord)
                    FROM unnest(con.confkey) WITH ORDINALITY AS rk(attnum, ord)
                    JOIN pg_attribute ra ON ra.attrelid = con.confrelid AND ra.attnum = rk.attnum) AS ref_cols
            FROM pg_constraint con
            JOIN pg_class rc ON rc.oid = con.confrelid
            JOIN pg_namespace rn ON rn.oid = rc.relnamespace
            WHERE con.conrelid = $1 AND con.contype = 'f'
            """,
            tbl[0],
        )
        out = []
        for r in rows:
            del_code = _decode_char(r["confdeltype"])
            action = _CONF_DELTYPE_MAP.get(del_code, del_code)
            ref_q = f"{_strip_prefix(str(r['ref_schema']), prefix)}.{r['ref_table']}"
            out.append([str(r["cols"]), ref_q, str(r["ref_cols"]), _on_delete_ru(action)])
        return sorted(out), serial_cols

    if name == "uniques":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        con_rows = await conn.fetch(
            """
            SELECT (SELECT string_agg(a.attname, ',' ORDER BY k.ord)
                    FROM unnest(con.conkey) WITH ORDINALITY AS k(attnum, ord)
                    JOIN pg_attribute a ON a.attrelid = con.conrelid AND a.attnum = k.attnum) AS cols
            FROM pg_constraint con
            WHERE con.conrelid = $1 AND con.contype = 'u'
            """,
            tbl[0],
        )
        idx_rows = await conn.fetch(
            """
            SELECT (SELECT string_agg(
                        CASE WHEN k.attnum > 0 THEN a.attname
                             ELSE pg_get_indexdef(i.indexrelid, k.ord::int, true) END,
                        ',' ORDER BY k.ord
                    )
                    FROM unnest(i.indkey::int2[]) WITH ORDINALITY AS k(attnum, ord)
                    LEFT JOIN pg_attribute a ON a.attrelid = i.indrelid AND a.attnum = k.attnum AND k.attnum > 0) AS cols
            FROM pg_index i
            WHERE i.indrelid = $1 AND i.indisunique AND NOT i.indisprimary AND i.indpred IS NULL
            """,
            tbl[0],
        )
        keys = {str(r["cols"]) for r in con_rows if r["cols"]}
        keys |= {str(r["cols"]) for r in idx_rows if r["cols"]}
        return sorted(keys), serial_cols

    if name == "accepts":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        col_types = {
            str(r["attname"]): str(r["fmt_type"])
            for r in await conn.fetch(
                """
                SELECT attname, format_type(atttypid, atttypmod) AS fmt_type
                FROM pg_attribute
                WHERE attrelid = $1 AND attnum > 0 AND NOT attisdropped
                """,
                tbl[0],
            )
        }
        qualified = f"{_quote_ident(tbl[1])}.{_quote_ident(tbl[2])}"
        results = []
        for case in args["cases"]:
            row_map = case["row"]
            cols = list(row_map.keys())
            cols_sql = ", ".join(_quote_ident(c) for c in cols)
            placeholders = ", ".join(f"${i}" for i in range(1, len(cols) + 1))
            await conn.execute("SAVEPOINT sbx_accept")
            accepted = False
            try:
                await conn.execute(f"SET LOCAL ROLE {_quote_ident(owner_role)}")
                params = [_coerce_param(row_map[c], col_types.get(c, "")) for c in cols]
                await conn.execute(
                    f"INSERT INTO {qualified} ({cols_sql}) VALUES ({placeholders})",
                    *params,
                )
                accepted = True
            except (asyncpg.PostgresError, asyncpg.DataError, ValueError, TypeError):
                accepted = False
            finally:
                await conn.execute("ROLLBACK TO SAVEPOINT sbx_accept")
                await conn.execute("RELEASE SAVEPOINT sbx_accept")
            results.append([case["label"], accepted])
        return results, serial_cols

    if name == "delete_allowed":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        col = str(args["column"])
        col_type = await conn.fetchval(
            """
            SELECT format_type(atttypid, atttypmod)
            FROM pg_attribute
            WHERE attrelid = $1 AND attname = $2 AND attnum > 0 AND NOT attisdropped
            """,
            tbl[0],
            col,
        )
        qualified = f"{_quote_ident(tbl[1])}.{_quote_ident(tbl[2])}"
        await conn.execute("SAVEPOINT sbx_del")
        allowed = False
        try:
            await conn.execute(f"SET LOCAL ROLE {_quote_ident(owner_role)}")
            param = _coerce_param(args["value"], str(col_type or ""))
            await conn.execute(
                f"DELETE FROM {qualified} WHERE {_quote_ident(col)} = $1",
                param,
            )
            allowed = True
        except asyncpg.PostgresError:
            allowed = False
        finally:
            await conn.execute("ROLLBACK TO SAVEPOINT sbx_del")
            await conn.execute("RELEASE SAVEPOINT sbx_del")
        return allowed, serial_cols

    if name == "rows":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        cols = args["columns"]
        cols_sql = ", ".join(_quote_ident(c) for c in cols)
        order_by = _quote_ident(args["order_by"])
        qualified = f"{_quote_ident(tbl[1])}.{_quote_ident(tbl[2])}"
        await conn.execute("SAVEPOINT sbx_read")
        try:
            await conn.execute(f"SET LOCAL ROLE {_quote_ident(owner_role)}")
            fetched = await conn.fetch(f"SELECT {cols_sql} FROM {qualified} ORDER BY {order_by}")
        except asyncpg.PostgresError as exc:
            raise _ProbeError(_format_sandbox_error(exc, prefix)) from exc
        finally:
            await conn.execute("ROLLBACK TO SAVEPOINT sbx_read")
            await conn.execute("RELEASE SAVEPOINT sbx_read")
        return [[_serialize_cell(r[c], prefix) for c in cols] for r in fetched], serial_cols

    if name == "rows_filled":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        col = _quote_ident(args["column"])
        qualified = f"{_quote_ident(tbl[1])}.{_quote_ident(tbl[2])}"
        await conn.execute("SAVEPOINT sbx_filled")
        try:
            await conn.execute(f"SET LOCAL ROLE {_quote_ident(owner_role)}")
            stat = await conn.fetchrow(f"SELECT COUNT(*) AS total, COUNT({col}) AS filled FROM {qualified}")
        except asyncpg.PostgresError as exc:
            raise _ProbeError(_format_sandbox_error(exc, prefix)) from exc
        finally:
            await conn.execute("ROLLBACK TO SAVEPOINT sbx_filled")
            await conn.execute("RELEASE SAVEPOINT sbx_filled")
        return bool(stat and stat["total"] > 0 and stat["total"] == stat["filled"]), serial_cols

    if name == "indexes":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return [], serial_cols
        rows = await conn.fetch(
            """
            SELECT i.indisunique,
                   am.amname,
                   (i.indpred IS NOT NULL) AS is_partial,
                   (SELECT string_agg(
                        CASE WHEN k.attnum > 0 THEN a.attname
                             ELSE pg_get_indexdef(i.indexrelid, k.ord::int, true) END,
                        ',' ORDER BY k.ord
                    )
                    FROM unnest(i.indkey::int2[]) WITH ORDINALITY AS k(attnum, ord)
                    LEFT JOIN pg_attribute a ON a.attrelid = i.indrelid AND a.attnum = k.attnum AND k.attnum > 0) AS cols
            FROM pg_index i
            JOIN pg_class ic ON ic.oid = i.indexrelid
            JOIN pg_am am ON am.oid = ic.relam
            WHERE i.indrelid = $1
              AND NOT i.indisprimary
              AND NOT EXISTS (
                  SELECT 1 FROM pg_constraint con
                  WHERE con.conindid = i.indexrelid AND con.contype IN ('p', 'u')
              )
            """,
            tbl[0],
        )
        return sorted(
            [str(r["cols"] or ""), bool(r["indisunique"]), str(r["amname"]), bool(r["is_partial"])]
            for r in rows
        ), serial_cols

    if name == "view_shape":
        tbl = await _resolve_table(conn, args["name"], prefix, relkinds=("v", "m"))
        exists = tbl is not None
        view_def = ""
        if tbl is not None:
            raw_def = str(await conn.fetchval("SELECT pg_get_viewdef($1::oid, true)", tbl[0]) or "")
            view_def = raw_def.lower().replace(prefix.lower(), "")
        out = [["существует", exists]]
        for token in args.get("mentions", []):
            out.append([f"упоминает {token}", token.lower() in view_def])
        return out, serial_cols

    if name == "view_columns":
        tbl = await _resolve_table(conn, args["name"], prefix, relkinds=("v", "m"))
        if tbl is None:
            return None, serial_cols
        rows = await conn.fetch(
            """
            SELECT attname
            FROM pg_attribute
            WHERE attrelid = $1 AND attnum > 0 AND NOT attisdropped
            ORDER BY attnum
            """,
            tbl[0],
        )
        return [str(r["attname"]) for r in rows], serial_cols

    if name == "roles":
        out = []
        for rname in args["names"]:
            pg_role = f"{prefix}{rname.lower()}"
            row = await conn.fetchrow(
                """
                SELECT rolcanlogin, rolsuper, rolcreaterole, rolcreatedb, rolbypassrls
                FROM pg_roles
                WHERE rolname = $1
                """,
                pg_role,
            )
            if row is None:
                out.append([rname, None, None])
            else:
                priv = bool(row["rolsuper"] or row["rolcreaterole"] or row["rolcreatedb"] or row["rolbypassrls"])
                out.append([rname, bool(row["rolcanlogin"]), priv])
        return out, serial_cols

    if name == "all_roles":
        rows = await conn.fetch(
            """
            SELECT rolname
            FROM pg_roles
            WHERE starts_with(rolname, $1) AND rolname <> $2 AND rolname <> $3
            ORDER BY rolname
            """,
            prefix,
            owner_role,
            pub_probe,
        )
        return sorted(_strip_prefix(str(r["rolname"]), prefix) for r in rows), serial_cols

    if name == "all_memberships":
        rows = await conn.fetch(
            """
            SELECT m.rolname AS member_name, r.rolname AS role_name
            FROM pg_auth_members am
            JOIN pg_roles m ON m.oid = am.member
            JOIN pg_roles r ON r.oid = am.roleid
            WHERE starts_with(m.rolname, $1) AND starts_with(r.rolname, $1)
              AND m.rolname NOT IN ($2, $3)
              AND r.rolname NOT IN ($2, $3)
            """,
            prefix,
            owner_role,
            pub_probe,
        )
        return sorted(
            [_strip_prefix(str(r["member_name"]), prefix), _strip_prefix(str(r["role_name"]), prefix)]
            for r in rows
        ), serial_cols

    if name == "member_of":
        pg_member = f"{prefix}{args['member'].lower()}"
        rows = await conn.fetch(
            """
            SELECT r.rolname AS role_name
            FROM pg_auth_members am
            JOIN pg_roles m ON m.oid = am.member
            JOIN pg_roles r ON r.oid = am.roleid
            WHERE m.rolname = $1 AND starts_with(r.rolname, $2) AND r.rolname NOT IN ($3, $4)
            """,
            pg_member,
            prefix,
            owner_role,
            pub_probe,
        )
        return sorted(_strip_prefix(str(r["role_name"]), prefix) for r in rows), serial_cols

    if name == "member_admin":
        pg_member = f"{prefix}{args['member'].lower()}"
        rows = await conn.fetch(
            """
            SELECT r.rolname AS role_name, am.admin_option
            FROM pg_auth_members am
            JOIN pg_roles m ON m.oid = am.member
            JOIN pg_roles r ON r.oid = am.roleid
            WHERE m.rolname = $1 AND starts_with(r.rolname, $2) AND r.rolname NOT IN ($3, $4)
            """,
            pg_member,
            prefix,
            owner_role,
            pub_probe,
        )
        return sorted(
            [_strip_prefix(str(r["role_name"]), prefix), bool(r["admin_option"])]
            for r in rows
        ), serial_cols

    if name == "default_kind":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        out = []
        for cname in args["columns"]:
            row = await conn.fetchrow(
                """
                SELECT a.atthasdef, pg_get_expr(ad.adbin, ad.adrelid) AS def_expr
                FROM pg_attribute a
                LEFT JOIN pg_attrdef ad ON ad.adrelid = a.attrelid AND ad.adnum = a.attnum
                WHERE a.attrelid = $1 AND a.attname = $2 AND a.attnum > 0 AND NOT a.attisdropped
                """,
                tbl[0],
                cname,
            )
            if row is None:
                out.append([cname, "столбца нет"])
            elif not row["atthasdef"]:
                out.append([cname, "нет"])
            else:
                out.append([cname, _default_kind_from_expr(row["def_expr"])])
        return out, serial_cols

    if name == "column_grants_all":
        tbl = await _resolve_table(conn, args["table"], prefix)
        grantee_oid = await _resolve_grantee_oid(conn, args["grantee"], prefix, owner_role)
        if tbl is None or grantee_oid is None:
            return [], serial_cols
        rows = await conn.fetch(
            """
            SELECT a.attname, ac.privilege_type, ac.is_grantable
            FROM pg_attribute a
            CROSS JOIN LATERAL aclexplode(a.attacl) ac
            WHERE a.attrelid = $1 AND a.attnum > 0 AND NOT a.attisdropped
              AND ac.grantee = $2
            """,
            tbl[0],
            grantee_oid,
        )
        return sorted(
            [str(r["attname"]), str(r["privilege_type"]), bool(r["is_grantable"])]
            for r in rows
        ), serial_cols

    if name == "schema_privs":
        pg_schema = _map_schema_name(args["schema"], prefix)
        grantee_oid = await _resolve_grantee_oid(conn, args["grantee"], prefix, owner_role)
        if grantee_oid is None:
            return [], serial_cols
        rows = await conn.fetch(
            """
            SELECT ac.privilege_type
            FROM pg_namespace n
            CROSS JOIN LATERAL aclexplode(n.nspacl) ac
            WHERE n.nspname = $1 AND ac.grantee = $2
            """,
            pg_schema,
            grantee_oid,
        )
        return sorted(str(r["privilege_type"]) for r in rows), serial_cols

    if name == "direct_table_grants":
        tbl = await _resolve_table(conn, args["table"], prefix)
        grantee_oid = await _resolve_grantee_oid(conn, args["grantee"], prefix, owner_role)
        if tbl is None or grantee_oid is None:
            return [], serial_cols
        rows = await conn.fetch(
            """
            SELECT ac.privilege_type
            FROM pg_class c
            CROSS JOIN LATERAL aclexplode(c.relacl) ac
            WHERE c.oid = $1 AND ac.grantee = $2
            """,
            tbl[0],
            grantee_oid,
        )
        return sorted(str(r["privilege_type"]) for r in rows), serial_cols

    if name == "has_privs":
        tbl = await _resolve_table(conn, args["table"], prefix)
        pg_role = _resolve_role_for_priv(args["grantee"], prefix, owner_role, pub_probe)
        exists = tbl is not None and await _role_exists(conn, pg_role)
        out = []
        for priv in args["privs"]:
            if not exists:
                out.append([priv, False])
            else:
                has_p = await conn.fetchval(
                    "SELECT has_table_privilege($1, $2::oid, $3)",
                    pg_role,
                    tbl[0],
                    priv,
                )
                out.append([priv, bool(has_p)])
        return out, serial_cols

    if name == "privs_matrix":
        tbl = await _resolve_table(conn, args["table"], prefix)
        out = []
        for g in args["grantees"]:
            pg_role = _resolve_role_for_priv(g, prefix, owner_role, pub_probe)
            exists = tbl is not None and await _role_exists(conn, pg_role)
            for priv in args["privs"]:
                if not exists:
                    out.append([g, priv, False])
                else:
                    has_p = await conn.fetchval(
                        "SELECT has_table_privilege($1, $2::oid, $3)",
                        pg_role,
                        tbl[0],
                        priv,
                    )
                    out.append([g, priv, bool(has_p)])
        return out, serial_cols

    if name == "can_read_columns":
        tbl = await _resolve_table(conn, args["table"], prefix)
        pg_role = _resolve_role_for_priv(args["grantee"], prefix, owner_role, pub_probe)
        exists = tbl is not None and await _role_exists(conn, pg_role)
        out = []
        for col in args["columns"]:
            if not exists:
                out.append([col, False])
            else:
                try:
                    has_c = await conn.fetchval(
                        "SELECT has_column_privilege($1, $2::oid, $3, 'SELECT')",
                        pg_role,
                        tbl[0],
                        col,
                    )
                    out.append([col, bool(has_c)])
                except (asyncpg.UndefinedColumnError, asyncpg.UndefinedTableError):
                    out.append([col, False])
                except asyncpg.PostgresError as exc:
                    raise _ProbeError(_format_sandbox_error(exc, prefix)) from exc
        return out, serial_cols

    if name == "default_privs":
        pg_schema = _map_schema_name(args["schema"], prefix)
        target_name = args.get("for_role", "owner")
        pg_target = owner_role if target_name == "owner" else f"{prefix}{target_name.lower()}"
        target_oid = await conn.fetchval("SELECT oid FROM pg_roles WHERE rolname = $1", pg_target)
        if target_oid is None:
            return [], serial_cols
        rows = await conn.fetch(
            """
            SELECT d.defaclobjtype,
                   CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END AS grantee,
                   a.privilege_type
            FROM pg_default_acl d
            JOIN pg_namespace n ON n.oid = d.defaclnamespace
            CROSS JOIN LATERAL aclexplode(d.defaclacl) a
            WHERE n.nspname = $1 AND d.defaclrole = $2
            """,
            pg_schema,
            int(target_oid),
        )
        return sorted(
            [
                _decode_char(r["defaclobjtype"]),
                "PUBLIC" if r["grantee"] == "PUBLIC" else _strip_prefix(str(r["grantee"]), prefix),
                str(r["privilege_type"]),
            ]
            for r in rows
        ), serial_cols

    if name == "rls":
        tbl = await _resolve_table(conn, args["table"], prefix)
        return (None if tbl is None else [tbl[3], tbl[4]]), serial_cols

    if name == "policies":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return [], serial_cols
        rows = await conn.fetch(
            """
            SELECT policyname, cmd, roles
            FROM pg_policies
            WHERE schemaname = $1 AND tablename = $2
            """,
            tbl[1],
            tbl[2],
        )
        out = []
        for r in rows:
            role_list = sorted(
                "PUBLIC" if str(rn).lower() == "public" else _strip_prefix(str(rn), prefix)
                for rn in (r["roles"] or [])
            )
            out.append([str(r["policyname"]), str(r["cmd"]), ",".join(role_list)])
        return sorted(out), serial_cols

    if name == "visible_rows":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return None, serial_cols
        pg_role = _resolve_role_for_priv(args["role"], prefix, owner_role, pub_probe)
        if not await _role_exists(conn, pg_role):
            raise _ProbeError(f"роли «{args['role']}» не существует")
        cols = args["columns"]
        cols_sql = ", ".join(_quote_ident(c) for c in cols)
        order_col = args.get("order_by", cols[0])
        qualified = f"{_quote_ident(tbl[1])}.{_quote_ident(tbl[2])}"
        await conn.execute("SAVEPOINT sbx_vis")
        try:
            if pg_role != owner_role:
                await conn.execute(
                    f"GRANT {_quote_ident(pg_role)} TO {_quote_ident(_RUNNER_ROLE)}"
                )
            await conn.execute(f"SET LOCAL ROLE {_quote_ident(pg_role)}")
            fetched = await conn.fetch(
                f"SELECT {cols_sql} FROM {qualified} ORDER BY {_quote_ident(order_col)}"
            )
            return [[_serialize_cell(r[c], prefix) for c in cols] for r in fetched], serial_cols
        except asyncpg.PostgresError as exc:
            raise _ProbeError(
                f"не удалось прочитать строки от имени роли «{args['role']}»: "
                f"{_format_sandbox_error(exc, prefix)}"
            ) from exc
        finally:
            await conn.execute("ROLLBACK TO SAVEPOINT sbx_vis")
            await conn.execute("RELEASE SAVEPOINT sbx_vis")

    if name == "grantable":
        tbl = await _resolve_table(conn, args["table"], prefix)
        grantee_oid = await _resolve_grantee_oid(conn, args["grantee"], prefix, owner_role)
        if tbl is None or grantee_oid is None:
            return [], serial_cols
        rows = await conn.fetch(
            """
            SELECT ac.privilege_type, ac.is_grantable
            FROM pg_class c
            CROSS JOIN LATERAL aclexplode(c.relacl) ac
            WHERE c.oid = $1 AND ac.grantee = $2
            """,
            tbl[0],
            grantee_oid,
        )
        return sorted([str(r["privilege_type"]), bool(r["is_grantable"])] for r in rows), serial_cols

    if name == "public_privs":
        tbl = await _resolve_table(conn, args["table"], prefix)
        if tbl is None:
            return [], serial_cols
        rows = await conn.fetch(
            """
            SELECT ac.privilege_type
            FROM pg_class c
            CROSS JOIN LATERAL aclexplode(c.relacl) ac
            WHERE c.oid = $1 AND ac.grantee = 0
            """,
            tbl[0],
        )
        return sorted(str(r["privilege_type"]) for r in rows), serial_cols

    raise _ProbeError(f"неизвестная проба «{name}»")


# =====================================================================
#  Дифференциальный снимок ACL (сравнение с эталоном correct_query)
# =====================================================================

async def _capture_acl_snapshot(
    conn: asyncpg.Connection,
    prefix: str,
    owner_role: str,
    pub_probe: str,
) -> Dict[str, Set[Tuple[Any, ...]]]:
    def norm_grantee(raw: str) -> str:
        if raw == "PUBLIC":
            return "PUBLIC"
        if raw == owner_role:
            return "owner"
        return _strip_prefix(raw, prefix)

    role_rows = await conn.fetch(
        """
        SELECT rolname, rolcanlogin, rolsuper, rolcreaterole, rolcreatedb, rolbypassrls
        FROM pg_roles
        WHERE starts_with(rolname, $1) AND rolname NOT IN ($2, $3)
        """,
        prefix,
        owner_role,
        pub_probe,
    )
    roles = {
        (
            _strip_prefix(str(r["rolname"]), prefix),
            bool(r["rolcanlogin"]),
            bool(r["rolsuper"]),
            bool(r["rolcreaterole"]),
            bool(r["rolcreatedb"]),
            bool(r["rolbypassrls"]),
        )
        for r in role_rows
    }

    mem_rows = await conn.fetch(
        """
        SELECT m.rolname AS member_name, r.rolname AS role_name, am.admin_option
        FROM pg_auth_members am
        JOIN pg_roles m ON m.oid = am.member
        JOIN pg_roles r ON r.oid = am.roleid
        WHERE starts_with(m.rolname, $1) AND starts_with(r.rolname, $1)
          AND m.rolname NOT IN ($2, $3)
          AND r.rolname NOT IN ($2, $3)
        """,
        prefix,
        owner_role,
        pub_probe,
    )
    memberships = {
        (
            _strip_prefix(str(r["member_name"]), prefix),
            _strip_prefix(str(r["role_name"]), prefix),
            bool(r["admin_option"]),
        )
        for r in mem_rows
    }

    schema_acl_rows = await conn.fetch(
        """
        SELECT n.nspname,
               CASE WHEN ac.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(ac.grantee) END AS grantee,
               ac.privilege_type,
               ac.is_grantable
        FROM pg_namespace n
        CROSS JOIN LATERAL aclexplode(n.nspacl) ac
        WHERE starts_with(n.nspname, $1)
        """,
        prefix,
    )
    schema_acl = {
        (
            _strip_prefix(str(r["nspname"]), prefix),
            norm_grantee(str(r["grantee"])),
            str(r["privilege_type"]),
            bool(r["is_grantable"]),
        )
        for r in schema_acl_rows
        if str(r["grantee"]) != owner_role
    }

    table_acl_rows = await conn.fetch(
        """
        SELECT n.nspname, c.relname,
               CASE WHEN ac.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(ac.grantee) END AS grantee,
               ac.privilege_type,
               ac.is_grantable
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        CROSS JOIN LATERAL aclexplode(c.relacl) ac
        WHERE starts_with(n.nspname, $1) AND c.relkind IN ('r', 'v', 'm', 'p', 'f')
        """,
        prefix,
    )
    table_acl = {
        (
            f"{_strip_prefix(str(r['nspname']), prefix)}.{r['relname']}",
            norm_grantee(str(r["grantee"])),
            str(r["privilege_type"]),
            bool(r["is_grantable"]),
        )
        for r in table_acl_rows
        if str(r["grantee"]) != owner_role
    }

    col_acl_rows = await conn.fetch(
        """
        SELECT n.nspname, c.relname, a.attname,
               CASE WHEN ac.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(ac.grantee) END AS grantee,
               ac.privilege_type,
               ac.is_grantable
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
        CROSS JOIN LATERAL aclexplode(a.attacl) ac
        WHERE starts_with(n.nspname, $1) AND c.relkind IN ('r', 'v', 'm', 'p', 'f')
        """,
        prefix,
    )
    col_acl = {
        (
            f"{_strip_prefix(str(r['nspname']), prefix)}.{r['relname']}",
            str(r["attname"]),
            norm_grantee(str(r["grantee"])),
            str(r["privilege_type"]),
            bool(r["is_grantable"]),
        )
        for r in col_acl_rows
        if str(r["grantee"]) != owner_role
    }

    dacl_rows = await conn.fetch(
        """
        SELECT n.nspname,
               pg_get_userbyid(d.defaclrole) AS for_role,
               d.defaclobjtype,
               CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END AS grantee,
               a.privilege_type,
               a.is_grantable
        FROM pg_default_acl d
        JOIN pg_namespace n ON n.oid = d.defaclnamespace
        CROSS JOIN LATERAL aclexplode(d.defaclacl) a
        WHERE starts_with(n.nspname, $1)
        """,
        prefix,
    )
    default_acl = {
        (
            _strip_prefix(str(r["nspname"]), prefix),
            norm_grantee(str(r["for_role"])),
            _decode_char(r["defaclobjtype"]),
            norm_grantee(str(r["grantee"])),
            str(r["privilege_type"]),
            bool(r["is_grantable"]),
        )
        for r in dacl_rows
    }

    rls_rows = await conn.fetch(
        """
        SELECT n.nspname, c.relname, c.relrowsecurity, c.relforcerowsecurity
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE starts_with(n.nspname, $1) AND c.relkind IN ('r', 'p')
        """,
        prefix,
    )
    rls_state = {
        (
            f"{_strip_prefix(str(r['nspname']), prefix)}.{r['relname']}",
            bool(r["relrowsecurity"]),
            bool(r["relforcerowsecurity"]),
        )
        for r in rls_rows
    }

    pol_rows = await conn.fetch(
        """
        SELECT schemaname, tablename, policyname, cmd, roles
        FROM pg_policies
        WHERE starts_with(schemaname, $1)
        """,
        prefix,
    )
    policies = {
        (
            f"{_strip_prefix(str(r['schemaname']), prefix)}.{r['tablename']}",
            str(r["policyname"]),
            str(r["cmd"]),
            ",".join(
                sorted(
                    "PUBLIC" if str(rn).lower() == "public" else _strip_prefix(str(rn), prefix)
                    for rn in (r["roles"] or [])
                )
            ),
        )
        for r in pol_rows
    }

    return {
        "roles": roles,
        "memberships": memberships,
        "schema_acl": schema_acl,
        "table_acl": table_acl,
        "column_acl": col_acl,
        "default_acl": default_acl,
        "rls": rls_state,
        "policies": policies,
    }


_SNAP_LABELS = {
    "roles": "роли",
    "memberships": "членство ролей",
    "schema_acl": "права на схемы",
    "table_acl": "права на таблицы",
    "column_acl": "права на столбцы",
    "default_acl": "права по умолчанию",
    "rls": "режим RLS",
    "policies": "политики RLS",
}


def _format_acl_diff(
    got: Dict[str, Set[Tuple[Any, ...]]],
    ref: Dict[str, Set[Tuple[Any, ...]]],
) -> str:
    for section in (
        "roles",
        "memberships",
        "schema_acl",
        "table_acl",
        "column_acl",
        "default_acl",
        "rls",
        "policies",
    ):
        missing = sorted(ref[section] - got[section])
        extra = sorted(got[section] - ref[section])
        if missing or extra:
            parts: List[str] = []
            if missing:
                parts.append(f"не хватает: {missing}")
            if extra:
                parts.append(f"лишние: {extra}")
            return f"Не совпало: {_SNAP_LABELS[section]} ({'; '.join(parts)})."
    return "Не совпало состояние прав доступа."


# =====================================================================
#  Публичный режим /submit
# =====================================================================

async def _run_verify_in_conn(
    conn: asyncpg.Connection,
    rw_setup: Sequence[str],
    rw_student: Sequence[str],
    rw_post: Sequence[str],
    expected_result: Dict[str, Any],
    owner_role: str,
    pub_probe: str,
    prefix: str,
    capture_snapshot: bool,
) -> Tuple[bool, str, Optional[Dict[str, Set[Tuple[Any, ...]]]]]:
    await conn.execute(f"SET LOCAL ROLE {_quote_ident(owner_role)}")
    for stmt in rw_setup:
        try:
            await conn.execute(stmt)
        except asyncpg.PostgresError as exc:
            return False, f"Ошибка в обстановке сцены: {_format_sandbox_error(exc, prefix)}", None

    for stmt in rw_student:
        try:
            await conn.execute(stmt)
        except asyncpg.PostgresError as exc:
            return False, f"Запрос не выполнить: {_format_sandbox_error(exc, prefix)}", None

    for stmt in rw_post:
        try:
            await conn.execute(stmt)
        except asyncpg.PostgresError as exc:
            return False, f"После такого ответа продолжить не удалось: {_format_sandbox_error(exc, prefix)}", None

    await conn.execute("RESET ROLE")

    for item in expected_result.get("expect", []):
        probe_name = item["probe"]
        try:
            got, serial_cols = await _run_probe(
                conn,
                probe_name,
                item.get("args") or {},
                prefix,
                owner_role,
                pub_probe,
            )
        except _ProbeError as exc:
            return False, f"Проверка «{item.get('title', probe_name)}» не удалась: {exc}", None

        if probe_name == "columns":
            matched = _matches_pg_columns(got, item["value"], serial_cols)
        else:
            matched = got == item["value"]

        if not matched:
            return False, _format_probe_mismatch(item, got, item["value"]), None

    snap = (
        await _capture_acl_snapshot(conn, prefix, owner_role, pub_probe)
        if capture_snapshot
        else None
    )
    return True, "Проверка пройдена.", snap


def _should_compare_acl_snapshot(correct_query: Optional[str], db_mode: bool) -> bool:
    if not correct_query or not correct_query.strip():
        return False
    if not db_mode:
        return True
    cleaned = _sanitized_for_guard(correct_query)
    return bool(re.search(r"\b(?:grant|revoke|create\s+role|create\s+policy)\b", cleaned, re.I))


async def _capture_reference_snapshot(
    conn: asyncpg.Connection,
    expected_result: Dict[str, Any],
    correct_query: str,
    expected_db: str,
) -> Optional[Dict[str, Set[Tuple[Any, ...]]]]:
    token = secrets.token_hex(4)
    prefix = f"sbx_{token}_"
    owner_role = f"{prefix}uzel"
    pub_probe = f"{prefix}public_probe"

    rw_setup, rw_ref, rw_post = _prepare_rewritten_batches(
        expected_result.get("setup", []),
        correct_query,
        expected_result.get("post", []),
        prefix,
        expected_db,
        temp_db=None,
    )
    try:
        tx = conn.transaction()
        await tx.start()
        try:
            await _setup_sandbox_role(conn, owner_role, pub_probe, use_creator_role=True)
            await conn.execute(f"SET LOCAL ROLE {_quote_ident(owner_role)}")
            for stmt in rw_setup + rw_ref + rw_post:
                await conn.execute(stmt)
            await conn.execute("RESET ROLE")
            return await _capture_acl_snapshot(conn, prefix, owner_role, pub_probe)
        finally:
            await tx.rollback()
    except asyncpg.PostgresError:
        logger.exception("Reference ACL snapshot failed")
        return None


async def verify_ddl(
    sql_query: str,
    expected_result: Dict[str, Any],
    correct_query: Optional[str] = None,
    dsn: Optional[str] = None,
) -> Tuple[bool, str]:
    """Проверяет ответ студента в настоящем PostgreSQL 15 Rollback Sandbox."""
    raw_sql = (sql_query or "").strip()
    if not raw_sql:
        return False, "Пустой ответ."

    db_mode = _is_db_settings_mode(expected_result)
    try:
        _validate_sandbox_sql(raw_sql, db_mode=db_mode)
    except _SandboxSafetyError as exc:
        return False, f"Запрещенная операция в песочнице: {exc}"

    if not _split_statements(raw_sql):
        return False, "Пустой ответ."

    plain_dsn = _normalize_dsn(dsn)
    expected_db = expected_result.get("database", "quest_sandbox")
    compare_acl = _should_compare_acl_snapshot(correct_query, db_mode)

    token = secrets.token_hex(4)
    prefix = f"sbx_{token}_"
    owner_role = f"{prefix}uzel"
    pub_probe = f"{prefix}public_probe"

    if db_mode:
        temp_db = f"sbx_{token}"
        try:
            rw_setup, rw_student, rw_post = _prepare_rewritten_batches(
                expected_result.get("setup", []),
                raw_sql,
                expected_result.get("post", []),
                prefix,
                expected_db,
                temp_db=temp_db,
            )
        except _DatabaseNotFoundError as exc:
            return False, f"Запрос не выполнить: {_format_sandbox_error(exc, prefix)}"

        await _ensure_sandbox_roles(plain_dsn)
        admin_conn = await _connect(plain_dsn)
        work_conn: Optional[asyncpg.Connection] = None
        probe_conn: Optional[asyncpg.Connection] = None
        got_snap: Optional[Dict[str, Set[Tuple[Any, ...]]]] = None
        try:
            await admin_conn.execute(
                f"CREATE DATABASE {_quote_ident(temp_db)} OWNER {_quote_ident(_RUNNER_ROLE)}"
            )
            work_conn = await _connect_runner(plain_dsn, database=temp_db)
            tx = work_conn.transaction()
            await tx.start()
            try:
                await work_conn.execute(f"SET LOCAL statement_timeout = {_STATEMENT_TIMEOUT_MS}")
                await work_conn.execute(f"SET LOCAL lock_timeout = {_LOCK_TIMEOUT_MS}")
                for stmt in rw_setup:
                    try:
                        await work_conn.execute(stmt)
                    except asyncpg.PostgresError as exc:
                        await tx.rollback()
                        return False, f"Ошибка в обстановке сцены: {_format_sandbox_error(exc, prefix)}"
                for stmt in rw_student:
                    try:
                        await work_conn.execute(stmt)
                    except asyncpg.PostgresError as exc:
                        await tx.rollback()
                        return False, f"Запрос не выполнить: {_format_sandbox_error(exc, prefix)}"
                for stmt in rw_post:
                    try:
                        await work_conn.execute(stmt)
                    except asyncpg.PostgresError as exc:
                        await tx.rollback()
                        return False, f"После такого ответа продолжить не удалось: {_format_sandbox_error(exc, prefix)}"
                await tx.commit()
            except Exception:
                try:
                    await tx.rollback()
                except Exception:
                    pass
                raise
            await _safe_close(work_conn)
            work_conn = None

            # Пробы выполняем в НОВОЙ сессии quest_sandbox_runner, чтобы сработали ALTER DATABASE ... SET.
            probe_conn = await _connect_runner(plain_dsn, database=temp_db)
            for item in expected_result.get("expect", []):
                probe_name = item["probe"]
                try:
                    got, serial_cols = await _run_probe(
                        probe_conn,
                        probe_name,
                        item.get("args") or {},
                        prefix,
                        owner_role,
                        pub_probe,
                    )
                except _ProbeError as exc:
                    return False, f"Проверка «{item.get('title', probe_name)}» не удалась: {exc}"
                if probe_name == "columns":
                    matched = _matches_pg_columns(got, item["value"], serial_cols)
                else:
                    matched = got == item["value"]
                if not matched:
                    return False, _format_probe_mismatch(item, got, item["value"])
            if compare_acl:
                got_snap = await _capture_acl_snapshot(probe_conn, prefix, owner_role, pub_probe)
        except asyncpg.PostgresError as exc:
            return False, _format_sandbox_error(exc, prefix)
        finally:
            await _safe_close(probe_conn)
            await _safe_close(work_conn)
            await _safe_close(admin_conn)
            await _cleanup_temp_db_and_roles(plain_dsn, temp_db, prefix)

        if compare_acl and got_snap is not None and correct_query is not None:
            ref_conn = await _connect_runner(plain_dsn)
            try:
                ref_snap = await _capture_reference_snapshot(ref_conn, expected_result, correct_query, expected_db)
                if ref_snap is not None and got_snap != ref_snap:
                    return False, _format_acl_diff(got_snap, ref_snap)
            except asyncpg.PostgresError as exc:
                return False, _format_sandbox_error(exc, prefix)
            finally:
                await _safe_close(ref_conn)
        return True, "Проверка пройдена."

    try:
        rw_setup, rw_student, rw_post = _prepare_rewritten_batches(
            expected_result.get("setup", []),
            raw_sql,
            expected_result.get("post", []),
            prefix,
            expected_db,
            temp_db=None,
        )
    except _DatabaseNotFoundError as exc:
        return False, f"Запрос не выполнить: {_format_sandbox_error(exc, prefix)}"

    conn = await _connect_runner(plain_dsn)
    try:
        tx = conn.transaction()
        await tx.start()
        try:
            await _setup_sandbox_role(conn, owner_role, pub_probe, use_creator_role=True)
            ok, msg, got_snap = await _run_verify_in_conn(
                conn,
                rw_setup,
                rw_student,
                rw_post,
                expected_result,
                owner_role,
                pub_probe,
                prefix,
                capture_snapshot=compare_acl,
            )
        finally:
            await tx.rollback()

        if not ok:
            return False, msg

        if compare_acl and got_snap is not None and correct_query is not None:
            ref_snap = await _capture_reference_snapshot(conn, expected_result, correct_query, expected_db)
            if ref_snap is not None and got_snap != ref_snap:
                return False, _format_acl_diff(got_snap, ref_snap)

        return True, "Проверка пройдена."
    except asyncpg.PostgresError as exc:
        return False, _format_sandbox_error(exc, prefix)
    finally:
        await _safe_close(conn)
