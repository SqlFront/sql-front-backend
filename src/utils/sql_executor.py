import re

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
from src.utils.pg_error_formatter import extract_pg_message, format_pg_error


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


class SQLExecutor:
    ALLOWED_SCHEMAS = frozenset({"public", "game_hidden"})
    FORBIDDEN_TABLES = frozenset(
        {"user", "users", "password_hashes", "user_refresh_tokens", "user_events"}
    )
    FORBIDDEN_SYSTEM_FUNCTIONS = frozenset(
        {"current_setting", "query_to_xml", "dblink"}
    )
    FORBIDDEN_INFO_FUNCTIONS = frozenset(
        {"version", "current_user", "session_user", "inet_server_addr", "inet_server_port"}
    )
    FORBIDDEN_TABLE_ERROR = "Доступ к системной или запрещенной таблице запрещен"
    _CONTEXTUAL_FORBIDDEN_TABLE_RE = re.compile(
        r"\b(?:FROM|JOIN|INTO|UPDATE|TABLE)\s+(?:[a-zA-Z_][\w]*\.)?\"?"
        r"(?:users|password_hashes|user_refresh_tokens|user_events)\"?\b",
        re.IGNORECASE,
    )
    _GRANT_REVOKE_FORBIDDEN_TABLE_RE = re.compile(
        r"\b(?:FROM|JOIN|INTO|UPDATE|TABLE|ON)\s+(?:[a-zA-Z_][\w]*\.)?\"?"
        r"(?:users|password_hashes|user_refresh_tokens|user_events)\"?\b",
        re.IGNORECASE,
    )

    def __init__(self, db_url: str = settings.GAME_DATABASE_URL):
        self.engine = create_async_engine(db_url, isolation_level="AUTOCOMMIT")
        self.transaction_engine = create_async_engine(db_url) # For simulating updates
        self._schema_cache: dict[str, bool] = {}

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
            try:
                async with self.transaction_engine.begin() as conn:
                    await conn.execute(text("SET statement_timeout TO 5000"))
                    raw_conn = await conn.get_raw_connection()
                    if hasattr(raw_conn, "driver_connection") and hasattr(raw_conn.driver_connection, "execute"):
                        await raw_conn.driver_connection.execute(sql_query)
                    else:
                        from src.utils.catalog_model import split_statements
                        for stmt in split_statements(sql_query):
                            if stmt.strip():
                                await conn.execute(text(stmt))
                    op_type = self._extract_operation_type(sql_query)
                    await conn.rollback()
                    return {
                        "columns": ["Статус операции"],
                        "data": [
                            [
                                f"Команда успешно выполнена: {op_type} (симуляция завершена успешно)"
                            ]
                        ],
                        "row_count": 1,
                    }
            except QueryCanceledError as e:
                raise HTTPException(
                    status_code=400, detail=format_pg_error(e)
                )
            except StatementError as e:
                raise HTTPException(
                    status_code=400, detail=format_pg_error(e)
                )
            except HTTPException:
                raise
            except Exception as e:
                raise HTTPException(
                    status_code=400,
                    detail=format_pg_error(e),
                )
        try:
            async with self.transaction_engine.begin() as conn:
                await conn.execute(text("SET TRANSACTION READ ONLY"))
                await conn.execute(text("SET LOCAL statement_timeout TO 5000"))
                if schema is not None:
                    await conn.execute(text(f"SET LOCAL search_path TO {schema}"))
                result = await conn.execute(text(sql_query))
                if result.returns_rows:
                    columns = list(result.keys())
                    data = [
                        [serialize_sql_value(value) for value in row]
                        for row in result.fetchall()
                    ]
                    return {"columns": columns, "data": data, "row_count": len(data)}
                return {"columns": [], "data": [], "row_count": result.rowcount}
        except QueryCanceledError as e:
            raise HTTPException(
                status_code=400, detail=format_pg_error(e)
            )
        except StatementError as e:
            raise HTTPException(
                status_code=400, detail=format_pg_error(e)
            )
        except HTTPException:
            raise
        except Exception as e:
            raise HTTPException(
                status_code=400, detail=format_pg_error(e)
            )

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
                columns = list(result.keys())
                data = [
                    [serialize_sql_value(value) for value in row]
                    for row in result.fetchall()
                ]
                return {"columns": columns, "data": data, "row_count": len(data)}
            return {"columns": [], "data": [], "row_count": result.rowcount}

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
        try:
            from src.utils.catalog_model import split_statements

            statements = split_statements(sql_query)
            if not statements:
                statements = [sql_query]

            async with self.transaction_engine.begin() as conn:
                await conn.execute(text("SET statement_timeout TO 5000"))
                total_rowcount = 0
                for stmt in statements:
                    stmt_clean = self._clean_query(stmt)
                    if stmt_clean:
                        result = await conn.execute(text(stmt_clean))
                        if result.rowcount is not None and result.rowcount > 0:
                            total_rowcount += result.rowcount
                await conn.rollback()
                return {
                    "columns": ["Статус операции", "Затронуто строк"],
                    "data": [["Симуляция UPDATE успешно выполнена", total_rowcount]],
                    "row_count": 1,
                    "affected_rows": total_rowcount,
                }
        except QueryCanceledError as e:
            raise HTTPException(
                status_code=400, detail=format_pg_error(e)
            )
        except StatementError as e:
            raise HTTPException(
                status_code=400, detail=format_pg_error(e)
            )
        except HTTPException:
            raise
        except Exception as e:
            raise HTTPException(
                status_code=400, detail=format_pg_error(e)
            )

    async def simulate_ddl(
        self,
        ddl_query: str,
        test_query: str | list[str],
        expect_error: bool = False,
    ) -> dict:
        """Безопасное выполнение DDL (функции/процедуры/триггеры) и тестового запроса в изолированной транзакции с ROLLBACK"""
        ddl_query = self._clean_query(ddl_query)
        self._validate_sql(ddl_query, allow_ddl=True)

        if isinstance(test_query, str):
            from src.utils.catalog_model import split_statements
            test_statements = split_statements(test_query)
        else:
            test_statements = [s.strip() for s in test_query if s.strip()]

        async with self.transaction_engine.begin() as conn:
            await conn.execute(text("SET statement_timeout TO 5000"))

            # Фаза 1: Компиляция DDL пользователя
            try:
                raw_conn = await conn.get_raw_connection()
                if hasattr(raw_conn, "driver_connection") and hasattr(raw_conn.driver_connection, "execute"):
                    await raw_conn.driver_connection.execute(ddl_query)
                else:
                    from src.utils.catalog_model import split_statements
                    for stmt in split_statements(ddl_query):
                        if stmt.strip():
                            await conn.execute(text(stmt))
            except Exception as e:
                await conn.rollback()
                raise HTTPException(
                    status_code=400,
                    detail=f"Ошибка выполнения DDL: {format_pg_error(e)}",
                )

            # Фаза 2: Выполнение проверочного скрипта (test_query)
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
                    columns = list(last_result.keys())
                    data = [
                        [serialize_sql_value(value) for value in row]
                        for row in last_result.fetchall()
                    ]
                    res = {"columns": columns, "data": data, "row_count": len(data)}
                elif last_result:
                    res = {"columns": [], "data": [], "row_count": last_result.rowcount}
                else:
                    op_type = self._extract_operation_type(ddl_query)
                    res = {
                        "columns": ["Статус операции"],
                        "data": [
                            [
                                f"Команда успешно выполнена: {op_type} (симуляция завершена успешно)"
                            ]
                        ],
                        "row_count": 1,
                    }

                await conn.rollback()
                return res

            except QueryCanceledError as e:
                raise HTTPException(
                    status_code=400, detail=format_pg_error(e)
                )
            except StatementError as e:
                orig = e.orig
                if expect_error:
                    is_raise_exception = (
                        isinstance(orig, asyncpg.exceptions.RaiseError)
                        or getattr(orig, "sqlstate", None) == "P0001"
                        or getattr(orig, "pgcode", None) == "P0001"
                        or isinstance(getattr(orig, "__cause__", None), asyncpg.exceptions.RaiseError)
                    )
                    if is_raise_exception:
                        await conn.rollback()
                        return {
                            "columns": ["Результат"],
                            "data": [["Исключение успешно перехвачено: " + extract_pg_message(orig)]],
                            "row_count": 1,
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
                raise HTTPException(
                    status_code=400, detail=format_pg_error(e)
                )
            except HTTPException:
                raise
            except Exception as e:
                orig = getattr(e, "orig", e)
                if expect_error:
                    is_raise_exception = (
                        isinstance(orig, asyncpg.exceptions.RaiseError)
                        or getattr(orig, "sqlstate", None) == "P0001"
                        or getattr(orig, "pgcode", None) == "P0001"
                        or isinstance(getattr(orig, "__cause__", None), asyncpg.exceptions.RaiseError)
                    )
                    if is_raise_exception:
                        await conn.rollback()
                        return {
                            "columns": ["Результат"],
                            "data": [["Исключение успешно перехвачено: " + extract_pg_message(orig)]],
                            "row_count": 1,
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
                raise HTTPException(
                    status_code=400, detail=format_pg_error(e)
                )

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
        forbidden_patterns = [
            r"\bdrop\s+database\b",
            r"\balter\s+system\b",
            r"\bpg_shadow\b",
            r"\bpg_authid\b",
            r"\bpg_user\b",
            r"\binformation_schema\b",
            r"\bpassword_hashes\b",
            r"\buser_refresh_tokens\b",
            r"\bgame_hidden\b",
        ]
        for pat in forbidden_patterns:
            if re.search(pat, clean_query, re.IGNORECASE):
                raise HTTPException(
                    status_code=400,
                    detail="Запрещенная операция или доступ к системной таблице",
                )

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
