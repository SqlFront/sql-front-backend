--
-- Migration: 020_qa_mission5_tests.sql
-- Change: change-qa-mission5-plpgsql-checker-hardening
-- Description: Harden Mission 5 (PL/pgSQL) task tests (5.1-5.5, task_global_id 106-110)
--              with multi-case isolated test_cases, check_trigger_exists, error substring
--              validation, schema/BIGINT/transaction notes, and aligned equipment_audit terminology.
-- Idempotent: YES (targeted UPDATEs preserving task_global_id, mission_id, task_id).
--

-- Task 5.1 (task_global_id = 106): Возраст призыва (M5-02, M5-06)
UPDATE public.tasks
SET
    title = 'Возраст призыва',
    description = 'Напишите скалярную функцию get_enlistment_age(p_soldier_id INT), возвращающую возраст солдата на момент призыва (год призыва из enlistment_date минус birth_year).

Примечание о типе идентификатора: столбец soldier.id в базе данных имеет тип BIGINT. Допустимо объявить параметр как p_soldier_id INT или p_soldier_id BIGINT. При самопроверке функцией с параметром INT по таблице soldier используйте явное приведение: SELECT id, get_enlistment_age(id::int) FROM soldier;',
    clue = 'Используйте CREATE OR REPLACE FUNCTION get_enlistment_age(p_soldier_id INT) RETURNS INT AS $$ ... $$ LANGUAGE plpgsql; (либо p_soldier_id BIGINT — оба варианта принимаются). Для самопроверки по таблице soldier с параметром INT передавайте id::int.',
    expected_result = $json${
  "mode": "ddl",
  "columns": ["get_enlistment_age"],
  "data": [[18]],
  "test_query": "SELECT get_enlistment_age(1) AS get_enlistment_age;",
  "test_cases": [
    {
      "name": "Солдат 1 (1923 -> 1941)",
      "sql": "SELECT get_enlistment_age(1) AS get_enlistment_age;",
      "expected_data": [[18]]
    },
    {
      "name": "Солдат 2 (1925 -> 1942)",
      "sql": "SELECT get_enlistment_age(2) AS get_enlistment_age;",
      "expected_data": [[17]]
    },
    {
      "name": "Солдат 7 (1917 -> 1942)",
      "sql": "SELECT get_enlistment_age(7) AS get_enlistment_age;",
      "expected_data": [[25]]
    },
    {
      "name": "Солдат 15 (1920 -> 1942)",
      "sql": "SELECT get_enlistment_age(15) AS get_enlistment_age;",
      "expected_data": [[22]]
    }
  ]
}$json$::jsonb
WHERE task_global_id = 106 AND mission_id = 5 AND task_id = 1;

-- Task 5.2 (task_global_id = 107): Бойцы подразделения (M5-08)
UPDATE public.tasks
SET
    title = 'Бойцы подразделения',
    description = 'Напишите табличную функцию get_unit_soldiers(p_unit_name VARCHAR), возвращающую список бойцов, служивших в указанной воинской части.

Сопоставление с названием части p_unit_name должно быть точным (=). Если в указанной части нет бойцов (или часть не найдена), функция должна вернуть пустой набор строк (0 строк).

Формат возвращаемой таблицы (столбцы строго в указанном порядке):
1. full_name (VARCHAR) — полное имя солдата;
2. enlistment_city (VARCHAR) — город призыва солдата.',
    clue = 'Используйте RETURNS TABLE (full_name VARCHAR, enlistment_city VARCHAR) и RETURN QUERY SELECT s.full_name, s.enlistment_city FROM soldier s JOIN military_service ms ON s.id = ms.soldier_id JOIN military_unit mu ON ms.unit_id = mu.id WHERE mu.unit_name = p_unit_name; Используйте INNER JOIN (JOIN), чтобы пустая часть не давала строку из NULL, и строгое равенство (=), а не ILIKE.',
    expected_result = $json${
  "mode": "ddl",
  "columns": ["full_name", "enlistment_city"],
  "data": [["Волкова Елена Сергеевна", "Горький"]],
  "test_query": "SELECT * FROM get_unit_soldiers('1-я морская бригада') ORDER BY full_name;",
  "test_cases": [
    {
      "name": "Часть с одним бойцом (1-я морская бригада)",
      "sql": "SELECT * FROM get_unit_soldiers('1-я морская бригада') ORDER BY full_name;",
      "expected_data": [["Волкова Елена Сергеевна", "Горький"]],
      "order_sensitive": true
    },
    {
      "name": "Часть с несколькими бойцами (62-я армия)",
      "sql": "SELECT * FROM get_unit_soldiers('62-я армия') ORDER BY full_name;",
      "expected_data": [
        ["Павлов Яков Фёдорович", "Волгоград"],
        ["Петров Дмитрий Иванович", "Сталинград"],
        ["Смирнова Анна Васильевна", "Ленинград"]
      ],
      "order_sensitive": true
    },
    {
      "name": "Пустая часть без бойцов (7-я гвардейская миномётная дивизия)",
      "sql": "SELECT * FROM get_unit_soldiers('7-я гвардейская миномётная дивизия') ORDER BY full_name;",
      "expected_data": [],
      "order_sensitive": true
    },
    {
      "name": "Строгое совпадение имени без подстроки ('армия')",
      "sql": "SELECT * FROM get_unit_soldiers('армия') ORDER BY full_name;",
      "expected_data": [],
      "order_sensitive": true
    }
  ]
}$json$::jsonb
WHERE task_global_id = 107 AND mission_id = 5 AND task_id = 2;

-- Task 5.3 (task_global_id = 108): Перевод военнослужащего (M5-03, M5-12)
UPDATE public.tasks
SET
    title = 'Перевод военнослужащего',
    description = 'Напишите хранимую процедуру transfer_soldier(p_soldier_id INT, p_new_unit_id INT), которая переводит солдата в новую часть: закрывает текущую службу (end_date = CURRENT_DATE, где soldier_id = p_soldier_id и end_date IS NULL) и создает новую запись о службе с unit_id = p_new_unit_id и start_date = CURRENT_DATE. Записи о службе остальных солдат должны остаться без изменений.

Важно: проверка выполняется внутри транзакции, поэтому не используйте COMMIT или ROLLBACK в теле процедуры.',
    clue = 'Используйте CREATE OR REPLACE PROCEDURE transfer_soldier(p_soldier_id INT, p_new_unit_id INT) AS $$ BEGIN UPDATE military_service SET end_date = CURRENT_DATE WHERE soldier_id = p_soldier_id AND end_date IS NULL; INSERT INTO military_service (soldier_id, unit_id, start_date) VALUES (p_soldier_id, p_new_unit_id, CURRENT_DATE); END; $$ LANGUAGE plpgsql; (не добавляйте COMMIT/ROLLBACK).',
    expected_result = $json${
  "mode": "ddl",
  "columns": ["unit_id", "started_today", "ended_today", "is_open"],
  "data": [
    [1, false, true, false],
    [2, true, false, true]
  ],
  "test_query": "CALL transfer_soldier(1, 2); SELECT unit_id, COALESCE(start_date = CURRENT_DATE, FALSE) AS started_today, COALESCE(end_date = CURRENT_DATE, FALSE) AS ended_today, (end_date IS NULL) AS is_open FROM military_service WHERE soldier_id = 1 ORDER BY id;",
  "test_cases": [
    {
      "name": "Старая запись солдата 1 закрыта, новая открыта во 2-й части",
      "sql": "CALL transfer_soldier(1, 2); SELECT unit_id, COALESCE(start_date = CURRENT_DATE, FALSE) AS started_today, COALESCE(end_date = CURRENT_DATE, FALSE) AS ended_today, (end_date IS NULL) AS is_open FROM military_service WHERE soldier_id = 1 ORDER BY id;",
      "expected_data": [
        [1, false, true, false],
        [2, true, false, true]
      ],
      "order_sensitive": true
    },
    {
      "name": "Записи других солдат не затронуты",
      "sql": "CALL transfer_soldier(1, 2); SELECT COUNT(*)::int AS total_rows, COUNT(*) FILTER (WHERE end_date IS NULL)::int AS open_rows, COUNT(*) FILTER (WHERE soldier_id <> 1 AND end_date = CURRENT_DATE)::int AS others_closed_today, COUNT(*) FILTER (WHERE soldier_id IN (6, 10) AND end_date IS NULL)::int AS other_open_preserved FROM military_service;",
      "expected_data": [[41, 3, 0, 2]]
    }
  ]
}$json$::jsonb
WHERE task_global_id = 108 AND mission_id = 5 AND task_id = 3;

-- Task 5.4 (task_global_id = 109): Аудит поступления снаряжения (M5-04, M5-09, M5-13)
UPDATE public.tasks
SET
    title = 'Аудит поступления снаряжения',
    description = 'Создайте триггерную функцию log_equipment_addition() и триггер trg_after_equipment_insert на таблице equipment (AFTER INSERT FOR EACH ROW), который при добавлении нового снаряжения записывает в таблицу equipment_audit строку с item_name (NEW.item_name) и added_at (CURRENT_DATE).

Таблица equipment содержит учёт разнообразного снаряжения (вооружения, боеприпасов, медикаментов и др.). Таблица журнала аудита equipment_audit (id SERIAL PRIMARY KEY, item_name VARCHAR NOT NULL, added_at DATE DEFAULT CURRENT_DATE) уже существует в базе данных — создавать её через CREATE TABLE не нужно.',
    clue = 'Триггерная функция должна иметь RETURNS TRIGGER, выполнять INSERT INTO equipment_audit (item_name, added_at) VALUES (NEW.item_name, CURRENT_DATE); RETURN NEW; а триггер: CREATE TRIGGER trg_after_equipment_insert AFTER INSERT ON equipment FOR EACH ROW EXECUTE FUNCTION log_equipment_addition(); Таблица equipment_audit уже создана.',
    expected_result = $json${
  "mode": "ddl",
  "columns": ["id", "item_name", "audit_item_name", "valid_added_at"],
  "data": [[9999, "Тестовый образец", "Тестовый образец", true]],
  "test_query": "INSERT INTO equipment (id, unit_id, equipment_type, item_name, quantity, last_replenishment) VALUES (9999, 1, 'тест', 'Тестовый образец', 1, CURRENT_DATE); SELECT e.id, e.item_name, ea.item_name AS audit_item_name, (ea.added_at IS NOT NULL AND ea.added_at = CURRENT_DATE) AS valid_added_at FROM equipment e JOIN equipment_audit ea ON ea.item_name = e.item_name WHERE e.id = 9999;",
  "test_cases": [
    {
      "name": "Проверка определения триггера trg_after_equipment_insert",
      "check_trigger_exists": {
        "schema": "public",
        "table": "equipment",
        "trigger_name": "trg_after_equipment_insert",
        "timing": "AFTER",
        "event": "INSERT",
        "orientation": "ROW"
      }
    },
    {
      "name": "Реальная вставка в equipment и корректная запись в equipment_audit",
      "sql": "INSERT INTO equipment (id, unit_id, equipment_type, item_name, quantity, last_replenishment) VALUES (9999, 1, 'тест', 'Тестовый образец', 1, CURRENT_DATE); SELECT e.id, e.item_name, ea.item_name AS audit_item_name, (ea.added_at IS NOT NULL AND ea.added_at = CURRENT_DATE) AS valid_added_at FROM equipment e JOIN equipment_audit ea ON ea.item_name = e.item_name WHERE e.id = 9999;",
      "expected_data": [[9999, "Тестовый образец", "Тестовый образец", true]]
    },
    {
      "name": "Отсутствие дублей в equipment_audit",
      "sql": "INSERT INTO equipment (id, unit_id, equipment_type, item_name, quantity, last_replenishment) VALUES (9999, 1, 'тест', 'Тестовый образец', 1, CURRENT_DATE); SELECT COUNT(*)::int AS audit_count FROM equipment_audit;",
      "expected_data": [[1]]
    }
  ]
}$json$::jsonb
WHERE task_global_id = 109 AND mission_id = 5 AND task_id = 4;

-- Task 5.5 (task_global_id = 110): Контроль возраста призыва (M5-05, M5-10, M5-11, E7)
UPDATE public.tasks
SET
    title = 'Контроль возраста призыва',
    description = 'Создайте триггерную функцию validate_soldier_age() и триггер trg_before_soldier_insert на таблице soldier (BEFORE INSERT FOR EACH ROW), который проверяет возраст бойца: если EXTRACT(YEAR FROM NEW.enlistment_date) - NEW.birth_year < 16, вызывается ошибка RAISE EXCEPTION ''Возраст призывника не может быть меньше 16 лет''.

Для бойцов от 16 лет и старше (включая ровно 16) триггер обязан возвращать NEW и разрешать вставку строки в таблицу soldier.',
    clue = 'В теле триггерной функции проверьте IF (EXTRACT(YEAR FROM NEW.enlistment_date) - NEW.birth_year) < 16 THEN RAISE EXCEPTION ''Возраст призывника не может быть меньше 16 лет''; END IF; RETURN NEW;',
    expected_result = $json${
  "mode": "ddl",
  "columns": ["Результат"],
  "data": [["Исключение успешно перехвачено: Возраст призывника не может быть меньше 16 лет"]],
  "expect_error": true,
  "test_query": "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) VALUES (9999, 'Малолетний боец', 1930, 'рядовой', 'пехота', 'Москва', '1941-01-01');",
  "test_cases": [
    {
      "name": "Проверка определения триггера trg_before_soldier_insert",
      "check_trigger_exists": {
        "schema": "public",
        "table": "soldier",
        "trigger_name": "trg_before_soldier_insert",
        "timing": "BEFORE",
        "event": "INSERT",
        "orientation": "ROW"
      }
    },
    {
      "name": "Блокировка недопустимого возраста (11 лет)",
      "sql": "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) VALUES (9999, 'Малолетний боец', 1930, 'рядовой', 'пехота', 'Москва', '1941-01-01');",
      "expect_error": true,
      "expected_error_substring": "Возраст призывника не может быть меньше 16 лет"
    },
    {
      "name": "Блокировка граничного недопустимого возраста (15 лет)",
      "sql": "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) VALUES (9996, 'Несовершеннолетний боец', 1926, 'рядовой', 'пехота', 'Москва', '1941-06-22');",
      "expect_error": true,
      "expected_error_substring": "Возраст призывника не может быть меньше 16 лет"
    },
    {
      "name": "Разрешение граничного допустимого возраста (ровно 16 лет)",
      "sql": "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) VALUES (9998, 'Боец шестнадцати лет', 1925, 'рядовой', 'пехота', 'Москва', '1941-06-22'); SELECT id, full_name FROM soldier WHERE id = 9998;",
      "expect_error": false,
      "expected_data": [[9998, "Боец шестнадцати лет"]]
    },
    {
      "name": "Разрешение допустимого возраста (21 год)",
      "sql": "INSERT INTO soldier (id, full_name, birth_year, rank, branch, enlistment_city, enlistment_date) VALUES (9997, 'Взрослый боец', 1920, 'рядовой', 'пехота', 'Москва', '1941-06-22'); SELECT id, full_name FROM soldier WHERE id = 9997;",
      "expect_error": false,
      "expected_data": [[9997, "Взрослый боец"]]
    }
  ]
}$json$::jsonb
WHERE task_global_id = 110 AND mission_id = 5 AND task_id = 5;
