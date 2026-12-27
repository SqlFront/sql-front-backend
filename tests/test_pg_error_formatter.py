import logging
import unittest
from unittest.mock import MagicMock

import asyncpg
from sqlalchemy.exc import StatementError

from src.utils.pg_error_formatter import (
    extract_pg_message,
    extract_sqlstate,
    format_pg_error,
)

FORBIDDEN_LEAK_TOKENS = ("asyncpg", "sqlalchemy", "<class", "traceback", ".py")


class _FakeDriverError(Exception):
    def __init__(self, text: str, sqlstate: str | None = None, pgcode: str | None = None, cause: BaseException | None = None):
        super().__init__(text)
        if sqlstate is not None:
            self.sqlstate = sqlstate
        if pgcode is not None:
            self.pgcode = pgcode
        if cause is not None:
            self.__cause__ = cause


class _FakeAsyncpgError(Exception):
    def __init__(self, message: str, sqlstate: str | None = None):
        super().__init__(message)
        self.message = message
        if sqlstate is not None:
            self.sqlstate = sqlstate


def _make_statement_error(
    orig: BaseException,
    statement: str = "SELECT secret_col FROM internal_table",
) -> StatementError:
    return StatementError(
        message="Statement failed",
        statement=statement,
        params={"secret": "value"},
        orig=orig,
    )


class TestExtractSqlstate(unittest.TestCase):
    def test_extracts_from_exc_orig_and_cause(self):
        self.assertEqual(
            extract_sqlstate(_FakeDriverError("err", sqlstate="42P01")), "42P01"
        )
        self.assertEqual(
            extract_sqlstate(_FakeDriverError("err", pgcode="42703")), "42703"
        )
        cause = _FakeAsyncpgError("denied", sqlstate="42501")
        wrapped = _make_statement_error(_FakeDriverError("wrapped", cause=cause))
        self.assertEqual(extract_sqlstate(wrapped), "42501")

    def test_query_canceled_error_returns_57014(self):
        exc = asyncpg.exceptions.QueryCanceledError("canceling statement due to statement timeout")
        self.assertEqual(extract_sqlstate(exc), "57014")
        self.assertEqual(extract_sqlstate(_make_statement_error(exc)), "57014")

    def test_returns_none_when_absent(self):
        self.assertIsNone(extract_sqlstate(RuntimeError("plain error")))


class TestExtractPgMessage(unittest.TestCase):
    def test_prefers_cause_message(self):
        cause = _FakeAsyncpgError("Возраст призывника не может быть меньше 16 лет", sqlstate="P0001")
        orig = _FakeDriverError(
            "<class 'asyncpg.exceptions.RaiseError'>: Возраст призывника не может быть меньше 16 лет "
            "(SQLAlchemy asyncpg dialect will now invalidate this connection)",
            sqlstate="P0001",
            cause=cause,
        )
        stmt_err = _make_statement_error(orig)
        self.assertEqual(
            extract_pg_message(stmt_err),
            "Возраст призывника не может быть меньше 16 лет",
        )

    def test_strips_driver_class_prefix_sqlalchemy_notes_and_traceback(self):
        raw = (
            "<class 'asyncpg.exceptions.InsufficientPrivilegeError'>: "
            "permission denied for table decision\n"
            "(SQLAlchemy asyncpg dialect will now invalidate this connection)\n"
            "[SQL: SELECT * FROM decision]\n"
            "(Background on this error at: https://sqlalche.me/e/20/f405)\n"
            "Traceback (most recent call last):\n"
            '  File "/app/src/utils/sql_executor.py", line 129, in execute_sql\n'
        )
        cleaned = extract_pg_message(_FakeDriverError(raw, sqlstate="42501"))
        self.assertEqual(cleaned, "permission denied for table decision")
        for token in FORBIDDEN_LEAK_TOKENS:
            self.assertNotIn(token, cleaned.lower())

    def test_strips_py_paths_from_message(self):
        raw = 'Error in /app/src/api/task.py line 10'
        cleaned = extract_pg_message(RuntimeError(raw))
        self.assertNotIn(".py", cleaned.lower())


class TestFormatPgError(unittest.TestCase):
    def _assert_clean_and_logged(self, exc: BaseException, expected_substr: str):
        mock_logger = MagicMock(spec=logging.Logger)
        result = format_pg_error(exc, logger=mock_logger)

        self.assertIn(expected_substr, result)
        self.assertFalse(
            result.startswith("Ошибка выполнения:"),
            f"format_pg_error must not prepend 'Ошибка выполнения:': {result!r}",
        )
        lowered = result.lower()
        for token in FORBIDDEN_LEAK_TOKENS:
            self.assertNotIn(token, lowered, f"Leaked {token!r} in {result!r}")

        mock_logger.warning.assert_called_once()
        args = mock_logger.warning.call_args[0]
        self.assertIn("sqlstate", args[0].lower())
        return result

    def test_all_required_sqlstates(self):
        cases = [
            (
                "42P01",
                '<class \'asyncpg.exceptions.UndefinedTableError\'>: relation "battles" does not exist',
                "Таблица «battles» не найдена",
            ),
            (
                "42703",
                '<class \'asyncpg.exceptions.UndefinedColumnError\'>: column "ghost_col" does not exist',
                "Столбец «ghost_col» не найден",
            ),
            (
                "42601",
                "<class 'asyncpg.exceptions.PostgresSyntaxError'>: syntax error at or near \"SELEC\"",
                "Ошибка синтаксиса SQL-запроса",
            ),
            (
                "42501",
                "<class 'asyncpg.exceptions.InsufficientPrivilegeError'>: permission denied for table decision",
                "Недостаточно прав для выполнения операции",
            ),
            (
                "42883",
                "<class 'asyncpg.exceptions.UndefinedFunctionError'>: function foo(text) does not exist",
                "Функция или оператор с указанными типами аргументов не найдены",
            ),
            (
                "22P02",
                "<class 'asyncpg.exceptions.InvalidTextRepresentationError'>: invalid input syntax for type integer",
                "Неверный формат или тип данных",
            ),
            (
                "23505",
                "<class 'asyncpg.exceptions.UniqueViolationError'>: duplicate key value violates unique constraint",
                "Нарушение ограничения уникальности",
            ),
            (
                "23503",
                "<class 'asyncpg.exceptions.ForeignKeyViolationError'>: violates foreign key constraint",
                "Нарушение ограничения внешнего ключа",
            ),
            (
                "23514",
                "<class 'asyncpg.exceptions.CheckViolationError'>: violates check constraint",
                "Нарушение ограничения проверки (CHECK)",
            ),
            (
                "23502",
                "<class 'asyncpg.exceptions.NotNullViolationError'>: null value violates not-null constraint",
                "Нарушение ограничения NOT NULL",
            ),
            (
                "P0001",
                "<class 'asyncpg.exceptions.RaiseError'>: Возраст призывника не может быть меньше 16 лет",
                "Возраст призывника не может быть меньше 16 лет",
            ),
            (
                "57014",
                "<class 'asyncpg.exceptions.QueryCanceledError'>: canceling statement due to statement timeout",
                "Время выполнения запроса превышено",
            ),
            (
                "22012",
                "<class 'asyncpg.exceptions.DivisionByZeroError'>: division by zero",
                "division by zero",
            ),
        ]
        for sqlstate, raw_msg, expected in cases:
            with self.subTest(sqlstate=sqlstate):
                orig = _FakeDriverError(
                    raw_msg + " (SQLAlchemy asyncpg dialect will now invalidate)",
                    sqlstate=sqlstate,
                )
                stmt_err = _make_statement_error(orig)
                self._assert_clean_and_logged(stmt_err, expected)

    def test_42P01_and_42703_without_safe_name_fallback(self):
        err_table = _FakeDriverError("relation missing", sqlstate="42P01")
        self._assert_clean_and_logged(err_table, "Таблица или отношение не найдены")

        err_col = _FakeDriverError("column missing", sqlstate="42703")
        self._assert_clean_and_logged(err_col, "Столбец не найден")

    def test_42P01_unsafe_name_not_echoed(self):
        err = _FakeDriverError('relation "asyncpg_secret.py" does not exist', sqlstate="42P01")
        result = self._assert_clean_and_logged(err, "Таблица или отношение не найдены")
        self.assertNotIn("asyncpg", result.lower())

    def test_unknown_and_missing_sqlstate_fallback(self):
        unknown = _FakeDriverError(
            "<class 'asyncpg.exceptions.InternalServerError'>: secret details",
            sqlstate="XX000",
        )
        res = self._assert_clean_and_logged(unknown, "Ошибка выполнения SQL-запроса (код XX000)")
        self.assertNotIn("secret details", res)

        plain = RuntimeError("internal crash at /srv/app.py")
        res_plain = self._assert_clean_and_logged(plain, "Ошибка выполнения SQL-запроса")
        self.assertNotIn("internal crash", res_plain)
        self.assertNotIn("(код", res_plain)

    def test_p0001_with_forbidden_token_sanitized(self):
        err = _FakeDriverError(
            "<class 'asyncpg.exceptions.RaiseError'>: crashed in asyncpg driver",
            sqlstate="P0001",
        )
        res = self._assert_clean_and_logged(err, "Ошибка выполнения SQL-запроса")
        self.assertNotIn("asyncpg", res.lower())


if __name__ == "__main__":
    unittest.main()
