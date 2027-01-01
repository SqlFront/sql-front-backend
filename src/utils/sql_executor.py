from datetime import date, datetime
from decimal import Decimal
import re
from typing import Any

import asyncpg
from asyncpg.exceptions import QueryCanceledError
from fastapi import HTTPException
from sqlalchemy import text
from sqlalchemy.exc import StatementError
from sqlalchemy.ext.asyncio import create_async_engine
import sqlglot
import sqlglot.expressions as exp

from config import settings
from src.utils.dml_checker import serialize_sql_value
from src.utils.pg_error_formatter import (
    extract_pg_message,
    extract_sqlstate,
    format_pg_error,
)


def serialize_display_value(value: Any) -> str | None:
    """Format DB scalar value for UI display, preserving PostgreSQL numeric scale."""
    if value is None:
        return None
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, Decimal):
        return str(value)
    if isinstance(value, (date, datetime)):
        return value.isoformat()
    return str(value)


class SelectStarNotAllowedError(HTTPException):
    """Исключение для отклонения SELECT * при отправке решения без списания баллов."""

    def __init__(
        self,
        status_code: int = 400,
        detail: str = (
            "Использование SELECT * запрещено при отправке решения "
            "(кнопка «Отправить»): перечислите столбцы явно. Баллы не списаны."
        ),
    ):
        super().__init__(status_code=status_code, detail=detail)


class DriverCacheError(HTTPException):
    """Временный сбой кэша prepared statements драйвера без списания баллов."""

    def __init__(
        self,
        status_code: int = 503,
        detail: str = (
            "Временный сбой кэша запросов базы данных. "
            "Повторите попытку — баллы не списаны."
        ),
    ):
        super().__init__(status_code=status_code, detail=detail)


class _RetryCachedStatement(Exception):
    """Внутренний сигнал однократного повтора после инвалидации соединения."""


_TX_TERMINATION_ERROR_MSG = (
    "Управление транзакциями (COMMIT / ROLLBACK) внутри хранимой процедуры "
    "не допускается в транзакционном режиме проверки"
)
_DDL_STARTERS = frozenset({"CREATE", "ALTER", "DROP", "GRANT", "REVOKE", "COMMENT"})
_DQL_STARTERS = frozenset({"SELECT", "WITH", "VALUES", "TABLE"})
_DEBUG_DML_STARTERS = frozenset({"CALL", "INSERT", "UPDATE", "DELETE"})
_FORBIDDEN_PATTERNS = (
    r"\bdrop\s+database\b",
    r"\balter\s+system\b",
    r"\bpg_shadow\b",
    r"\bpg_authid\b",
    r"\bpg_user\b",
    r"\binformation_schema\b",
    r"\bpassword_hashes\b",
    r"\buser_refresh_tokens\b",
    r"\bgame_hidden\b",
    r"\bset_config\b",
)


class SQLExecutor:
    ALLOWED_SCHEMAS = frozenset({"public", "game_hidden"})
    FORBIDDEN_TABLES = frozenset(
        {"user", "users", "password_hashes", "user_refresh_tokens", "user_events"}
    )
    FORBIDDEN_SYSTEM_FUNCTIONS = frozenset(
        {"current_setting", "set_config", "query_to_xml", "dblink"}
    )
    FORBIDDEN_INFO_FUNCTIONS = frozenset(
        {"version", "current_user", "session_user", "inet_server_addr", "inet_server_port"}
    )
    FORBIDDEN_TABLE_ERROR = "Доступ к системной или запрещенной таблице запрещен"
    _CONTEXTUAL_FORBIDDEN_TABLE_RE = re.compile(
        r"\b(?:FROM|JOIN|INTO|UPDATE|TABLE)\s+(?:\"?[a-zA-Z_][\w]*\"?\.)?\"?"
        r"(?:users|password_hashes|user_refresh_tokens|user_events)\"?\b",
        re.IGNORECASE,
    )
    _GRANT_REVOKE_FORBIDDEN_TABLE_RE = re.compile(
        r"\b(?:FROM|JOIN|INTO|UPDATE|TABLE|ON)\s+(?:\"?[a-zA-Z_][\w]*\"?\.)?\"?"
        r"(?:users|password_hashes|user_refresh_tokens|user_events)\"?\b",
        re.IGNORECASE,
    )
    _CALL_FORBIDDEN_FUNC_RE = re.compile(
        r"\b(pg_[a-zA-Z0-9_]+|current_setting|set_config|query_to_xml|dblink|version|"
        r"current_user|session_user|inet_server_addr|inet_server_port)\b",
        re.IGNORECASE,
    )

    def __init__(self, db_url: str = settings.GAME_DATABASE_URL):
        connect_args = {
            "statement_cache_size": 0,
            "prepared_statement_cache_size": 0,
        }
        self.engine = create_async_engine(
            db_url,
            isolation_level="AUTOCOMMIT",
            connect_args=connect_args,
        )
        self.transaction_engine = create_async_engine(
            db_url,
            connect_args=connect_args,
        )
        self._schema_cache: dict[str, bool] = {}

    @staticmethod
    def _iter_exception_chain(exc: BaseException):
        seen: set[int] = set()
        stack: list[BaseException | None] = [exc]
        while stack:
            cur = stack.pop()
            if cur is None or id(cur) in seen:
                continue
            seen.add(id(cur))
            yield cur
            for attr in ("orig", "__cause__", "__context__"):
                nxt = getattr(cur, attr, None)
                if isinstance(nxt, BaseException):
                    stack.append(nxt)

    @classmethod
    def _is_invalid_cached_statement_error(cls, exc: BaseException) -> bool:
        return any(
            isinstance(item, asyncpg.exceptions.InvalidCachedStatementError)
            for item in cls._iter_exception_chain(exc)
        )

    @classmethod
    def _is_invalid_transaction_termination_error(cls, exc: BaseException) -> bool:
        if extract_sqlstate(exc) == "2D000":
            return True
        return any(
            isinstance(item, asyncpg.exceptions.InvalidTransactionTerminationError)
            for item in cls._iter_exception_chain(exc)
        )

    @classmethod
    def _is_plpgsql_raise_exception(
        cls, exc: BaseException, expected_substring: str | None = None
    ) -> tuple[bool, str]:
        err_msg = extract_pg_message(exc)
        if extract_sqlstate(exc) == "P0001":
            return True, err_msg
        for item in cls._iter_exception_chain(exc):
            if isinstance(item, asyncpg.exceptions.RaiseError):
                return True, err_msg

        if expected_substring:
            for item in cls._iter_exception_chain(exc):
                if not isinstance(item, asyncpg.exceptions.PostgresError):
                    continue
                context_text = (
                    f"{getattr(item, 'context', '') or ''} "
                    f"{getattr(item, 'where', '') or ''}"
                ).upper()
                source_fn = None
                as_dict = getattr(item, "as_dict", None)
                if callable(as_dict):
                    try:
                        source_fn = as_dict().get("server_source_function")
                    except Exception:
                        source_fn = None
                if "AT RAISE" in context_text or source_fn == "exec_stmt_raise":
                    return True, err_msg

        return False, err_msg

    @staticmethod
    def _normalize_rows(rows: list[list]) -> list[list]:
        return [[serialize_sql_value(value) for value in row] for row in rows]

    @staticmethod
    def _build_display_rows(rows: list[list] | list[tuple]) -> list[list[str | None]]:
        return [[serialize_display_value(value) for value in row] for row in rows]

    @classmethod
    def _format_row_result(cls, result) -> dict:
        columns = list(result.keys())
        raw_rows = [list(row) for row in result.fetchall()]
        data = cls._normalize_rows(raw_rows)
        display_data = cls._build_display_rows(raw_rows)
        return {
            "columns": columns,
            "data": data,
            "display_data": display_data,
            "row_count": len(data),
        }

    @classmethod
    def _rows_match(
        cls, actual_rows: list[list], expected_rows: list[list], order_sensitive: bool = False
    ) -> bool:
        norm_actual = cls._normalize_rows(actual_rows)
        norm_expected = cls._normalize_rows(expected_rows)
        if order_sensitive:
            return norm_actual == norm_expected
        try:
            return sorted(norm_actual) == sorted(norm_expected)
        except TypeError:
            return norm_actual == norm_expected

    @staticmethod
    def _statement_starter(stmt: str) -> str:
        match = re.match(r"^\s*([A-Za-z_]+)", stmt or "")
        return match.group(1).upper() if match else ""

    @staticmethod
    def _check_forbidden_patterns(clean_query: str) -> None:
        for pat in _FORBIDDEN_PATTERNS:
            if re.search(pat, clean_query, re.IGNORECASE):
                raise HTTPException(
                    status_code=400,
                    detail="Запрещенная операция или доступ к системной таблице",
                )

    @staticmethod
    async def _invalidate_conn_safely(conn) -> None:
        invalidate = getattr(conn, "invalidate", None)
        if callable(invalidate):
            try:
                await invalidate()
            except Exception:
                pass

    @staticmethod
    async def _exec_ddl_block(conn, ddl_query: str) -> None:
        raw_conn = await conn.get_raw_connection()
        if hasattr(raw_conn, "driver_connection") and hasattr(
            raw_conn.driver_connection, "execute"
        ):
            await raw_conn.driver_connection.execute(ddl_query)
        else:
            from src.utils.catalog_model import split_statements

            for stmt in split_statements(ddl_query):
                if stmt.strip():
                    await conn.execute(text(stmt))

    async def _execute_trigger_check(self, conn, spec: dict, case_label: str) -> None:
        schema = spec.get("schema") or "public"
        table = spec.get("table", "")
        trigger_name = spec.get("trigger_name", "")
        timing = (spec.get("timing") or "").upper()
        event = (spec.get("event") or "").upper()
        orientation = (spec.get("orientation") or "").upper()

        result = await conn.execute(
            text(
                """
                SELECT t.tgname, t.tgtype
                FROM pg_catalog.pg_trigger t
                JOIN pg_catalog.pg_class c ON c.oid = t.tgrelid
                JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
                WHERE NOT t.tgisinternal
                  AND n.nspname = :schema
                  AND c.relname = :table
                  AND t.tgname = :trigger_name
                """
            ),
            {"schema": schema, "table": table, "trigger_name": trigger_name},
        )
        row = result.fetchone()
        if row is None:
            raise HTTPException(
                status_code=400,
                detail=f"{case_label}: триггер '{trigger_name}' на таблице '{table}' не найден",
            )

        tgtype = int(row[1])
        if timing == "BEFORE" and (tgtype & 2) == 0:
            raise HTTPException(
                status_code=400,
                detail=f"{case_label}: неверный режим срабатывания триггера '{trigger_name}' на таблице '{table}': ожидалось BEFORE",
            )
        if timing == "AFTER" and (tgtype & 66) != 0:
            raise HTTPException(
                status_code=400,
                detail=f"{case_label}: неверный режим срабатывания триггера '{trigger_name}' на таблице '{table}': ожидалось AFTER",
            )
        event_masks = {"INSERT": 4, "DELETE": 8, "UPDATE": 16}
        if event in event_masks and (tgtype & event_masks[event]) == 0:
            raise HTTPException(
                status_code=400,
                detail=f"{case_label}: неверное событие триггера '{trigger_name}' на таблице '{table}': ожидалось {event}",
            )
        if orientation == "ROW" and (tgtype & 1) == 0:
            raise HTTPException(
                status_code=400,
                detail=f"{case_label}: неверная гранулярность триггера '{trigger_name}' на таблице '{table}': ожидалось FOR EACH ROW",
            )
        if orientation == "STATEMENT" and (tgtype & 1) != 0:
            raise HTTPException(
                status_code=400,
                detail=f"{case_label}: неверная гранулярность триггера '{trigger_name}' на таблице '{table}': ожидалось FOR EACH STATEMENT",
            )

    @classmethod
    def _validate_schema_name(cls, schema: str) -> str:
        if schema not in cls.ALLOWED_SCHEMAS:
            raise ValueError(f"Недопустимая схема базы данных: {schema!r}")
        return schema

    @staticmethod
    def _clean_query(query: str) -> str:
        if not query:
            return ""
        cleaned = query.strip()
        while cleaned and (
            cleaned.endswith(";")
            or cleaned.endswith(" ")
            or cleaned.endswith("\n")
            or cleaned.endswith("\r")
            or cleaned.endswith("\t")
        ):
            cleaned = cleaned.rstrip("; \n\r\t").strip()
        return cleaned

    @staticmethod
    def _extract_operation_type(sql: str) -> str:
        if not sql:
            return "DDL"
        clean = sql.strip().lstrip(";").strip()
        patterns = [
            (r"^\s*ALTER\s+DEFAULT\s+PRIVILEGES\b", "ALTER DEFAULT PRIVILEGES"),
            (r"^\s*CREATE\s+POLICY\b", "CREATE POLICY"),
            (r"^\s*ALTER\s+POLICY\b", "ALTER POLICY"),
            (r"^\s*DROP\s+POLICY\b", "DROP POLICY"),
            (r"^\s*CREATE\s+(?:USER|GROUP)\b", "CREATE ROLE"),
            (r"^\s*ALTER\s+(?:USER|GROUP)\b", "ALTER ROLE"),
            (r"^\s*DROP\s+(?:USER|GROUP)\b", "DROP ROLE"),
            (
                r"^\s*CREATE\s+OR\s+REPLACE\s+(TABLE|VIEW|INDEX|SCHEMA|ROLE|USER|TYPE|SEQUENCE|FUNCTION|PROCEDURE|TRIGGER)\b",
                r"CREATE OR REPLACE \1",
            ),
            (
                r"^\s*CREATE\s+(?:UNIQUE\s+)?(TABLE|VIEW|INDEX|SCHEMA|ROLE|TYPE|SEQUENCE|FUNCTION|PROCEDURE|TRIGGER|DATABASE)\b",
                r"CREATE \1",
            ),
            (
                r"^\s*ALTER\s+(TABLE|DATABASE|SCHEMA|ROLE|SEQUENCE|SYSTEM)\b",
                r"ALTER \1",
            ),
            (
                r"^\s*DROP\s+(TABLE|VIEW|INDEX|SCHEMA|ROLE|SEQUENCE|DATABASE|TRIGGER|FUNCTION|PROCEDURE)\b",
                r"DROP \1",
            ),
            (r"^\s*GRANT\b", "GRANT"),
            (r"^\s*REVOKE\b", "REVOKE"),
            (r"^\s*COMMENT\b", "COMMENT"),
            (r"^\s*INSERT\b", "INSERT"),
        ]
        import re

        for pat, repl in patterns:
            m = re.match(pat, clean, re.IGNORECASE)
            if m:
                if "\\" in repl:
                    return re.sub(pat, repl, m.group(0), flags=re.IGNORECASE).strip().upper()
                return repl.upper()
        words = clean.split()
        if len(words) >= 2 and words[0].upper() in ("CREATE", "ALTER", "DROP"):
            return f"{words[0].upper()} {words[1].upper()}"
        elif words:
            return words[0].upper()
        return "DDL"

    async def execute_sql(
        self,
        sql_query: str,
        allow_star: bool = False,
        allow_ddl_simulation: bool = False,
        schema: str | None = None,
    ) -> dict:
        if schema is not None:
            schema = self._validate_schema_name(schema)
        sql_query = self._clean_query(sql_query)
        self._validate_sql(
            sql_query, allow_star=allow_star, allow_ddl=allow_ddl_simulation
        )
        if allow_ddl_simulation:
            for attempt in range(2):
                try:
                    async with self.transaction_engine.begin() as conn:
                        try:
                            await conn.execute(text("SET LOCAL statement_timeout TO 5000"))
                            await self._exec_ddl_block(conn, sql_query)
                            op_type = self._extract_operation_type(sql_query)
                            await conn.rollback()
                            status_data = [
                                [
                                    f"Команда успешно выполнена: {op_type} (симуляция завершена успешно)"
                                ]
                            ]
                            return {
                                "columns": ["Статус операции"],
                                "data": status_data,
                                "display_data": self._build_display_rows(status_data),
                                "row_count": 1,
                                "is_status": True,
                            }
                        except Exception as inner_exc:
                            if self._is_invalid_cached_statement_error(inner_exc):
                                await self._invalidate_conn_safely(conn)
                                if attempt == 0:
                                    raise _RetryCachedStatement() from inner_exc
                                raise DriverCacheError() from inner_exc
                            raise
                except _RetryCachedStatement:
                    continue
                except DriverCacheError:
                    raise
                except QueryCanceledError as e:
                    raise HTTPException(status_code=400, detail=format_pg_error(e))
                except StatementError as e:
                    raise HTTPException(status_code=400, detail=format_pg_error(e))
                except HTTPException:
                    raise
                except Exception as e:
                    raise HTTPException(status_code=400, detail=format_pg_error(e))

        for attempt in range(2):
            try:
                async with self.transaction_engine.begin() as conn:
                    try:
                        await conn.execute(text("SET TRANSACTION READ ONLY"))
                        await conn.execute(text("SET LOCAL statement_timeout TO 5000"))
                        if schema is not None:
                            await conn.execute(text(f"SET LOCAL search_path TO {schema}"))
                        result = await conn.execute(text(sql_query))
                        if result.returns_rows:
                            return self._format_row_result(result)
                        return {
                            "columns": [],
                            "data": [],
                            "display_data": [],
                            "row_count": result.rowcount,
                        }
                    except Exception as inner_exc:
                        if self._is_invalid_cached_statement_error(inner_exc):
                            await self._invalidate_conn_safely(conn)
                            if attempt == 0:
                                raise _RetryCachedStatement() from inner_exc
                            raise DriverCacheError() from inner_exc
                        raise
            except _RetryCachedStatement:
                continue
            except DriverCacheError:
                raise
            except QueryCanceledError as e:
                raise HTTPException(status_code=400, detail=format_pg_error(e))
            except StatementError as e:
                raise HTTPException(status_code=400, detail=format_pg_error(e))
            except HTTPException:
                raise
            except Exception as e:
                raise HTTPException(status_code=400, detail=format_pg_error(e))

    async def execute_reference_sql(self, sql_query: str, schema: str) -> dict:
        """Выполнить доверенный эталонный запрос в READ ONLY транзакции с изолированным search_path."""
        schema = self._validate_schema_name(schema)
        sql_query = self._clean_query(sql_query)
        if not sql_query:
            raise ValueError("Пустой эталонный SQL-запрос")
        async with self.transaction_engine.begin() as conn:
            await conn.execute(text("SET TRANSACTION READ ONLY"))
            await conn.execute(text("SET LOCAL statement_timeout TO 5000"))
            await conn.execute(text(f"SET LOCAL search_path TO {schema}"))
            result = await conn.execute(text(sql_query))
            if result.returns_rows:
                return self._format_row_result(result)
            return {
                "columns": [],
                "data": [],
                "display_data": [],
                "row_count": result.rowcount,
            }

    async def has_schema(self, schema_name: str) -> bool:
        """Проверить наличие схемы в pg_namespace с кешированием результата на инстансе."""
        cache = getattr(self, "_schema_cache", None)
        if cache is None:
            cache = {}
            self._schema_cache = cache
        if schema_name in cache:
            return cache[schema_name]
        try:
            async with self.transaction_engine.begin() as conn:
                await conn.execute(text("SET TRANSACTION READ ONLY"))
                await conn.execute(text("SET LOCAL statement_timeout TO 5000"))
                result = await conn.execute(
                    text("SELECT 1 FROM pg_namespace WHERE nspname = :schema_name"),
                    {"schema_name": schema_name},
                )
                exists = result.scalar() is not None
        except Exception:
            return False
        cache[schema_name] = exists
        return exists

    async def simulate_update(
        self, sql_query: str, allowed_tables: list[str] = None
    ) -> dict:
        """Безопасное выполнение UPDATE в изолированной транзакции с ROLLBACK и возвратом количества измененных строк."""
        sql_query = self._clean_query(sql_query)
        self._validate_sql(sql_query, allow_update=True, allowed_tables=allowed_tables)
        parsed_statements = [
            s for s in sqlglot.parse(sql_query, read="postgres") if s is not None
        ]
        if not parsed_statements or not any(s.key == "update" for s in parsed_statements):
            raise HTTPException(
                status_code=400, detail="Для этой задачи требуется запрос UPDATE"
            )
        from src.utils.catalog_model import split_statements

        statements = split_statements(sql_query)
        if not statements:
            statements = [sql_query]

        for attempt in range(2):
            try:
                async with self.transaction_engine.begin() as conn:
                    try:
                        await conn.execute(text("SET LOCAL statement_timeout TO 5000"))
                        total_rowcount = 0
                        for stmt in statements:
                            stmt_clean = self._clean_query(stmt)
                            if stmt_clean:
                                result = await conn.execute(text(stmt_clean))
                                if result.rowcount is not None and result.rowcount > 0:
                                    total_rowcount += result.rowcount
                        await conn.rollback()
                        status_data = [["Симуляция UPDATE успешно выполнена", total_rowcount]]
                        return {
                            "columns": ["Статус операции", "Затронуто строк"],
                            "data": status_data,
                            "display_data": self._build_display_rows(status_data),
                            "row_count": 1,
                            "affected_rows": total_rowcount,
                            "is_status": True,
                        }
                    except Exception as inner_exc:
                        if self._is_invalid_cached_statement_error(inner_exc):
                            await self._invalidate_conn_safely(conn)
                            if attempt == 0:
                                raise _RetryCachedStatement() from inner_exc
                            raise DriverCacheError() from inner_exc
                        raise
            except _RetryCachedStatement:
                continue
            except DriverCacheError:
                raise
            except QueryCanceledError as e:
                raise HTTPException(status_code=400, detail=format_pg_error(e))
            except StatementError as e:
                raise HTTPException(status_code=400, detail=format_pg_error(e))
            except HTTPException:
                raise
            except Exception as e:
                raise HTTPException(status_code=400, detail=format_pg_error(e))

    async def _run_test_cases(self, conn, test_cases: list[dict]) -> dict:
        from src.utils.catalog_model import split_statements

        first_non_empty: dict | None = None
        first_row_result: dict | None = None
        first_caught_msg: str | None = None

        for idx, case in enumerate(test_cases, 1):
            case_name = case.get("name") or f"Тест {idx}"
            case_label = f"Кейс {idx} ({case_name})" if case.get("name") else f"Кейс {idx}"
            expect_case_error = bool(case.get("expect_error", False))
            expected_err_sub = case.get("expected_error_substring")
            expected_data = case.get("expected_data")
            expected_columns = case.get("expected_columns")
            order_sensitive = bool(case.get("order_sensitive", False))

            raw_sql = case.get("sql")
            if isinstance(raw_sql, str):
                case_statements = split_statements(raw_sql)
            elif isinstance(raw_sql, list):
                case_statements = [s.strip() for s in raw_sql if s and s.strip()]
            else:
                case_statements = []

            try:
                async with conn.begin_nested() as sp:
                    if case.get("check_trigger_exists"):
                        try:
                            await self._execute_trigger_check(
                                conn, case["check_trigger_exists"], case_label
                            )
                        except HTTPException:
                            await sp.rollback()
                            raise

                    last_result = None
                    try:
                        for stmt in case_statements:
                            last_result = await conn.execute(text(stmt))
                    except Exception as exc:
                        if self._is_invalid_cached_statement_error(exc):
                            raise
                        await sp.rollback()
                        if self._is_invalid_transaction_termination_error(exc):
                            raise HTTPException(
                                status_code=400,
                                detail=_TX_TERMINATION_ERROR_MSG,
                            )
                        if isinstance(exc, QueryCanceledError):
                            raise HTTPException(status_code=400, detail=format_pg_error(exc))
                        if expect_case_error:
                            is_raise, err_msg = self._is_plpgsql_raise_exception(
                                exc, expected_err_sub
                            )
                            if not is_raise:
                                raise HTTPException(
                                    status_code=400,
                                    detail=(
                                        f"{case_label}: ожидалась ошибка валидации триггера "
                                        f"(RAISE EXCEPTION), но возникла другая ошибка: {format_pg_error(exc)}"
                                    ),
                                )
                            if expected_err_sub and expected_err_sub not in err_msg:
                                raise HTTPException(
                                    status_code=400,
                                    detail=(
                                        f"{case_label}: текст ошибки триггера не соответствует требуемому: "
                                        f"ожидалась подстрока '{expected_err_sub}', получено: '{err_msg}'"
                                    ),
                                )
                            if first_caught_msg is None:
                                first_caught_msg = err_msg
                            continue
                        raise HTTPException(status_code=400, detail=format_pg_error(exc))

                    if expect_case_error:
                        await sp.rollback()
                        raise HTTPException(
                            status_code=400,
                            detail=(
                                f"{case_label}: ожидалась ошибка валидации (RAISE EXCEPTION), "
                                "но запрос выполнился без ошибок"
                            ),
                        )

                    if last_result is not None and last_result.returns_rows:
                        case_res = self._format_row_result(last_result)
                        columns = case_res["columns"]
                        data = case_res["data"]
                        if expected_columns is not None and columns != expected_columns:
                            await sp.rollback()
                            raise HTTPException(
                                status_code=400,
                                detail=(
                                    f"{case_label}: несовпадение столбцов: "
                                    f"ожидалось {expected_columns}, получено {columns}"
                                ),
                            )
                        if expected_data is not None and not self._rows_match(
                            data, expected_data, order_sensitive=order_sensitive
                        ):
                            await sp.rollback()
                            raise HTTPException(
                                status_code=400,
                                detail=(
                                    f"{case_label}: неверный результат запроса: "
                                    f"ожидалось {expected_data}, получено {data}"
                                ),
                            )
                        if first_row_result is None:
                            first_row_result = case_res
                        if first_non_empty is None and data:
                            first_non_empty = case_res
                    elif expected_data is not None:
                        await sp.rollback()
                        raise HTTPException(
                            status_code=400,
                            detail=f"{case_label}: запрос не вернул ожидаемые строки",
                        )

                    await sp.rollback()
            except HTTPException:
                raise

        if first_caught_msg is not None:
            status_data = [[f"Исключение успешно перехвачено: {first_caught_msg}"]]
            return {
                "columns": ["Результат"],
                "data": status_data,
                "display_data": self._build_display_rows(status_data),
                "row_count": 1,
                "is_status": True,
                "all_cases_passed": True,
                "error_caught": True,
            }
        chosen = first_non_empty or first_row_result
        if chosen is not None:
            return {**chosen, "all_cases_passed": True}
        status_data = [["Все проверки успешно пройдены"]]
        return {
            "columns": ["Статус операции"],
            "data": status_data,
            "display_data": self._build_display_rows(status_data),
            "row_count": 1,
            "is_status": True,
            "all_cases_passed": True,
        }

    async def _run_debug_preview_statements(self, conn, debug_stmts: list[str]) -> dict:
        async with conn.begin_nested() as debug_sp:
            last_result = None
            try:
                for stmt in debug_stmts:
                    last_result = await conn.execute(text(stmt))
            except Exception as exc:
                if self._is_invalid_cached_statement_error(exc):
                    raise
                await debug_sp.rollback()
                msg = (
                    _TX_TERMINATION_ERROR_MSG
                    if self._is_invalid_transaction_termination_error(exc)
                    else format_pg_error(exc)
                )
                return {
                    "columns": ["Ошибка"],
                    "data": [[msg]],
                    "display_data": self._build_display_rows([[msg]]),
                    "row_count": 1,
                    "is_status": True,
                }

            if last_result is not None and last_result.returns_rows:
                output = self._format_row_result(last_result)
            else:
                affected = max(0, getattr(last_result, "rowcount", 0) or 0)
                status_data = [[f"Команда выполнена успешно (затронуто строк: {affected})"]]
                output = {
                    "columns": ["Статус операции"],
                    "data": status_data,
                    "display_data": self._build_display_rows(status_data),
                    "row_count": 1,
                    "is_status": True,
                }
            await debug_sp.rollback()
            return output

    async def _run_legacy_phase2(
        self,
        conn,
        ddl_query: str,
        test_statements: list[str],
        expect_error: bool,
    ) -> dict:
        try:
            last_result = None
            for stmt in test_statements:
                last_result = await conn.execute(text(stmt))

            if expect_error:
                await conn.rollback()
                raise HTTPException(
                    status_code=400,
                    detail="Ожидалась ошибка валидации (RAISE EXCEPTION), но запрос выполнился без ошибок",
                )

            if last_result and last_result.returns_rows:
                res = self._format_row_result(last_result)
            elif last_result:
                res = {
                    "columns": [],
                    "data": [],
                    "display_data": [],
                    "row_count": last_result.rowcount,
                    "is_status": True,
                }
            else:
                op_type = self._extract_operation_type(ddl_query)
                status_data = [
                    [
                        f"Команда успешно выполнена: {op_type} (симуляция завершена успешно)"
                    ]
                ]
                res = {
                    "columns": ["Статус операции"],
                    "data": status_data,
                    "display_data": self._build_display_rows(status_data),
                    "row_count": 1,
                    "is_status": True,
                }

            await conn.rollback()
            return res
        except Exception as e:
            if self._is_invalid_cached_statement_error(e):
                raise
            if isinstance(e, HTTPException):
                raise
            if self._is_invalid_transaction_termination_error(e):
                await conn.rollback()
                raise HTTPException(status_code=400, detail=_TX_TERMINATION_ERROR_MSG)
            if isinstance(e, QueryCanceledError):
                raise HTTPException(status_code=400, detail=format_pg_error(e))
            if expect_error:
                is_raise, err_msg = self._is_plpgsql_raise_exception(e)
                if is_raise:
                    await conn.rollback()
                    status_data = [["Исключение успешно перехвачено: " + err_msg]]
                    return {
                        "columns": ["Результат"],
                        "data": status_data,
                        "display_data": self._build_display_rows(status_data),
                        "row_count": 1,
                        "is_status": True,
                        "error_caught": True,
                    }
                await conn.rollback()
                raise HTTPException(
                    status_code=400,
                    detail=(
                        "Ожидалась ошибка валидации триггера (RAISE EXCEPTION), "
                        f"но возникла другая ошибка: {format_pg_error(e)}"
                    ),
                )
            raise HTTPException(status_code=400, detail=format_pg_error(e))

    async def simulate_ddl(
        self,
        ddl_query: str,
        test_query: str | list[str] = "",
        expect_error: bool = False,
        test_cases: list[dict] | None = None,
        preview_user_queries: bool = False,
    ) -> dict:
        """Безопасное выполнение DDL (функции/процедуры/триггеры) и тестов в изолированной транзакции с ROLLBACK."""
        from src.utils.catalog_model import split_statements

        ddl_query = self._clean_query(ddl_query)
        if not ddl_query:
            raise HTTPException(status_code=400, detail="Пустой запрос")

        ddl_block_to_run = ddl_query
        debug_stmts: list[str] = []

        if preview_user_queries:
            self._check_forbidden_patterns(ddl_query)
            all_stmts = split_statements(ddl_query)
            ddl_stmts: list[str] = []
            other_stmts: list[str] = []
            for stmt in all_stmts:
                starter = self._statement_starter(stmt)
                if starter in _DDL_STARTERS:
                    ddl_stmts.append(stmt)
                elif starter in _DQL_STARTERS or starter in _DEBUG_DML_STARTERS:
                    other_stmts.append(stmt)
                else:
                    ddl_stmts.append(stmt)

            if not ddl_stmts and other_stmts and all(
                self._statement_starter(s) in _DQL_STARTERS for s in other_stmts
            ):
                for stmt in other_stmts:
                    self._validate_sql(stmt, allow_star=True)
                for attempt in range(2):
                    try:
                        async with self.transaction_engine.begin() as conn:
                            try:
                                await conn.execute(text("SET TRANSACTION READ ONLY"))
                                await conn.execute(text("SET LOCAL statement_timeout TO 5000"))
                                last_result = None
                                for stmt in other_stmts:
                                    last_result = await conn.execute(text(stmt))
                                if last_result is not None and last_result.returns_rows:
                                    user_output = self._format_row_result(last_result)
                                else:
                                    user_output = {
                                        "columns": [],
                                        "data": [],
                                        "display_data": [],
                                        "row_count": 0,
                                    }
                                return {
                                    **user_output,
                                    "user_output": user_output,
                                    "test_output": None,
                                }
                            except Exception as inner_exc:
                                if self._is_invalid_cached_statement_error(inner_exc):
                                    await self._invalidate_conn_safely(conn)
                                    if attempt == 0:
                                        raise _RetryCachedStatement() from inner_exc
                                    raise DriverCacheError() from inner_exc
                                raise
                    except _RetryCachedStatement:
                        continue
                    except DriverCacheError:
                        raise
                    except HTTPException:
                        raise
                    except Exception as e:
                        raise HTTPException(status_code=400, detail=format_pg_error(e))

            if ddl_stmts and other_stmts:
                for stmt in ddl_stmts:
                    self._validate_sql(stmt, allow_ddl=True)
                for stmt in other_stmts:
                    self._validate_debug_statement(stmt)
                ddl_block_to_run = ";\n".join(ddl_stmts)
                debug_stmts = other_stmts
            else:
                self._validate_sql(ddl_query, allow_ddl=True)
        else:
            self._validate_sql(ddl_query, allow_ddl=True)

        if isinstance(test_query, str):
            test_statements = split_statements(test_query)
        else:
            test_statements = [s.strip() for s in test_query if s.strip()]

        for attempt in range(2):
            try:
                async with self.transaction_engine.begin() as conn:
                    try:
                        await conn.execute(text("SET LOCAL statement_timeout TO 5000"))

                        # Фаза 1: Компиляция DDL пользователя
                        try:
                            await self._exec_ddl_block(conn, ddl_block_to_run)
                        except Exception as e:
                            if self._is_invalid_cached_statement_error(e):
                                raise
                            await conn.rollback()
                            raise HTTPException(
                                status_code=400,
                                detail=f"Ошибка выполнения DDL: {format_pg_error(e)}",
                            )

                        user_output: dict | None = None
                        if preview_user_queries and debug_stmts:
                            user_output = await self._run_debug_preview_statements(
                                conn, debug_stmts
                            )

                        # Фаза 2: Скрытые тесты (test_cases или legacy test_query)
                        has_hidden_tests = bool(test_cases) or bool(test_statements)
                        if preview_user_queries and user_output is not None and not has_hidden_tests:
                            await conn.rollback()
                            return {
                                **user_output,
                                "user_output": user_output,
                                "test_output": None,
                            }

                        try:
                            if test_cases is not None:
                                test_res = await self._run_test_cases(conn, test_cases)
                                await conn.rollback()
                            else:
                                test_res = await self._run_legacy_phase2(
                                    conn, ddl_block_to_run, test_statements, expect_error
                                )
                        except HTTPException as test_exc:
                            await conn.rollback()
                            if preview_user_queries and user_output is not None:
                                err_data = [[str(test_exc.detail)]]
                                test_output = {
                                    "columns": ["Результат теста"],
                                    "data": err_data,
                                    "display_data": self._build_display_rows(err_data),
                                    "row_count": 1,
                                    "is_status": True,
                                }
                                return {
                                    **user_output,
                                    "user_output": user_output,
                                    "test_output": test_output,
                                }
                            raise

                        test_output = {
                            "columns": test_res.get("columns", []),
                            "data": test_res.get("data", []),
                            "display_data": test_res.get("display_data"),
                            "row_count": test_res.get("row_count", 0),
                            "is_status": bool(test_res.get("is_status", False)),
                        }
                        if preview_user_queries and user_output is not None:
                            response = {
                                **user_output,
                                "user_output": user_output,
                                "test_output": test_output,
                            }
                            if "all_cases_passed" in test_res:
                                response["all_cases_passed"] = test_res["all_cases_passed"]
                            if "error_caught" in test_res:
                                response["error_caught"] = test_res["error_caught"]
                            return response
                        if preview_user_queries:
                            return {
                                **test_res,
                                "user_output": None,
                                "test_output": test_output,
                            }
                        return test_res
                    except Exception as inner_exc:
                        if self._is_invalid_cached_statement_error(inner_exc):
                            await self._invalidate_conn_safely(conn)
                            if attempt == 0:
                                raise _RetryCachedStatement() from inner_exc
                            raise DriverCacheError() from inner_exc
                        raise
            except _RetryCachedStatement:
                continue
            except DriverCacheError:
                raise
            except HTTPException:
                raise
            except Exception as e:
                raise HTTPException(status_code=400, detail=format_pg_error(e))

    @classmethod
    def _check_forbidden_tables_ast(cls, parsed: exp.Expression) -> None:
        for table in parsed.find_all(exp.Table):
            table_name = (table.name or "").lower()
            schema_name = (table.db or "").lower()
            if (
                schema_name in ("pg_catalog", "information_schema", "game_hidden")
                or table_name.startswith("pg_")
                or table_name.startswith("information_schema")
                or table_name == "game_hidden"
                or table_name in cls.FORBIDDEN_TABLES
            ):
                raise HTTPException(status_code=400, detail=cls.FORBIDDEN_TABLE_ERROR)

    @classmethod
    def _check_forbidden_functions_ast(cls, parsed: exp.Expression) -> None:
        for func in parsed.find_all(exp.Anonymous, exp.Func):
            func_name = (
                func.name
                if isinstance(func, exp.Anonymous)
                else (func.sql_name() if hasattr(func, "sql_name") else func.key)
            )
            func_name = (func_name or "").lower()
            if (
                (func_name.startswith("pg_") and func_name != "pg_sleep")
                or func_name in cls.FORBIDDEN_SYSTEM_FUNCTIONS
                or func_name in cls.FORBIDDEN_INFO_FUNCTIONS
            ):
                raise HTTPException(
                    status_code=400,
                    detail=f"Вызов системной функции ({func_name}) запрещен",
                )

        for col in parsed.find_all(exp.Column):
            if not col.table and col.name.lower() in ("session_user", "current_user"):
                raise HTTPException(
                    status_code=400,
                    detail=f"Вызов системной функции ({col.name.lower()}) запрещен",
                )

    def _validate_debug_statement(self, stmt: str) -> None:
        """Проверка безопасности отладочного запроса студента в режиме preview (/run)."""
        clean = (stmt or "").strip()
        if not clean:
            raise HTTPException(status_code=400, detail="Пустой запрос")
        self._check_forbidden_patterns(clean)
        starter = self._statement_starter(clean)
        if starter in _DQL_STARTERS:
            self._validate_sql(clean, allow_star=True)
            return
        if starter == "CALL":
            stripped_literals = re.sub(r"'(?:''|[^'])*'", "''", clean)
            if self._CONTEXTUAL_FORBIDDEN_TABLE_RE.search(stripped_literals):
                raise HTTPException(status_code=400, detail=self.FORBIDDEN_TABLE_ERROR)
            for match in self._CALL_FORBIDDEN_FUNC_RE.finditer(stripped_literals):
                fname = match.group(1).lower()
                if fname != "pg_sleep":
                    raise HTTPException(
                        status_code=400,
                        detail=f"Вызов системной функции ({fname}) запрещен",
                    )
            try:
                parsed_stmts = [
                    s for s in sqlglot.parse(clean, read="postgres") if s is not None
                ]
            except sqlglot.errors.ParseError:
                return
            for parsed in parsed_stmts:
                if parsed.key != "command":
                    self._check_forbidden_functions_ast(parsed)
                    self._check_forbidden_tables_ast(parsed)
            return
        if starter in ("INSERT", "UPDATE", "DELETE"):
            try:
                parsed_stmts = [
                    s for s in sqlglot.parse(clean, read="postgres") if s is not None
                ]
            except sqlglot.errors.ParseError as e:
                raise HTTPException(status_code=400, detail=f"Ошибка синтаксиса: {str(e)}")
            if not parsed_stmts:
                raise HTTPException(status_code=400, detail="Пустой запрос")
            for parsed in parsed_stmts:
                if parsed.key not in ("insert", "update", "delete"):
                    raise HTTPException(
                        status_code=400,
                        detail=f"Недопустимая отладочная операция: {parsed.key.upper()}",
                    )
                self._check_forbidden_functions_ast(parsed)
                self._check_forbidden_tables_ast(parsed)
            return
        raise HTTPException(
            status_code=400,
            detail="Недопустимая отладочная команда в скрипте",
        )

    def _validate_sql(
        self,
        sql_query: str,
        allow_update: bool = False,
        allowed_tables: list[str] = None,
        allow_star: bool = False,
        allow_ddl: bool = False,
    ):
        """AST и лексическая проверка SQL-запроса на безопасность"""
        if not sql_query or not sql_query.strip():
            raise HTTPException(status_code=400, detail="Пустой запрос")

        clean_query = sql_query.strip()

        # Check for forbidden system/admin operations
        self._check_forbidden_patterns(clean_query)

        if allow_ddl:
            ddl_match = re.match(
                r"^\s*(?:CREATE|ALTER|DROP|GRANT|REVOKE|COMMENT)\b",
                clean_query,
                re.IGNORECASE,
            )
            if ddl_match:
                try:
                    ddl_statements = [
                        s for s in sqlglot.parse(clean_query, read="postgres") if s is not None
                    ]
                except sqlglot.errors.ParseError:
                    if self._CONTEXTUAL_FORBIDDEN_TABLE_RE.search(clean_query):
                        raise HTTPException(
                            status_code=400, detail=self.FORBIDDEN_TABLE_ERROR
                        )
                    return

                for parsed in ddl_statements:
                    if parsed.key == "command":
                        cmd_name = str(parsed.this or "").strip().upper()
                        cmd_text = parsed.sql(dialect="postgres")
                        pattern = (
                            self._GRANT_REVOKE_FORBIDDEN_TABLE_RE
                            if cmd_name in ("GRANT", "REVOKE")
                            else self._CONTEXTUAL_FORBIDDEN_TABLE_RE
                        )
                        if pattern.search(cmd_text):
                            raise HTTPException(
                                status_code=400, detail=self.FORBIDDEN_TABLE_ERROR
                            )
                    self._check_forbidden_functions_ast(parsed)
                    self._check_forbidden_tables_ast(parsed)
                return

        try:
            statements = [
                s for s in sqlglot.parse(clean_query, read="postgres") if s is not None
            ]
        except sqlglot.errors.ParseError as e:
            raise HTTPException(status_code=400, detail=f"Ошибка синтаксиса: {str(e)}")

        if not statements:
            raise HTTPException(status_code=400, detail="Пустой запрос")

        allowed_keys = ["select", "with", "except", "union", "intersect"]
        if allow_update:
            allowed_keys.append("update")

        for parsed in statements:
            if parsed.key not in allowed_keys:
                if parsed.key == "command":
                    cmd = str(parsed.this or "").strip().upper()
                    if not cmd:
                        parts = clean_query.split(None, 1)
                        cmd = parts[0].upper() if parts else ""
                    if cmd in ("EXPLAIN", "SHOW", "SET"):
                        raise HTTPException(
                            status_code=400,
                            detail=f"Команда {cmd} в тренажере не поддерживается",
                        )
                    raise HTTPException(
                        status_code=400,
                        detail="Данная команда в тренажере не поддерживается",
                    )
                if parsed.key == "set":
                    raise HTTPException(
                        status_code=400,
                        detail="Команда SET в тренажере не поддерживается",
                    )
                raise HTTPException(
                    status_code=400, detail=f"Запрещенная операция: {parsed.key.upper()}"
                )

            forbidden_ast_nodes = [exp.Delete, exp.Insert, exp.Drop]
            if not allow_update:
                forbidden_ast_nodes.append(exp.Update)

            for forbidden_node in forbidden_ast_nodes:
                if list(parsed.find_all(forbidden_node)):
                    raise HTTPException(
                        status_code=400,
                        detail=f"Запрещенная модифицирующая операция ({forbidden_node.__name__.upper()}) в запросе",
                    )

            self._check_forbidden_functions_ast(parsed)

            if not allow_star:
                for node in parsed.find_all(exp.Star):
                    if not isinstance(node.parent, exp.Count):
                        raise SelectStarNotAllowedError(
                            status_code=400,
                            detail=(
                                "Использование SELECT * запрещено при отправке решения "
                                "(кнопка «Отправить»): перечислите столбцы явно. Баллы не списаны."
                            ),
                        )

            self._check_forbidden_tables_ast(parsed)

            if allow_update and allowed_tables and parsed.key == "update":
                allowed_lower = [t.lower() for t in allowed_tables]
                for table in parsed.find_all(exp.Table):
                    if table.name.lower() not in allowed_lower:
                        raise HTTPException(
                            status_code=400,
                            detail=f"Обновление таблицы {table.name} не разрешено в этой задаче",
                        )
