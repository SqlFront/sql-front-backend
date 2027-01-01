-- ============================================================================
-- Migration: 021_qa_dml_critical_major_tasks.sql
-- Database: users_db
-- Change: change-qa-dml-critical-and-major-tasks (Wave 2B: 8 critical + 25 major)
-- Description:
--   1. Update 28 DML tasks (Missions 0-2) with unambiguous descriptions, aligned
--      clues, correct_query, Change 3 metadata, and PG15-recomputed expected_result.
--   2. Sync Mission 5 Tasks 5.2 (gid=107) and 5.3 (gid=108) after game_db 004.
--   3. Create idempotent qa_score_refunds audit table and refund pre-first-solve
--      penalties for the 8 critical broken DML tasks (4,14,40,64,76,54,57,82).
-- ============================================================================

-- Task 0.3 (task_global_id = 4)
UPDATE public.tasks
SET description = $desc$Найдите количество воинских частей из таблицы military_unit, в которых по данным military_service числится не более 2 уникальных военнослужащих (COUNT(DISTINCT ms.soldier_id) <= 2). Части без записей в military_service имеют численность 0 и также должны учитываться. Вычисленный столбец назовите answer.

Поля в результирующей таблице: `answer`$desc$,
    clue = $clue$Соедините military_unit с military_service через LEFT JOIN, сгруппируйте по mu.id, отфильтруйте через HAVING COUNT(DISTINCT ms.soldier_id) <= 2 и подсчитайте число таких частей во внешнем запросе.$clue$,
    correct_query = $sql$SELECT COUNT(*)::int AS answer
FROM (
    SELECT mu.id
    FROM military_unit mu
    LEFT JOIN military_service ms ON ms.unit_id = mu.id
    GROUP BY mu.id
    HAVING COUNT(DISTINCT ms.soldier_id) <= 2
) sub;$sql$,
    expected_result = $json${"columns": ["answer"], "data": [[17]], "row_count": 1, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 4;

-- Task 0.12 (task_global_id = 13)
UPDATE public.tasks
SET description = $desc$Выявите бои, в названии которых без учёта регистра встречаются слова «освобождение» или «оборона». Это поможет классифицировать сражения по их целям.

Поля в результирующей таблице: `battle_name`$desc$,
    clue = $clue$Используйте регистронезависимый оператор регулярных выражений `~*` с альтернативой `|`: `battle_name ~* '(освобождение|оборона)'` (или `ILIKE`).$clue$,
    correct_query = $sql$SELECT battle_name
FROM battle
WHERE battle_name ~* '(освобождение|оборона)';$sql$,
    expected_result = $json${"columns": ["battle_name"], "data": [["Оборона Брестской крепости"], ["Оборона Заполярья"], ["Оборона Севастополя"], ["Оборона Тулы"], ["Освобождение Киева"], ["Освобождение Минска"]], "row_count": 6, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 13;

-- Task 0.13 (task_global_id = 14)
UPDATE public.tasks
SET description = $desc$Подсчитайте количество уникальных солдат (COUNT(DISTINCT ms.soldier_id)) в каждой воинской части из таблицы military_unit и выведите названия этих подразделений. Части без бойцов выведите со значением 0. Отсортируйте результат по названию части (unit_name) в алфавитном порядке.

Поля в результирующей таблице: `unit_name`, `total_soldiers`$desc$,
    clue = $clue$Соедините military_unit и military_service через LEFT JOIN (чтобы сохранить части без бойцов со значением 0), сгруппируйте по mu.id, mu.unit_name, выведите COUNT(DISTINCT ms.soldier_id)::int AS total_soldiers и отсортируйте по mu.unit_name.$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       COUNT(DISTINCT ms.soldier_id)::int AS total_soldiers
FROM military_unit mu
LEFT JOIN military_service ms ON mu.id = ms.unit_id
GROUP BY mu.id, mu.unit_name
ORDER BY mu.unit_name;$sql$,
    expected_result = $json${"columns": ["unit_name", "total_soldiers"], "data": [["1-й отдельный чехословацкий батальон", 3], ["1-я гвардейская танковая армия", 5], ["1-я морская бригада", 3], ["101-й инженерно-сапёрный батальон", 2], ["101-й полк НКВД", 2], ["101-й учебный полк", 2], ["106-я стрелковая дивизия", 2], ["14-я отдельная штрафная рота", 3], ["150-я стрелковая дивизия", 3], ["16-я воздушная армия", 4], ["2-я ударная армия", 2], ["225-й отдельный инженерный батальон", 2], ["28-я дивизия народного ополчения", 2], ["3-я воздушная армия", 2], ["316-я стрелковая дивизия", 4], ["369-й отдельный батальон морской пехоты", 2], ["37-й гвардейский миномётный полк", 2], ["46-й гвардейский ночной бомбардировочный полк", 3], ["586-й женский истребительный авиаполк", 3], ["62-я армия", 4], ["64-я стрелковая дивизия", 2], ["7-я гвардейская миномётная дивизия", 0], ["8-я гвардейская армия", 3], ["88-й отдельный лыжный батальон", 2], ["95-я запасная стрелковая бригада", 2], ["Отдельная медико-санитарная рота", 3], ["Отдельный батальон связи №45", 2], ["Отдельный отряд собак-истребителей танков", 2], ["Отдельный отряд собак-миноискателей", 2]], "row_count": 29, "order_required": true, "order_keys": [{"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 14;

-- Task 0.16 (task_global_id = 16)
UPDATE public.tasks
SET description = $desc$Найдите самую раннюю и позднюю даты создания воинских частей в таблице military_unit. Это отразит этапы развития армии.

Поля в результирующей таблице: `min`, `max`$desc$,
    clue = $clue$Используйте агрегатные функции `MIN(formation_date)` и `MAX(formation_date)` по таблице `military_unit`.$clue$,
    correct_query = $sql$SELECT MIN(formation_date) AS min,
       MAX(formation_date) AS max
FROM military_unit;$sql$,
    expected_result = $json${"columns": ["min", "max"], "data": [["1941-06-25", "1944-01-10"]], "row_count": 1, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 16;

-- Task 0.21 (task_global_id = 21)
UPDATE public.tasks
SET description = $desc$Вычислите выборочную несмещённую дисперсию боевой эффективности (VAR_SAMP / VARIANCE, деление на n - 1) для каждого типа частей (unit_type). Если к типу относится только одна часть с заданной эффективностью, оставьте значение NULL. Назовите столбец variance и отсортируйте результат по алфавиту unit_type.

Поля в результирующей таблице: `unit_type`, `variance`$desc$,
    clue = $clue$Сгруппируйте military_unit по unit_type, примените VAR_SAMP(combat_efficiency)::float AS variance (синоним VARIANCE()) и отсортируйте по unit_type.$clue$,
    correct_query = $sql$SELECT unit_type,
       VAR_SAMP(combat_efficiency)::float AS variance
FROM military_unit
GROUP BY unit_type
ORDER BY unit_type;$sql$,
    expected_result = $json${"columns": ["unit_type", "variance"], "data": [["авиация", 27.4625], ["инженерные войска", 0.02], ["лыжные войска", null], ["медицинская", null], ["морская пехота", 21.125], ["общевойсковая", 145.62333333333333], ["пехота", 137.3995238095238], ["реактивная артиллерия", 18.0], ["резерв", null], ["связисты", null], ["спецназ", 68.94333333333333], ["танковые войска", null]], "row_count": 12, "order_required": true, "order_keys": [{"column": "unit_type", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 21;

-- Task 0.31 (task_global_id = 31)
UPDATE public.tasks
SET description = $desc$Определите солдат, которые были старше всех (имели минимальный birth_year) в своём подразделении по данным military_service. Если в подразделении служит один солдат или несколько бойцов одного самого старшего года рождения, они также включаются в результат.

Поля в результирующей таблице: `full_name`$desc$,
    clue = $clue$Примените коррелированный подзапрос с `birth_year <= ALL (...)` или сравнением с `MIN(birth_year)` внутри того же `unit_id` по `military_service`.$clue$,
    correct_query = $sql$SELECT s.full_name
FROM soldier s
WHERE EXISTS (
    SELECT 1
    FROM military_service ms
    WHERE ms.soldier_id = s.id
      AND s.birth_year <= ALL (
          SELECT s2.birth_year
          FROM soldier s2
          JOIN military_service ms2 ON s2.id = ms2.soldier_id
          WHERE ms2.unit_id = ms.unit_id
      )
);$sql$,
    expected_result = $json${"columns": ["full_name"], "data": [["Антонов Глеб Викторович"], ["Белов Дмитрий Николаевич"], ["Беляев Павел Дмитриевич"], ["Борисов Фёдор Петрович"], ["Буданова Екатерина Васильевна"], ["Волкова Елена Сергеевна"], ["Горбачёв Алексей Дмитриевич"], ["Гришин Алексей Петрович"], ["Громов Михаил Сергеевич"], ["Гусев Николай Васильевич"], ["Денисов Максим Игоревич"], ["Егоров Павел Николаевич"], ["Ершова Мария Алексеевна"], ["Жуков Андрей Григорьевич"], ["Жукова Елена Викторовна"], ["Жуковский Виктор Михайлович"], ["Ковалёва Ольга Дмитриевна"], ["Кузнецов Пётр Васильевич"], ["Лебедев Константин Петрович"], ["Марков Евгений Андреевич"], ["Медведева Ирина Павловна"], ["Морозов Иван Кузьмич"], ["Орлова Вера Павловна"], ["Попов Игорь Дмитриевич"], ["Распопова Нина Максимовна"], ["Романов Алексей Семёнович"], ["Савельев Роман Олегович"], ["Сидоров Василий Павлович"], ["Сидорова Екатерина Петровна"], ["Смирнов Василий Иванович"], ["Ткаченко Иван Григорьевич"], ["Фёдоров Игорь Васильевич"]], "row_count": 32, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 31;

-- Task 1.1 (task_global_id = 37)
UPDATE public.tasks
SET description = $desc$Рассчитайте суммарное количество боеприпасов (equipment_type = 'боеприпасы') по каждой воинской части, дислоцированной в Сталинграде (military_unit.location = 'Сталинград'); соединение с таблицей battle не требуется. Отсортируйте результат по возрастанию unit_id.

Поля в результирующей таблице: `unit_id`, `total_ammo`$desc$,
    clue = $clue$Соедините military_unit и equipment, отфильтруйте mu.location = 'Сталинград' и e.equipment_type = 'боеприпасы', сгруппируйте по mu.id и отсортируйте по mu.id.$clue$,
    correct_query = $sql$SELECT mu.id AS unit_id,
       SUM(e.quantity)::int AS total_ammo
FROM military_unit mu
JOIN equipment e ON mu.id = e.unit_id
WHERE mu.location = 'Сталинград'
  AND e.equipment_type = 'боеприпасы'
GROUP BY mu.id
ORDER BY mu.id;$sql$,
    expected_result = $json${"columns": ["unit_id", "total_ammo"], "data": [[2, 121000], [13, 6000], [18, 6000], [21, 18000], [26, 28000]], "row_count": 5, "order_required": true, "order_keys": [{"column": "unit_id", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 37;

-- Task 1.3 (task_global_id = 38)
UPDATE public.tasks
SET description = $desc$Выявите 20 солдат, участвовавших в наибольшем количестве сражений, и присвойте им ранги. Вычисленные столбцы назовите battles_participated и hero_rank. Учитывайте только те сражения, даты проведения которых пересекаются с периодом службы бойца в части (ms.start_date <= b.end_date и (ms.end_date IS NULL или ms.end_date >= b.start_date)). Присвойте ранг функцией DENSE_RANK() по убыванию числа сражений (бойцам с равным количеством сражений присваивается одинаковый ранг). Отсортируйте результат по возрастанию hero_rank, а при равенстве — по алфавиту full_name, и выведите первые 20 строк.

Поля в результирующей таблице: `full_name`, `battles_participated`, `hero_rank`$desc$,
    clue = $clue$Соедините soldier, military_service, battle_military_unit и battle с проверкой пересечения дат. Используйте DENSE_RANK() OVER (ORDER BY COUNT(DISTINCT b.id) DESC) без full_name внутри окна, а алфавитную сортировку укажите во внешнем ORDER BY hero_rank, s.full_name LIMIT 20.$clue$,
    correct_query = $sql$SELECT s.full_name,
       COUNT(DISTINCT b.id)::int AS battles_participated,
       DENSE_RANK() OVER (ORDER BY COUNT(DISTINCT b.id) DESC)::int AS hero_rank
FROM soldier s
JOIN military_service ms ON s.id = ms.soldier_id
JOIN battle_military_unit bmu ON ms.unit_id = bmu.unit_id
JOIN battle b ON bmu.battle_id = b.id
WHERE ms.start_date <= b.end_date
  AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)
GROUP BY s.id, s.full_name
ORDER BY hero_rank, s.full_name
LIMIT 20;$sql$,
    expected_result = $json${"columns": ["full_name", "battles_participated", "hero_rank"], "data": [["Ивановский Виктор Олегович", 6, 1], ["Сорокин Владимир Иванович", 6, 1], ["Жуковский Виктор Михайлович", 4, 2], ["Кузнецов Пётр Васильевич", 4, 2], ["Куликов Сергей Иванович", 4, 2], ["Михайлов Олег Сергеевич", 4, 2], ["Никулина Евдокия Андреевна", 4, 2], ["Орлова Вера Павловна", 4, 2], ["Попов Игорь Дмитриевич", 4, 2], ["Смирнов Василий Иванович", 4, 2], ["Тихонова Анна Григорьевна", 4, 2], ["Беляев Павел Дмитриевич", 3, 3], ["Громова Екатерина Ивановна", 3, 3], ["Иванов Алексей Петрович", 3, 3], ["Карпов Степан Ильич", 3, 3], ["Козлов Николай Семёнович", 3, 3], ["Павлов Яков Фёдорович", 3, 3], ["Петров Дмитрий Иванович", 3, 3], ["Распопова Нина Максимовна", 3, 3], ["Смирнова Анна Васильевна", 3, 3]], "row_count": 20, "order_required": true, "order_keys": [{"column": "hero_rank", "direction": "asc", "mode": "value"}, {"column": "full_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 38;

-- Task 1.4 (task_global_id = 39)
UPDATE public.tasks
SET description = $desc$Выведите для каждого военного подразделения, в котором есть личный состав и задана исходная боевая эффективность (combat_efficiency IS NOT NULL), его исходную и скорректированную боевую эффективность. Корректировка рассчитывается пропорционально доле безвозвратных потерь (статусы «убит» и «пропал без вести») от общей численности личного состава подразделения: loss_percentage = ROUND(100.0 * потери / всего, 2), adjusted_efficiency = ROUND(combat_efficiency * (1.0 - 1.0 * потери / всего), 2) от неокруглённой доли. Отсортируйте результат по убыванию initial_efficiency, затем по алфавиту unit_name.

Поля в результирующей таблице: `unit_name`, `initial_efficiency`, `loss_percentage`, `adjusted_efficiency`$desc$,
    clue = $clue$Соедините military_unit, military_service и soldier (INNER JOIN исключит части без бойцов), добавьте WHERE mu.combat_efficiency IS NOT NULL и используйте условную агрегацию COUNT(DISTINCT s.id) FILTER (WHERE s.status IN ('убит', 'пропал без вести')).$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       mu.combat_efficiency::float AS initial_efficiency,
       ROUND(100.0 * COUNT(DISTINCT s.id) FILTER (WHERE s.status IN ('убит', 'пропал без вести')) / COUNT(DISTINCT s.id), 2)::float AS loss_percentage,
       ROUND(mu.combat_efficiency * (1.0 - 1.0 * COUNT(DISTINCT s.id) FILTER (WHERE s.status IN ('убит', 'пропал без вести')) / COUNT(DISTINCT s.id)), 2)::float AS adjusted_efficiency
FROM military_unit mu
JOIN military_service ms ON ms.unit_id = mu.id
JOIN soldier s ON s.id = ms.soldier_id
WHERE mu.combat_efficiency IS NOT NULL
GROUP BY mu.id, mu.unit_name, mu.combat_efficiency
ORDER BY mu.combat_efficiency DESC, mu.unit_name;$sql$,
    expected_result = $json${"columns": ["unit_name", "initial_efficiency", "loss_percentage", "adjusted_efficiency"], "data": [["8-я гвардейская армия", 98.5, 0.0, 98.5], ["150-я стрелковая дивизия", 97.8, 0.0, 97.8], ["46-й гвардейский ночной бомбардировочный полк", 96.7, 0.0, 96.7], ["37-й гвардейский миномётный полк", 96.5, 50.0, 48.25], ["101-й полк НКВД", 96.2, 50.0, 48.1], ["1-я гвардейская танковая армия", 95.0, 20.0, 76.0], ["586-й женский истребительный авиаполк", 94.1, 33.33, 62.73], ["64-я стрелковая дивизия", 92.4, 0.0, 92.4], ["62-я армия", 92.3, 50.0, 46.15], ["Отдельная медико-санитарная рота", 91.7, 33.33, 61.13], ["225-й отдельный инженерный батальон", 89.7, 50.0, 44.85], ["101-й инженерно-сапёрный батальон", 89.5, 0.0, 89.5], ["106-я стрелковая дивизия", 89.3, 50.0, 44.65], ["16-я воздушная армия", 88.9, 0.0, 88.9], ["369-й отдельный батальон морской пехоты", 88.9, 0.0, 88.9], ["316-я стрелковая дивизия", 85.5, 50.0, 42.75], ["Отдельный батальон связи №45", 85.2, 0.0, 85.2], ["1-й отдельный чехословацкий батальон", 85.0, 66.67, 28.33], ["3-я воздушная армия", 85.0, 100.0, 0.0], ["1-я морская бригада", 82.4, 100.0, 0.0], ["Отдельный отряд собак-истребителей танков", 82.4, 0.0, 82.4], ["Отдельный отряд собак-миноискателей", 81.3, 0.0, 81.3], ["2-я ударная армия", 75.2, 0.0, 75.2], ["88-й отдельный лыжный батальон", 73.9, 50.0, 36.95], ["28-я дивизия народного ополчения", 69.8, 50.0, 34.9], ["101-й учебный полк", 68.3, 0.0, 68.3], ["14-я отдельная штрафная рота", 65.8, 33.33, 43.87]], "row_count": 27, "order_required": true, "order_keys": [{"column": "initial_efficiency", "direction": "desc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 39;

-- Task 1.5 (task_global_id = 40)
UPDATE public.tasks
SET description = $desc$Для воинских частей, дислоцированных в Курске (military_unit.location = 'Курск'), рассчитайте суммарный объём снабжения total = SUM(quantity) по каждой паре (unit_name, equipment_type) и определите общий рейтинг среди всех таких строк функцией RANK() OVER (ORDER BY SUM(quantity) DESC) (большему объёму соответствует ранг 1). Части без записей в equipment не выводите. Отсортируйте результат по supply_rank, затем по unit_name и equipment_type.

Поля в результирующей таблице: `unit_name`, `equipment_type`, `total`, `supply_rank`$desc$,
    clue = $clue$Соедините military_unit и equipment с фильтром mu.location = 'Курск', сгруппируйте по mu.id, mu.unit_name, e.equipment_type и примените RANK() OVER (ORDER BY SUM(e.quantity) DESC) без PARTITION BY.$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       e.equipment_type,
       SUM(e.quantity)::int AS total,
       RANK() OVER (ORDER BY SUM(e.quantity) DESC)::int AS supply_rank
FROM military_unit mu
JOIN equipment e ON mu.id = e.unit_id
WHERE mu.location = 'Курск'
GROUP BY mu.id, mu.unit_name, e.equipment_type
ORDER BY supply_rank, mu.unit_name, e.equipment_type;$sql$,
    expected_result = $json${"columns": ["unit_name", "equipment_type", "total", "supply_rank"], "data": [["101-й инженерно-сапёрный батальон", "боеприпасы", 18000, 1], ["1-я гвардейская танковая армия", "боеприпасы", 4200, 2], ["Отдельный отряд собак-истребителей танков", "медицина", 310, 3], ["16-я воздушная армия", "медицина", 190, 4], ["225-й отдельный инженерный батальон", "инженерное", 64, 5], ["1-я гвардейская танковая армия", "танки", 58, 6], ["1-я гвардейская танковая армия", "связь", 45, 7], ["16-я воздушная армия", "самолёты", 45, 7]], "row_count": 8, "order_required": true, "order_keys": [{"column": "supply_rank", "direction": "asc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}, {"column": "equipment_type", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 40;

-- Task 1.6 (task_global_id = 64)
UPDATE public.tasks
SET description = $desc$Проанализируйте снаряжение частей морской пехоты (unit_type = 'морская пехота'), дислоцированных в Севастополе (location = 'Севастополь'). Для каждого типа снаряжения (equipment_type) выведите суммарное количество (total) и перечень уникальных названий предметов (items) в алфавитном порядке через запятую с пробелом (', '). Отсортируйте результат по equipment_type.

Поля в результирующей таблице: `equipment_type`, `total`, `items`$desc$,
    clue = $clue$Соедините military_unit и equipment с фильтром mu.unit_type = 'морская пехота' AND mu.location = 'Севастополь', сгруппируйте по e.equipment_type и примените STRING_AGG(DISTINCT e.item_name, ', ' ORDER BY e.item_name).$clue$,
    correct_query = $sql$SELECT e.equipment_type,
       SUM(e.quantity)::int AS total,
       STRING_AGG(DISTINCT e.item_name, ', ' ORDER BY e.item_name) AS items
FROM military_unit mu
JOIN equipment e ON mu.id = e.unit_id
WHERE mu.unit_type = 'морская пехота'
  AND mu.location = 'Севастополь'
GROUP BY e.equipment_type
ORDER BY e.equipment_type;$sql$,
    expected_result = $json${"columns": ["equipment_type", "total", "items"], "data": [["боеприпасы", 22000, "Патроны 7.62 мм"], ["медицина", 220, "Аптечки полевые"], ["миномёты", 42, "50-мм ротный миномёт РМ-38, 82-мм батальонный миномёт БМ-37"], ["оружие", 320, "Винтовка СВТ-40"]], "row_count": 4, "order_required": true, "order_keys": [{"column": "equipment_type", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 64;

-- Task 1.8 (task_global_id = 77)
UPDATE public.tasks
SET description = $desc$Выведите список солдат, призванных в 1942 году (по дате призыва soldier.enlistment_date). Для каждого солдата выведите полное имя (full_name) и название подразделения из military_service (unit_name). Отсортируйте результат по full_name, затем по unit_name. Это поможет анализировать мобилизацию в критический период.

Поля в результирующей таблице: `full_name`, `unit_name`$desc$,
    clue = $clue$Соедините soldier, military_service и military_unit, отфильтруйте по EXTRACT(YEAR FROM s.enlistment_date) = 1942 и отсортируйте по s.full_name, mu.unit_name.$clue$,
    correct_query = $sql$SELECT s.full_name,
       mu.unit_name
FROM soldier s
JOIN military_service ms ON s.id = ms.soldier_id
JOIN military_unit mu ON ms.unit_id = mu.id
WHERE EXTRACT(YEAR FROM s.enlistment_date) = 1942
ORDER BY s.full_name, mu.unit_name;$sql$,
    expected_result = $json${"columns": ["full_name", "unit_name"], "data": [["Белов Дмитрий Николаевич", "1-й отдельный чехословацкий батальон"], ["Буданова Екатерина Васильевна", "586-й женский истребительный авиаполк"], ["Власов Артём Сергеевич", "95-я запасная стрелковая бригада"], ["Громов Михаил Сергеевич", "2-я ударная армия"], ["Давыдов Юрий Михайлович", "101-й учебный полк"], ["Ершова Мария Алексеевна", "95-я запасная стрелковая бригада"], ["Жукова Елена Викторовна", "Отдельный батальон связи №45"], ["Захаров Илья Константинович", "14-я отдельная штрафная рота"], ["Иванов Сергей Викторович", "316-я стрелковая дивизия"], ["Иванова Светлана Николаевна", "586-й женский истребительный авиаполк"], ["Киселёва Вера Николаевна", "Отдельная медико-санитарная рота"], ["Ковалёва Ольга Дмитриевна", "Отдельный отряд собак-миноискателей"], ["Комаров Дмитрий Алексеевич", "16-я воздушная армия"], ["Крылов Андрей Фёдорович", "14-я отдельная штрафная рота"], ["Куликов Сергей Иванович", "37-й гвардейский миномётный полк"], ["Литвяк Лидия Владимировна", "586-й женский истребительный авиаполк"], ["Медведева Ирина Павловна", "Отдельная медико-санитарная рота"], ["Мельникова Галина Ивановна", "1-й отдельный чехословацкий батальон"], ["Морозова Анна Сергеевна", "101-й инженерно-сапёрный батальон"], ["Никулина Евдокия Андреевна", "46-й гвардейский ночной бомбардировочный полк"], ["Павлов Яков Фёдорович", "62-я армия"], ["Распопова Нина Максимовна", "46-й гвардейский ночной бомбардировочный полк"], ["Семёнова Валентина Михайловна", "101-й полк НКВД"], ["Сидоров Василий Павлович", "14-я отдельная штрафная рота"], ["Смирнова Анна Васильевна", "62-я армия"], ["Соколова Ольга Ивановна", "16-я воздушная армия"], ["Ткаченко Григорий Петрович", "Отдельная медико-санитарная рота"], ["Фомин Виктор Степанович", "16-я воздушная армия"], ["Фёдорова Мария Ивановна", "316-я стрелковая дивизия"]], "row_count": 29, "order_required": true, "order_keys": [{"column": "full_name", "direction": "asc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 77;

-- Task 1.9 (task_global_id = 41)
UPDATE public.tasks
SET description = $desc$Рассчитайте суммарный объем артиллерии (total) и среднее количество артиллерийского вооружения на одного уникального военнослужащего (per_soldier) в частях, дислоцированных в Сталинграде (mu.location = 'Сталинград') и имеющих вооружение типа «артиллерия» (e.equipment_type = 'артиллерия'). В знаменателе учитывайте COUNT(DISTINCT ms.soldier_id) только тех сталинградских частей, где есть артиллерия, и округлите per_soldier до 2 знаков.

Поля в результирующей таблице: `equipment_type`, `total`, `per_soldier`$desc$,
    clue = $clue$Используйте CTE для подсчёта суммарной артиллерии в Сталинграде и числа уникальных бойцов (COUNT(DISTINCT ms.soldier_id)) в тех же частях с артиллерией, затем разделите с NULLIF(..., 0) и округлением до 2 знаков.$clue$,
    correct_query = $sql$WITH stalingrad_artillery AS (
    SELECT e.equipment_type,
           SUM(e.quantity) AS total_qty
    FROM military_unit mu
    JOIN equipment e ON mu.id = e.unit_id
    WHERE mu.location = 'Сталинград'
      AND e.equipment_type = 'артиллерия'
    GROUP BY e.equipment_type
),
stalingrad_soldiers AS (
    SELECT COUNT(DISTINCT ms.soldier_id) AS soldiers_count
    FROM military_service ms
    JOIN military_unit mu ON ms.unit_id = mu.id
    WHERE mu.location = 'Сталинград'
      AND EXISTS (
          SELECT 1
          FROM equipment e
          WHERE e.unit_id = mu.id
            AND e.equipment_type = 'артиллерия'
      )
)
SELECT sa.equipment_type,
       sa.total_qty::int AS total,
       ROUND(sa.total_qty::numeric / NULLIF(ss.soldiers_count, 0), 2)::float AS per_soldier
FROM stalingrad_artillery sa
CROSS JOIN stalingrad_soldiers ss;$sql$,
    expected_result = $json${"columns": ["equipment_type", "total", "per_soldier"], "data": [["артиллерия", 40, 6.67]], "row_count": 1, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 41;

-- Task 1.12 (task_global_id = 76)
UPDATE public.tasks
SET description = $desc$Проанализируйте динамику потерь среди погибших солдат (status = 'убит') за 1942 год, считая месяцем гибели месяц окончания службы (EXTRACT(MONTH FROM military_service.end_date) при end_date IS NOT NULL). Выведите только те месяцы 1942 года, в которых есть погибшие: номер месяца числом (month), количество погибших именно в этом месяце (killed, не нарастающим итогом) и трёхмесячное скользящее среднее по строкам выборки (moving_avg = AVG(killed) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)), округлённое до 2 знаков. Отсортируйте результат по month.

Поля в результирующей таблице: `month`, `killed`, `moving_avg`$desc$,
    clue = $clue$В CTE сгруппируйте бойцов со статусом 'убит' и EXTRACT(YEAR FROM ms.end_date) = 1942 по месяцу окончания службы (military_service.end_date), затем в основном запросе примените ROUND(AVG(killed) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)::numeric, 2)::float.$clue$,
    correct_query = $sql$WITH monthly_losses AS (
    SELECT EXTRACT(MONTH FROM ms.end_date)::int AS month,
           COUNT(DISTINCT s.id)::int AS killed
    FROM soldier s
    JOIN military_service ms ON s.id = ms.soldier_id
    WHERE s.status = 'убит'
      AND ms.end_date IS NOT NULL
      AND EXTRACT(YEAR FROM ms.end_date) = 1942
    GROUP BY EXTRACT(MONTH FROM ms.end_date)::int
)
SELECT month,
       killed,
       ROUND(AVG(killed) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)::numeric, 2)::float AS moving_avg
FROM monthly_losses
ORDER BY month;$sql$,
    expected_result = $json${"columns": ["month", "killed", "moving_avg"], "data": [[1, 1, 1.0], [3, 2, 1.5], [5, 1, 1.33], [6, 1, 1.33], [8, 2, 1.33], [11, 2, 1.67]], "row_count": 6, "order_required": true, "order_keys": [{"column": "month", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte", "window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 76;

-- Task 1.14 (task_global_id = 54)
UPDATE public.tasks
SET description = $desc$Определите общий накопительный итог поставок боеприпасов (equipment_type = 'боеприпасы') в 1942 году (EXTRACT(YEAR FROM last_replenishment) = 1942) по всем подразделениям без разбиения по частям. Накопление считайте нарастающим итогом с сортировкой окна и результата по (e.last_replenishment, mu.unit_name, e.id) в рамке ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW. Выведите название подразделения (unit_name), дату пополнения (last_replenishment) и накопительный итог (cumulative_ammo).

Поля в результирующей таблице: `unit_name`, `last_replenishment`, `cumulative_ammo`$desc$,
    clue = $clue$Соедините equipment и military_unit с фильтром e.equipment_type = 'боеприпасы' AND EXTRACT(YEAR FROM e.last_replenishment) = 1942 и примените SUM(e.quantity) OVER (ORDER BY e.last_replenishment, mu.unit_name, e.id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) без PARTITION BY.$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       e.last_replenishment,
       SUM(e.quantity) OVER (
           ORDER BY e.last_replenishment, mu.unit_name, e.id
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       )::int AS cumulative_ammo
FROM equipment e
JOIN military_unit mu ON e.unit_id = mu.id
WHERE e.equipment_type = 'боеприпасы'
  AND EXTRACT(YEAR FROM e.last_replenishment) = 1942
ORDER BY e.last_replenishment, mu.unit_name, e.id;$sql$,
    expected_result = $json${"columns": ["unit_name", "last_replenishment", "cumulative_ammo"], "data": [["316-я стрелковая дивизия", "1942-05-28", 42000], ["586-й женский истребительный авиаполк", "1942-06-18", 48000], ["62-я армия", "1942-07-22", 128000], ["64-я стрелковая дивизия", "1942-08-25", 156000], ["Отдельная медико-санитарная рота", "1942-09-14", 158500], ["37-й гвардейский миномётный полк", "1942-10-08", 170500], ["62-я армия", "1942-10-14", 185500], ["Отдельная медико-санитарная рота", "1942-11-09", 189000], ["7-я гвардейская миномётная дивизия", "1942-12-01", 209000], ["62-я армия", "1942-12-03", 235000]], "row_count": 10, "order_required": true, "order_keys": [{"column": "last_replenishment", "direction": "asc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": true, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 54;

-- Task 1.20 (task_global_id = 48)
UPDATE public.tasks
SET description = $desc$Проанализируйте динамику ранений бойцов по годам окончания службы. С помощью CTE определите год окончания службы (year числом) и количество раненых солдат (wounded_count, статус «ранен»), а затем с помощью оконной функции рассчитайте общее среднее число раненых в год (avg_wounded, округлите до 2 знаков). Бойцов с незавершённой службой (military_service.end_date IS NULL) не учитывайте. Отсортируйте результат по возрастанию year.

Поля в результирующей таблице: `year`, `wounded_count`, `avg_wounded`$desc$,
    clue = $clue$В CTE отфильтруйте s.status = 'ранен' AND ms.end_date IS NOT NULL и сгруппируйте по EXTRACT(YEAR FROM ms.end_date)::int; в основном запросе примените ROUND(AVG(wounded_count) OVER ()::numeric, 2)::float.$clue$,
    correct_query = $sql$WITH yearly_wounded AS (
    SELECT EXTRACT(YEAR FROM ms.end_date)::int AS year,
           COUNT(DISTINCT s.id)::int AS wounded_count
    FROM soldier s
    JOIN military_service ms ON s.id = ms.soldier_id
    WHERE s.status = 'ранен'
      AND ms.end_date IS NOT NULL
    GROUP BY EXTRACT(YEAR FROM ms.end_date)::int
)
SELECT year,
       wounded_count,
       ROUND(AVG(wounded_count) OVER ()::numeric, 2)::float AS avg_wounded
FROM yearly_wounded
ORDER BY year;$sql$,
    expected_result = $json${"columns": ["year", "wounded_count", "avg_wounded"], "data": [[1943, 4, 4.0], [1944, 7, 4.0], [1945, 1, 4.0]], "row_count": 3, "order_required": true, "order_keys": [{"column": "year", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte", "window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 48;

-- Task 1.23 (task_global_id = 51)
UPDATE public.tasks
SET description = $desc$Оцените потери советских войск в Сталинградской битве. С помощью CTE выделите уникальных бойцов подразделений, участвовавших в Сталинградской битве (через battle_military_unit и battle), период службы которых пересекается с периодом проведения битвы (ms.start_date <= b.end_date и (ms.end_date IS NULL или ms.end_date >= b.start_date)). Разделите потери по итоговому статусу на две категории: «Безвозвратные потери» (статус «убит» или «пропал без вести») и «Санитарные потери» (статус «ранен»), и объедините результаты через UNION ALL.

Поля в результирующей таблице: `loss_category`, `soldiers_count`$desc$,
    clue = $clue$Соедините soldier, military_service, battle_military_unit и battle с фильтром b.battle_name = 'Сталинградская битва' и пересечением дат ms.start_date <= b.end_date AND (ms.end_date IS NULL OR ms.end_date >= b.start_date). Разделите категории в CTE и объедините через UNION ALL.$clue$,
    correct_query = $sql$WITH stalingrad_soldiers AS (
    SELECT DISTINCT s.id, s.status
    FROM soldier s
    JOIN military_service ms ON s.id = ms.soldier_id
    JOIN battle_military_unit bmu ON ms.unit_id = bmu.unit_id
    JOIN battle b ON bmu.battle_id = b.id
    WHERE b.battle_name = 'Сталинградская битва'
      AND ms.start_date <= b.end_date
      AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)
),
irrecoverable AS (
    SELECT 'Безвозвратные потери' AS loss_category,
           COUNT(*)::int AS soldiers_count
    FROM stalingrad_soldiers
    WHERE status IN ('убит', 'пропал без вести')
),
sanitary AS (
    SELECT 'Санитарные потери' AS loss_category,
           COUNT(*)::int AS soldiers_count
    FROM stalingrad_soldiers
    WHERE status = 'ранен'
)
SELECT loss_category, soldiers_count FROM irrecoverable
UNION ALL
SELECT loss_category, soldiers_count FROM sanitary;$sql$,
    expected_result = $json${"columns": ["loss_category", "soldiers_count"], "data": [["Безвозвратные потери", 5], ["Санитарные потери", 2]], "row_count": 2, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte", "union_all"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 51;

-- Task 2.1 (task_global_id = 55)
UPDATE public.tasks
SET description = $desc$Ранжируйте всех солдат, включая бойцов без наград (для них medals_count = 0), по убыванию количества полученных наград внутри их воинской части с помощью DENSE_RANK() (PARTITION BY подразделение). Выведите полное имя солдата (full_name), название подразделения (unit_name), количество наград (medals_count) и ранг (medal_rank). Отсортируйте результат по алфавиту full_name, затем по unit_name.

Поля в результирующей таблице: `full_name`, `unit_name`, `medals_count`, `medal_rank`$desc$,
    clue = $clue$Соедините soldier, military_service и military_unit через JOIN, а soldier_medal — через LEFT JOIN, чтобы сохранить бойцов без наград (COUNT(sm.medal_id) = 0). Примените DENSE_RANK() OVER (PARTITION BY mu.id ORDER BY COUNT(sm.medal_id) DESC) и отсортируйте по s.full_name, mu.unit_name.$clue$,
    correct_query = $sql$SELECT s.full_name,
       mu.unit_name,
       COUNT(sm.medal_id)::int AS medals_count,
       DENSE_RANK() OVER (PARTITION BY mu.id ORDER BY COUNT(sm.medal_id) DESC)::int AS medal_rank
FROM soldier s
JOIN military_service ms ON s.id = ms.soldier_id
JOIN military_unit mu ON ms.unit_id = mu.id
LEFT JOIN soldier_medal sm ON s.id = sm.soldier_id
GROUP BY s.id, s.full_name, mu.id, mu.unit_name
ORDER BY s.full_name, mu.unit_name;$sql$,
    expected_result = $json${"columns": ["full_name", "unit_name", "medals_count", "medal_rank"], "data": [["Алексеева Наталья Петровна", "150-я стрелковая дивизия", 0, 2], ["Антонов Глеб Викторович", "101-й инженерно-сапёрный батальон", 0, 1], ["Белов Алексей Николаевич", "1-я морская бригада", 1, 1], ["Белов Дмитрий Николаевич", "1-й отдельный чехословацкий батальон", 0, 1], ["Беляев Павел Дмитриевич", "88-й отдельный лыжный батальон", 0, 1], ["Борисов Фёдор Петрович", "1-я морская бригада", 0, 2], ["Буданова Екатерина Васильевна", "586-й женский истребительный авиаполк", 0, 1], ["Васнецова Татьяна Дмитриевна", "106-я стрелковая дивизия", 1, 1], ["Власов Артём Сергеевич", "95-я запасная стрелковая бригада", 0, 1], ["Волкова Елена Сергеевна", "28-я дивизия народного ополчения", 0, 1], ["Воронцова Лидия Павловна", "1-й отдельный чехословацкий батальон", 0, 1], ["Горбачёв Алексей Дмитриевич", "28-я дивизия народного ополчения", 0, 1], ["Гришин Алексей Петрович", "101-й учебный полк", 0, 1], ["Громов Михаил Сергеевич", "2-я ударная армия", 1, 1], ["Громова Екатерина Ивановна", "46-й гвардейский ночной бомбардировочный полк", 0, 1], ["Гусев Николай Васильевич", "2-я ударная армия", 0, 2], ["Давыдов Юрий Михайлович", "101-й учебный полк", 0, 1], ["Денисов Максим Игоревич", "150-я стрелковая дивизия", 0, 2], ["Егоров Павел Николаевич", "369-й отдельный батальон морской пехоты", 0, 1], ["Ершова Мария Алексеевна", "95-я запасная стрелковая бригада", 0, 1], ["Жуков Андрей Григорьевич", "16-я воздушная армия", 2, 1], ["Жукова Елена Викторовна", "Отдельный батальон связи №45", 0, 1], ["Жуковский Виктор Михайлович", "62-я армия", 0, 3], ["Зайцева Людмила Михайловна", "150-я стрелковая дивизия", 1, 1], ["Захаров Илья Константинович", "14-я отдельная штрафная рота", 0, 1], ["Иванов Алексей Петрович", "316-я стрелковая дивизия", 3, 1], ["Иванов Сергей Викторович", "316-я стрелковая дивизия", 1, 3], ["Иванова Светлана Николаевна", "586-й женский истребительный авиаполк", 0, 1], ["Ивановский Виктор Олегович", "1-я гвардейская танковая армия", 0, 3], ["Карпов Степан Ильич", "88-й отдельный лыжный батальон", 0, 1], ["Киселёва Вера Николаевна", "Отдельная медико-санитарная рота", 0, 1], ["Ковалёв Сергей Николаевич", "369-й отдельный батальон морской пехоты", 0, 1], ["Ковалёва Ольга Дмитриевна", "Отдельный отряд собак-миноискателей", 0, 1], ["Козлов Николай Семёнович", "1-я гвардейская танковая армия", 2, 2], ["Комаров Дмитрий Алексеевич", "16-я воздушная армия", 0, 2], ["Крылов Андрей Фёдорович", "14-я отдельная штрафная рота", 0, 1], ["Крылова Надежда Фёдоровна", "Отдельный батальон связи №45", 0, 1], ["Кузнецов Артём Игоревич", "Отдельный отряд собак-миноискателей", 0, 1], ["Кузнецов Пётр Васильевич", "1-я гвардейская танковая армия", 3, 1], ["Куликов Сергей Иванович", "37-й гвардейский миномётный полк", 0, 1], ["Лебедев Константин Петрович", "101-й полк НКВД", 0, 1], ["Литвяк Лидия Владимировна", "586-й женский истребительный авиаполк", 0, 1], ["Марков Евгений Андреевич", "Отдельный отряд собак-истребителей танков", 0, 1], ["Медведева Ирина Павловна", "Отдельная медико-санитарная рота", 0, 1], ["Мельникова Галина Ивановна", "1-й отдельный чехословацкий батальон", 0, 1], ["Михайлов Олег Сергеевич", "1-я гвардейская танковая армия", 0, 3], ["Морозов Иван Кузьмич", "316-я стрелковая дивизия", 2, 2], ["Морозова Анна Сергеевна", "101-й инженерно-сапёрный батальон", 0, 1], ["Никулина Евдокия Андреевна", "46-й гвардейский ночной бомбардировочный полк", 0, 1], ["Новиков Александр Иванович", "3-я воздушная армия", 1, 1], ["Орлов Денис Сергеевич", "225-й отдельный инженерный батальон", 0, 1], ["Орлова Вера Павловна", "8-я гвардейская армия", 1, 1], ["Павлов Яков Фёдорович", "62-я армия", 2, 1], ["Петров Дмитрий Иванович", "62-я армия", 1, 2], ["Попов Игорь Дмитриевич", "8-я гвардейская армия", 0, 2], ["Распопова Нина Максимовна", "46-й гвардейский ночной бомбардировочный полк", 0, 1], ["Романов Алексей Семёнович", "106-я стрелковая дивизия", 0, 2], ["Савельев Роман Олегович", "225-й отдельный инженерный батальон", 0, 1], ["Семёнова Валентина Михайловна", "101-й полк НКВД", 0, 1], ["Сидоров Василий Павлович", "14-я отдельная штрафная рота", 0, 1], ["Сидорова Екатерина Петровна", "Отдельный отряд собак-истребителей танков", 0, 1], ["Смирнов Василий Иванович", "37-й гвардейский миномётный полк", 0, 1], ["Смирнова Анна Васильевна", "62-я армия", 2, 1], ["Соколова Ольга Ивановна", "16-я воздушная армия", 2, 1], ["Соколовская Надежда Викторовна", "64-я стрелковая дивизия", 0, 1], ["Сорокин Владимир Иванович", "1-я гвардейская танковая армия", 0, 3], ["Тихонова Анна Григорьевна", "8-я гвардейская армия", 0, 2], ["Ткаченко Григорий Петрович", "Отдельная медико-санитарная рота", 0, 1], ["Ткаченко Иван Григорьевич", "64-я стрелковая дивизия", 0, 1], ["Фомин Виктор Степанович", "16-я воздушная армия", 0, 2], ["Фролов Павел Сергеевич", "1-я морская бригада", 0, 2], ["Фёдоров Игорь Васильевич", "3-я воздушная армия", 0, 2], ["Фёдорова Мария Ивановна", "316-я стрелковая дивизия", 0, 4]], "row_count": 73, "order_required": true, "order_keys": [{"column": "full_name", "direction": "asc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 55;

-- Task 2.2 (task_global_id = 78)
UPDATE public.tasks
SET description = $desc$Сравните среднюю боевую эффективность частей, участвовавших в стратегических и локальных операциях. К стратегическим операциям относятся битвы с уровнем важности «стратегическая», к локальным — все остальные («фронтовая», «тактическая»). Средняя эффективность рассчитывается по всем участиям подразделений в битвах группы (одна и та же часть учитывается столько раз, во скольких битвах группы участвовала; значения NULL не учитываются).

Формат результата (столбцы строго в указанном порядке):
1. battle_group — строка 'Стратегические битвы' или 'Локальные операции';
2. avg_efficiency — средняя боевая эффективность по участиям подразделений, округлённая до 2 знаков.

Поля в результирующей таблице: `battle_group`, `avg_efficiency`$desc$,
    clue = $clue$Соедините battle, battle_military_unit и military_unit, сгруппируйте по CASE WHEN b.importance_level = 'стратегическая' THEN 'Стратегические битвы' ELSE 'Локальные операции' END и вычислите ROUND(AVG(mu.combat_efficiency)::numeric, 2)::float.$clue$,
    correct_query = $sql$SELECT CASE
           WHEN b.importance_level = 'стратегическая' THEN 'Стратегические битвы'
           ELSE 'Локальные операции'
       END AS battle_group,
       ROUND(AVG(mu.combat_efficiency)::numeric, 2)::float AS avg_efficiency
FROM battle b
JOIN battle_military_unit bmu ON b.id = bmu.battle_id
JOIN military_unit mu ON bmu.unit_id = mu.id
GROUP BY battle_group
ORDER BY battle_group DESC;$sql$,
    expected_result = $json${"columns": ["battle_group", "avg_efficiency"], "data": [["Стратегические битвы", 90.82], ["Локальные операции", 85.7]], "row_count": 2, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 78;

-- Task 2.3 (task_global_id = 57)
UPDATE public.tasks
SET description = $desc$Для каждой записи снаряжения (equipment) определите даты предыдущего и следующего пополнения в том же подразделении (PARTITION BY unit_id) при упорядочивании внутри окна по дате пополнения, названию предмета и идентификатору записи (ORDER BY e.last_replenishment, e.item_name, e.id), а также интервал в целых днях от предыдущего пополнения до текущего (days_between = last_replenishment - prev_replenishment; для первой записи части — NULL). Отсортируйте результат по unit_name, last_replenishment, item_name, id.

Поля в результирующей таблице: `unit_name`, `equipment_type`, `last_replenishment`, `prev_replenishment`, `next_replenishment`, `days_between`$desc$,
    clue = $clue$Используйте именованное окно WINDOW w AS (PARTITION BY mu.id ORDER BY e.last_replenishment, e.item_name, e.id) с функциями LAG(e.last_replenishment) OVER w и LEAD(e.last_replenishment) OVER w; days_between вычисляется как (e.last_replenishment - LAG(e.last_replenishment) OVER w)::int.$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       e.equipment_type,
       e.last_replenishment,
       LAG(e.last_replenishment) OVER w AS prev_replenishment,
       LEAD(e.last_replenishment) OVER w AS next_replenishment,
       (e.last_replenishment - LAG(e.last_replenishment) OVER w)::int AS days_between
FROM equipment e
JOIN military_unit mu ON e.unit_id = mu.id
WINDOW w AS (PARTITION BY mu.id ORDER BY e.last_replenishment, e.item_name, e.id)
ORDER BY mu.unit_name, e.last_replenishment, e.item_name, e.id;$sql$,
    expected_result = $json${"columns": ["unit_name", "equipment_type", "last_replenishment", "prev_replenishment", "next_replenishment", "days_between"], "data": [["1-я гвардейская танковая армия", "связь", "1943-02-12", null, "1943-07-01", null], ["1-я гвардейская танковая армия", "боеприпасы", "1943-07-01", "1943-02-12", "1943-07-05", 139], ["1-я гвардейская танковая армия", "танки", "1943-07-05", "1943-07-01", null, 4], ["1-я морская бригада", "оружие", "1941-10-18", null, "1941-10-25", null], ["1-я морская бригада", "миномёты", "1941-10-25", "1941-10-18", "1941-11-05", 7], ["1-я морская бригада", "боеприпасы", "1941-11-05", "1941-10-25", "1941-12-03", 11], ["1-я морская бригада", "медицина", "1941-12-03", "1941-11-05", "1942-04-12", 28], ["1-я морская бригада", "миномёты", "1942-04-12", "1941-12-03", null, 130], ["101-й инженерно-сапёрный батальон", "боеприпасы", "1943-05-14", null, null, null], ["106-я стрелковая дивизия", "противотанковые", "1944-02-28", null, null, null], ["150-я стрелковая дивизия", "оружие", "1943-04-05", null, "1944-01-15", null], ["150-я стрелковая дивизия", "реактивная артиллерия", "1944-01-15", "1943-04-05", null, 285], ["16-я воздушная армия", "медицина", "1942-09-12", null, "1943-05-01", null], ["16-я воздушная армия", "самолёты", "1943-05-01", "1942-09-12", null, 231], ["2-я ударная армия", "оружие", "1942-04-02", null, "1943-08-14", null], ["2-я ударная армия", "инженерное", "1943-08-14", "1942-04-02", null, 499], ["225-й отдельный инженерный батальон", "инженерное", "1943-06-02", null, null, null], ["3-я воздушная армия", "оружие", "1943-01-10", null, "1943-09-05", null], ["3-я воздушная армия", "авиабомбы", "1943-09-05", "1943-01-10", null, 238], ["316-я стрелковая дивизия", "артиллерия", "1941-09-12", null, "1941-11-18", null], ["316-я стрелковая дивизия", "боеприпасы", "1941-11-18", "1941-09-12", "1942-03-01", 67], ["316-я стрелковая дивизия", "оружие", "1942-03-01", "1941-11-18", "1942-05-10", 103], ["316-я стрелковая дивизия", "связь", "1942-05-10", "1942-03-01", "1942-05-28", 70], ["316-я стрелковая дивизия", "боеприпасы", "1942-05-28", "1942-05-10", null, 18], ["37-й гвардейский миномётный полк", "боеприпасы", "1942-10-08", null, "1943-01-20", null], ["37-й гвардейский миномётный полк", "боеприпасы", "1943-01-20", "1942-10-08", null, 104], ["586-й женский истребительный авиаполк", "боеприпасы", "1942-06-18", null, null, null], ["62-я армия", "боеприпасы", "1942-07-22", null, "1942-10-14", null], ["62-я армия", "боеприпасы", "1942-10-14", "1942-07-22", "1942-11-10", 84], ["62-я армия", "артиллерия", "1942-11-10", "1942-10-14", "1942-12-03", 27], ["62-я армия", "боеприпасы", "1942-12-03", "1942-11-10", "1943-01-10", 23], ["62-я армия", "медицина", "1943-01-10", "1942-12-03", "1943-12-01", 38], ["62-я армия", "медицина", "1943-12-01", "1943-01-10", null, 325], ["64-я стрелковая дивизия", "артиллерия", "1942-07-18", null, "1942-08-25", null], ["64-я стрелковая дивизия", "боеприпасы", "1942-08-25", "1942-07-18", null, 38], ["7-я гвардейская миномётная дивизия", "реактивные снаряды", "1942-12-01", null, "1942-12-01", null], ["7-я гвардейская миномётная дивизия", "боеприпасы", "1942-12-01", "1942-12-01", null, 0], ["8-я гвардейская армия", "связь", "1943-05-18", null, "1944-10-01", null], ["8-я гвардейская армия", "танки", "1944-10-01", "1943-05-18", null, 502], ["Отдельная медико-санитарная рота", "боеприпасы", "1942-09-14", null, "1942-09-20", null], ["Отдельная медико-санитарная рота", "медицина", "1942-09-20", "1942-09-14", "1942-11-09", 6], ["Отдельная медико-санитарная рота", "боеприпасы", "1942-11-09", "1942-09-20", null, 50], ["Отдельный отряд собак-истребителей танков", "медицина", "1943-06-15", null, null, null]], "row_count": 43, "order_required": true, "order_keys": [{"column": "unit_name", "direction": "asc", "mode": "value"}, {"column": "last_replenishment", "direction": "asc", "mode": "value"}], "strict_order": true, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 57;

-- Task 2.4 (task_global_id = 58)
UPDATE public.tasks
SET description = $desc$Для каждого типа снаряжения (equipment_type), используемого в воинских частях с боевой эффективностью строго выше средней эффективности по всем подразделениям таблицы military_unit (где combat_efficiency IS NOT NULL), подсчитайте количество записей снаряжения этого типа в таблице equipment (COUNT(*)). Вычисленный столбец назовите total. Выведите все такие типы снаряжения, отсортировав результат по алфавиту equipment_type.

Поля в результирующей таблице: `equipment_type`, `total`$desc$,
    clue = $clue$В подзапросе вычислите AVG(combat_efficiency) по military_unit (WHERE combat_efficiency IS NOT NULL), отфильтруйте подразделения выше среднего, соедините с equipment, сгруппируйте по equipment_type и посчитайте COUNT(*)::int AS total.$clue$,
    correct_query = $sql$SELECT e.equipment_type,
       COUNT(*)::int AS total
FROM equipment e
JOIN military_unit mu ON e.unit_id = mu.id
WHERE mu.combat_efficiency > (
    SELECT AVG(combat_efficiency)
    FROM military_unit
    WHERE combat_efficiency IS NOT NULL
)
GROUP BY e.equipment_type
ORDER BY e.equipment_type;$sql$,
    expected_result = $json${"columns": ["equipment_type", "total"], "data": [["артиллерия", 2], ["боеприпасы", 12], ["инженерное", 1], ["медицина", 4], ["оружие", 1], ["противотанковые", 1], ["реактивная артиллерия", 1], ["реактивные снаряды", 1], ["самолёты", 1], ["связь", 2], ["танки", 2]], "row_count": 11, "order_required": true, "order_keys": [{"column": "equipment_type", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 58;

-- Task 2.5 (task_global_id = 81)
UPDATE public.tasks
SET description = $desc$Для каждого участвовавшего в боях воинского подразделения (включая части без бойцов в military_service — для них losses = 0) рассчитайте: общую продолжительность участия в боях (MAX(b.end_date) - MIN(b.start_date) в днях), количество боёв (battles_count), количество солдат части с безвозвратными потерями («убит», «пропал без вести»), среднее число потерь на один бой (loss_per_battle_ratio, округлите до 2 знаков) и процентиль по продолжительности через PERCENT_RANK() OVER (ORDER BY total_duration DESC) (survival_percentile не округляйте). Отсортируйте по убыванию total_duration, затем по unit_name.

Поля в результирующей таблице: `unit_name`, `total_duration`, `battles_count`, `losses`, `loss_per_battle_ratio`, `survival_percentile`$desc$,
    clue = $clue$Используйте INNER JOIN к battle_military_unit и battle, LEFT JOIN к military_service и soldier. Приведите числитель потерь к numeric перед делением: ROUND(losses::numeric / NULLIF(battles_count, 0), 2)::float; survival_percentile вычисляйте без ROUND.$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       (MAX(b.end_date) - MIN(b.start_date))::int AS total_duration,
       COUNT(DISTINCT b.id)::int AS battles_count,
       COUNT(DISTINCT s.id) FILTER (WHERE s.status IN ('убит', 'пропал без вести'))::int AS losses,
       ROUND((COUNT(DISTINCT s.id) FILTER (WHERE s.status IN ('убит', 'пропал без вести')))::numeric / NULLIF(COUNT(DISTINCT b.id), 0), 2)::float AS loss_per_battle_ratio,
       PERCENT_RANK() OVER (ORDER BY (MAX(b.end_date) - MIN(b.start_date)) DESC)::float AS survival_percentile
FROM military_unit mu
JOIN battle_military_unit bmu ON mu.id = bmu.unit_id
JOIN battle b ON bmu.battle_id = b.id
LEFT JOIN military_service ms ON mu.id = ms.unit_id
LEFT JOIN soldier s ON ms.soldier_id = s.id
GROUP BY mu.id, mu.unit_name
ORDER BY total_duration DESC, mu.unit_name;$sql$,
    expected_result = $json${"columns": ["unit_name", "total_duration", "battles_count", "losses", "loss_per_battle_ratio", "survival_percentile"], "data": [["88-й отдельный лыжный батальон", 1190, 3, 1, 0.33, 0.0], ["1-й отдельный чехословацкий батальон", 1176, 4, 2, 0.5, 0.037037037037037035], ["46-й гвардейский ночной бомбардировочный полк", 964, 4, 0, 0.0, 0.07407407407407407], ["28-я дивизия народного ополчения", 931, 2, 1, 0.5, 0.1111111111111111], ["Отдельный отряд собак-миноискателей", 871, 1, 0, 0.0, 0.14814814814814814], ["1-я гвардейская танковая армия", 676, 6, 1, 0.17, 0.18518518518518517], ["101-й полк НКВД", 647, 3, 1, 0.33, 0.2222222222222222], ["316-я стрелковая дивизия", 629, 3, 2, 0.67, 0.25925925925925924], ["62-я армия", 543, 4, 2, 0.5, 0.2962962962962963], ["37-й гвардейский миномётный полк", 524, 4, 1, 0.25, 0.3333333333333333], ["14-я отдельная штрафная рота", 447, 1, 1, 1.0, 0.37037037037037035], ["2-я ударная армия", 344, 2, 0, 0.0, 0.4074074074074074], ["8-я гвардейская армия", 319, 4, 0, 0.0, 0.4444444444444444], ["3-я воздушная армия", 306, 3, 2, 0.67, 0.48148148148148145], ["1-я морская бригада", 247, 1, 3, 3.0, 0.5185185185185185], ["7-я гвардейская миномётная дивизия", 202, 1, 0, 0.0, 0.5555555555555556], ["586-й женский истребительный авиаполк", 200, 1, 1, 1.0, 0.5925925925925926], ["64-я стрелковая дивизия", 200, 2, 0, 0.0, 0.5925925925925926], ["Отдельная медико-санитарная рота", 200, 1, 1, 1.0, 0.5925925925925926], ["150-я стрелковая дивизия", 116, 2, 0, 0.0, 0.7037037037037037], ["106-я стрелковая дивизия", 102, 1, 1, 1.0, 0.7407407407407407], ["101-й инженерно-сапёрный батальон", 49, 1, 0, 0.0, 0.7777777777777778], ["16-я воздушная армия", 49, 1, 0, 0.0, 0.7777777777777778], ["225-й отдельный инженерный батальон", 49, 1, 1, 1.0, 0.7777777777777778], ["Отдельный отряд собак-истребителей танков", 49, 1, 0, 0.0, 0.7777777777777778], ["Отдельный батальон связи №45", 42, 1, 0, 0.0, 0.9259259259259259], ["369-й отдельный батальон морской пехоты", 41, 1, 0, 0.0, 0.9629629629629629], ["101-й учебный полк", 24, 1, 0, 0.0, 1.0]], "row_count": 28, "order_required": true, "order_keys": [{"column": "total_duration", "direction": "desc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 81;

-- Task 2.6 (task_global_id = 80)
UPDATE public.tasks
SET description = $desc$Сформируйте сводку по каждой воинской части из таблицы military_unit (включая части без бойцов, снаряжения или боёв): количество уникальных солдат (soldiers_total), разнообразие типов снаряжения (equipment_types), количество сражений части (battles_participated) и перечень уникальных названий наград бойцов части в алфавитном порядке через запятую с пробелом (', ') или 'Нет', если наград нет (medals_received). Отсортируйте по убыванию soldiers_total, затем по unit_name.

Поля в результирующей таблице: `unit_name`, `soldiers_total`, `equipment_types`, `battles_participated`, `medals_received`$desc$,
    clue = $clue$Используйте LEFT JOIN к military_service, equipment, battle_military_unit и цепочке soldier_medal -> medal. Для наград: COALESCE(STRING_AGG(DISTINCT m.medal_name, ', ' ORDER BY m.medal_name), 'Нет').$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       COUNT(DISTINCT ms.soldier_id)::int AS soldiers_total,
       COUNT(DISTINCT e.equipment_type)::int AS equipment_types,
       COUNT(DISTINCT bmu.battle_id)::int AS battles_participated,
       COALESCE(STRING_AGG(DISTINCT m.medal_name, ', ' ORDER BY m.medal_name), 'Нет') AS medals_received
FROM military_unit mu
LEFT JOIN military_service ms ON mu.id = ms.unit_id
LEFT JOIN equipment e ON mu.id = e.unit_id
LEFT JOIN battle_military_unit bmu ON mu.id = bmu.unit_id
LEFT JOIN soldier_medal sm ON ms.soldier_id = sm.soldier_id
LEFT JOIN medal m ON sm.medal_id = m.id
GROUP BY mu.id, mu.unit_name
ORDER BY soldiers_total DESC, mu.unit_name;$sql$,
    expected_result = $json${"columns": ["unit_name", "soldiers_total", "equipment_types", "battles_participated", "medals_received"], "data": [["1-я гвардейская танковая армия", 5, 3, 6, "Герой Советского Союза, Медаль \"За отвагу\", Орден Красной Звезды, Орден Отечественной войны"], ["16-я воздушная армия", 4, 2, 1, "Медаль \"За оборону Москвы\", Орден Красной Звезды, Орден Отечественной войны"], ["316-я стрелковая дивизия", 4, 4, 3, "Медаль \"За оборону Москвы\", Медаль \"За отвагу\", Орден Красной Звезды"], ["62-я армия", 4, 3, 4, "Герой Советского Союза, Медаль \"За оборону Сталинграда\", Медаль \"За отвагу\", Орден Отечественной войны"], ["1-й отдельный чехословацкий батальон", 3, 0, 4, "Нет"], ["1-я морская бригада", 3, 4, 1, "Медаль \"За отвагу\""], ["14-я отдельная штрафная рота", 3, 0, 1, "Нет"], ["150-я стрелковая дивизия", 3, 2, 2, "Медаль \"За отвагу\""], ["46-й гвардейский ночной бомбардировочный полк", 3, 0, 4, "Нет"], ["586-й женский истребительный авиаполк", 3, 1, 1, "Нет"], ["8-я гвардейская армия", 3, 2, 4, "Орден Славы"], ["Отдельная медико-санитарная рота", 3, 2, 1, "Нет"], ["101-й инженерно-сапёрный батальон", 2, 1, 1, "Нет"], ["101-й полк НКВД", 2, 0, 3, "Нет"], ["101-й учебный полк", 2, 0, 1, "Нет"], ["106-я стрелковая дивизия", 2, 1, 1, "Медаль \"Партизану Отечественной войны\""], ["2-я ударная армия", 2, 2, 2, "Орден Отечественной войны"], ["225-й отдельный инженерный батальон", 2, 1, 1, "Нет"], ["28-я дивизия народного ополчения", 2, 0, 2, "Нет"], ["3-я воздушная армия", 2, 2, 3, "Орден Красной Звезды"], ["369-й отдельный батальон морской пехоты", 2, 0, 1, "Нет"], ["37-й гвардейский миномётный полк", 2, 1, 4, "Нет"], ["64-я стрелковая дивизия", 2, 2, 2, "Нет"], ["88-й отдельный лыжный батальон", 2, 0, 3, "Нет"], ["95-я запасная стрелковая бригада", 2, 0, 0, "Нет"], ["Отдельный батальон связи №45", 2, 0, 1, "Нет"], ["Отдельный отряд собак-истребителей танков", 2, 1, 1, "Нет"], ["Отдельный отряд собак-миноискателей", 2, 0, 1, "Нет"], ["7-я гвардейская миномётная дивизия", 0, 2, 1, "Нет"]], "row_count": 29, "order_required": true, "order_keys": [{"column": "soldiers_total", "direction": "desc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 80;

-- Task 2.8 (task_global_id = 60)
UPDATE public.tasks
SET description = $desc$Для анализа тактики противника определите три вражеских подразделения, одержавших победы в сражениях с участием советских войск (используйте поле результата сражения b.outcome = 'поражение СССР'). Для каждого такого подразделения подсчитайте число побед (victories) и суммарные безвозвратные потери советских войск («убит», «пропал без вести») в этих боях (total_soviet_losses). В потерях учитывайте только бойцов, чья служба в участвовавшей советской части пересекается с периодом боя (ms.start_date <= b.end_date AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)). Выведите по убыванию victories, затем total_soviet_losses и по алфавиту unit_name (LIMIT 3).

Поля в результирующей таблице: `unit_name`, `victories`, `total_soviet_losses`$desc$,
    clue = $clue$Соедините enemy_unit, battle_enemy_unit, battle (условие b.outcome = 'поражение СССР'), battle_military_unit и через LEFT JOIN military_service с условием пересечения дат ms.start_date <= b.end_date AND (ms.end_date IS NULL OR ms.end_date >= b.start_date) и soldier. Ограничьте вывод LIMIT 3.$clue$,
    correct_query = $sql$WITH enemy_battles AS (
    SELECT eu.unit_name,
           COUNT(DISTINCT b.id)::int AS victories,
           COUNT(DISTINCT s.id) FILTER (WHERE s.status IN ('убит', 'пропал без вести'))::float AS total_soviet_losses
    FROM enemy_unit eu
    JOIN battle_enemy_unit beu ON eu.id = beu.enemy_unit_id
    JOIN battle b ON beu.battle_id = b.id
    JOIN battle_military_unit bmu ON b.id = bmu.battle_id
    LEFT JOIN military_service ms ON bmu.unit_id = ms.unit_id
         AND ms.start_date <= b.end_date
         AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)
    LEFT JOIN soldier s ON ms.soldier_id = s.id
    WHERE b.outcome = 'поражение СССР'
    GROUP BY eu.id, eu.unit_name
)
SELECT unit_name, victories, total_soviet_losses
FROM enemy_battles
ORDER BY victories DESC, total_soviet_losses DESC, unit_name
LIMIT 3;$sql$,
    expected_result = $json${"columns": ["unit_name", "victories", "total_soviet_losses"], "data": [["9-я армия", 2, 5.0], ["299-я пехотная дивизия", 1, 4.0], ["11-я армия", 1, 3.0]], "row_count": 3, "order_required": true, "order_keys": [{"column": "victories", "direction": "desc", "mode": "value"}, {"column": "total_soviet_losses", "direction": "desc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 60;

-- Task 2.9 (task_global_id = 82)
UPDATE public.tasks
SET description = $desc$Для каждого типа снаряжения (equipment_type) и каждого года выдачи (year = EXTRACT(YEAR FROM ea.issue_date)::int) рассчитайте коэффициент расхода (loss_ratio) как отношение суммарно выданного солдатам количества снаряжения данного типа в этом году к количеству уникальных солдат (COUNT(DISTINCT ms.soldier_id)), проходивших службу хотя бы часть этого года (ms.start_date <= make_date(year, 12, 31) AND (ms.end_date IS NULL OR ms.end_date >= make_date(year, 1, 1))). Сгладьте исходный коэффициент трёхлетним скользящим средним внутри каждого типа снаряжения (AVG(...) OVER (PARTITION BY equipment_type ORDER BY year ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)). Округлите loss_ratio и smoothed_ratio до 4 знаков после запятой (ROUND(..., 4)). Отсортируйте результат по equipment_type, затем по year.

Поля в результирующей таблице: `equipment_type`, `year`, `loss_ratio`, `smoothed_ratio`$desc$,
    clue = $clue$В CTE посчитайте выдачи по (equipment_type, year) и число уникальных солдат, чья служба пересекается с этим календарным годом (start_date <= 31 декабря и (end_date IS NULL OR end_date >= 1 января)). В основном запросе примените AVG(...) OVER (PARTITION BY equipment_type ORDER BY year ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) и ROUND(..., 4).$clue$,
    correct_query = $sql$WITH yearly_issues AS (
    SELECT e.equipment_type,
           EXTRACT(YEAR FROM ea.issue_date)::int AS year,
           SUM(ea.quantity) AS issued_qty
    FROM equipment_assignment ea
    JOIN equipment e ON ea.equipment_id = e.id
    GROUP BY e.equipment_type, EXTRACT(YEAR FROM ea.issue_date)::int
),
yearly_soldiers AS (
    SELECT y.year,
           COUNT(DISTINCT ms.soldier_id) AS active_soldiers
    FROM (SELECT DISTINCT year FROM yearly_issues) y
    JOIN military_service ms
      ON ms.start_date <= make_date(y.year, 12, 31)
     AND (ms.end_date IS NULL OR ms.end_date >= make_date(y.year, 1, 1))
    GROUP BY y.year
),
ratios AS (
    SELECT yi.equipment_type,
           yi.year,
           (yi.issued_qty::numeric / NULLIF(ys.active_soldiers, 0)) AS raw_ratio
    FROM yearly_issues yi
    JOIN yearly_soldiers ys ON yi.year = ys.year
)
SELECT equipment_type,
       year,
       ROUND(raw_ratio, 4)::float AS loss_ratio,
       ROUND(AVG(raw_ratio) OVER (
           PARTITION BY equipment_type
           ORDER BY year
           ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
       )::numeric, 4)::float AS smoothed_ratio
FROM ratios
ORDER BY equipment_type, year;$sql$,
    expected_result = $json${"columns": ["equipment_type", "year", "loss_ratio", "smoothed_ratio"], "data": [["артиллерия", 1942, 0.0227, 0.0227], ["боеприпасы", 1942, 2.7273, 2.7273], ["боеприпасы", 1943, 0.2069, 1.4671], ["инженерное", 1943, 0.0172, 0.0172], ["медицина", 1942, 0.0682, 0.0682], ["медицина", 1943, 0.2414, 0.1548], ["оружие", 1941, 0.125, 0.125], ["оружие", 1942, 0.0227, 0.0739], ["оружие", 1943, 0.0345, 0.0607], ["оружие", 1944, 0.0196, 0.0256], ["противотанковые", 1944, 0.0196, 0.0196], ["самолёты", 1943, 0.0172, 0.0172], ["связь", 1943, 0.0345, 0.0345], ["связь", 1945, 0.0278, 0.0311], ["танки", 1943, 0.0172, 0.0172]], "row_count": 15, "order_required": true, "order_keys": [{"column": "equipment_type", "direction": "asc", "mode": "value"}, {"column": "year", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte", "window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 82;

-- Task 2.10 (task_global_id = 61)
UPDATE public.tasks
SET description = $desc$Для оценки соответствия воинских наград результатам в бою сопоставьте для каждой пары (подразделение, награда) полученные награды с победами и потерями части. Победоносными считаются сражения с исходом battle.outcome = 'победа СССР'. Рассчитайте число награждений этой медалью в подразделении (awarded), число погибших и пропавших без вести бойцов подразделения (deaths), число побед подразделения (victories), а также victory_per_medal = victories / awarded и death_per_medal = deaths / awarded (округлите до 2 знаков). Отсортируйте результат: строки с нулевыми победами (victories = 0) поместите в конец, затем по убыванию victory_per_medal, названию части и названию награды.

Поля в результирующей таблице: `unit_name`, `medal_name`, `awarded`, `deaths`, `victories`, `victory_per_medal`, `death_per_medal`$desc$,
    clue = $clue$В первом CTE посчитайте победы части через COUNT(DISTINCT b.id) FILTER (WHERE b.outcome = 'победа СССР') и потери подразделения; во втором CTE — число награждений (awarded) по (unit_id, medal_name). В ORDER BY используйте CASE WHEN us.victories = 0 THEN 1 ELSE 0 END, victory_per_medal DESC, us.unit_name, um.medal_name.$clue$,
    correct_query = $sql$WITH unit_stats AS (
    SELECT mu.id AS unit_id,
           mu.unit_name,
           COUNT(DISTINCT b.id) FILTER (WHERE b.outcome = 'победа СССР')::int AS victories,
           COUNT(DISTINCT s.id) FILTER (WHERE s.status IN ('убит', 'пропал без вести'))::int AS deaths
    FROM military_unit mu
    LEFT JOIN battle_military_unit bmu ON mu.id = bmu.unit_id
    LEFT JOIN battle b ON bmu.battle_id = b.id
    LEFT JOIN military_service ms ON mu.id = ms.unit_id
    LEFT JOIN soldier s ON ms.soldier_id = s.id
    GROUP BY mu.id, mu.unit_name
),
unit_medals AS (
    SELECT mu.id AS unit_id,
           m.medal_name,
           COUNT(sm.medal_id)::int AS awarded
    FROM military_unit mu
    JOIN military_service ms ON mu.id = ms.unit_id
    JOIN soldier_medal sm ON ms.soldier_id = sm.soldier_id
    JOIN medal m ON sm.medal_id = m.id
    GROUP BY mu.id, m.medal_name
)
SELECT us.unit_name,
       um.medal_name,
       um.awarded,
       us.deaths,
       us.victories,
       ROUND(us.victories::numeric / NULLIF(um.awarded, 0), 2)::float AS victory_per_medal,
       ROUND(us.deaths::numeric / NULLIF(um.awarded, 0), 2)::float AS death_per_medal
FROM unit_medals um
JOIN unit_stats us ON um.unit_id = us.unit_id
ORDER BY CASE WHEN us.victories = 0 THEN 1 ELSE 0 END,
         victory_per_medal DESC,
         us.unit_name,
         um.medal_name;$sql$,
    expected_result = $json${"columns": ["unit_name", "medal_name", "awarded", "deaths", "victories", "victory_per_medal", "death_per_medal"], "data": [["1-я гвардейская танковая армия", "Герой Советского Союза", 1, 1, 6, 6.0, 1.0], ["1-я гвардейская танковая армия", "Орден Красной Звезды", 1, 1, 6, 6.0, 1.0], ["1-я гвардейская танковая армия", "Орден Отечественной войны", 1, 1, 6, 6.0, 1.0], ["62-я армия", "Герой Советского Союза", 1, 2, 4, 4.0, 2.0], ["62-я армия", "Медаль \"За отвагу\"", 1, 2, 4, 4.0, 2.0], ["62-я армия", "Орден Отечественной войны", 1, 2, 4, 4.0, 2.0], ["8-я гвардейская армия", "Орден Славы", 1, 0, 4, 4.0, 0.0], ["1-я гвардейская танковая армия", "Медаль \"За отвагу\"", 2, 1, 6, 3.0, 0.5], ["3-я воздушная армия", "Орден Красной Звезды", 1, 2, 3, 3.0, 2.0], ["150-я стрелковая дивизия", "Медаль \"За отвагу\"", 1, 0, 2, 2.0, 0.0], ["2-я ударная армия", "Орден Отечественной войны", 1, 0, 2, 2.0, 0.0], ["62-я армия", "Медаль \"За оборону Сталинграда\"", 2, 2, 4, 2.0, 1.0], ["106-я стрелковая дивизия", "Медаль \"Партизану Отечественной войны\"", 1, 1, 1, 1.0, 1.0], ["16-я воздушная армия", "Медаль \"За оборону Москвы\"", 1, 0, 1, 1.0, 0.0], ["16-я воздушная армия", "Орден Отечественной войны", 1, 0, 1, 1.0, 0.0], ["316-я стрелковая дивизия", "Медаль \"За оборону Москвы\"", 1, 2, 1, 1.0, 2.0], ["16-я воздушная армия", "Орден Красной Звезды", 2, 0, 1, 0.5, 0.0], ["316-я стрелковая дивизия", "Орден Красной Звезды", 2, 2, 1, 0.5, 1.0], ["316-я стрелковая дивизия", "Медаль \"За отвагу\"", 3, 2, 1, 0.33, 0.67], ["1-я морская бригада", "Медаль \"За отвагу\"", 1, 3, 0, 0.0, 3.0]], "row_count": 20, "order_required": true, "order_keys": [{"column": "victories", "direction": "asc", "mode": "zero_last"}, {"column": "victory_per_medal", "direction": "desc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}, {"column": "medal_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 61;

-- Task 2.11 (task_global_id = 83)
UPDATE public.tasks
SET description = $desc$Для выявления сезонных закономерностей проанализируйте все 12 месяцев года. Сгенерируйте календарь месяцев от 1 до 12 с их английскими названиями без пробелов-заполнителей (TRIM(TO_CHAR(...)) или формат 'FMMonth'). Подсчитайте общее количество завершившихся сражений (total_battles по end_date) и долю побед советских войск (win_percentage, округлённую до 1 знака). Победами считаются сражения с исходом battle.outcome = 'победа СССР'. Если в месяце не было боёв, выведите 0 и 0.0. Отсортируйте по номеру месяца month_num.

Поля в результирующей таблице: `month_num`, `month_name`, `total_battles`, `win_percentage`$desc$,
    clue = $clue$Используйте generate_series(1, 12) и LEFT JOIN с группировкой битв по EXTRACT(MONTH FROM end_date)::int. Победы считайте через COUNT(*) FILTER (WHERE outcome = 'победа СССР'), названия месяцев — через TRIM(TO_CHAR(TO_DATE(m::text, 'MM'), 'Month')) или 'FMMonth'.$clue$,
    correct_query = $sql$WITH all_months AS (
    SELECT m AS month_num,
           TRIM(TO_CHAR(TO_DATE(m::text, 'MM'), 'Month')) AS month_name
    FROM generate_series(1, 12) m
),
monthly_battles AS (
    SELECT EXTRACT(MONTH FROM end_date)::int AS month_num,
           COUNT(*) AS total_battles,
           COUNT(*) FILTER (WHERE outcome = 'победа СССР') AS victories
    FROM battle
    GROUP BY EXTRACT(MONTH FROM end_date)::int
)
SELECT am.month_num,
       am.month_name,
       COALESCE(mb.total_battles, 0)::int AS total_battles,
       COALESCE(ROUND(mb.victories * 100.0 / NULLIF(mb.total_battles, 0), 1)::float, 0.0) AS win_percentage
FROM all_months am
LEFT JOIN monthly_battles mb ON am.month_num = mb.month_num
ORDER BY am.month_num;$sql$,
    expected_result = $json${"columns": ["month_num", "month_name", "total_battles", "win_percentage"], "data": [[1, "January", 3, 100.0], [2, "February", 5, 100.0], [3, "March", 2, 50.0], [4, "April", 2, 100.0], [5, "May", 4, 75.0], [6, "June", 1, 0.0], [7, "July", 2, 50.0], [8, "August", 3, 66.7], [9, "September", 2, 50.0], [10, "October", 3, 100.0], [11, "November", 1, 100.0], [12, "December", 3, 100.0]], "row_count": 12, "order_required": true, "order_keys": [{"column": "month_num", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte", "generate_series"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 83;

-- Task 2.12 (task_global_id = 62)
UPDATE public.tasks
SET description = $desc$Для каждой битвы рассчитайте общее количество безвозвратных потерь («убит» или «пропал без вести») среди солдат, участвовавших в ней (losses), среднюю исходную боевую эффективность участвовавших подразделений (avg_efficiency, округлите до 1 знака) и суммарный объём снаряжения, выданного участвовавшим солдатам (equipment_used). Боец считается участником битвы, если служил в одном из подразделений битвы и период службы пересекается с датами битвы (ms.start_date <= b.end_date AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)). Вычислите cost_ratio = ROUND(losses / NULLIF(avg_efficiency, 0), 2) (до 2 знаков) и ранги DENSE_RANK() по убыванию losses (loss_rank) и по убыванию avg_efficiency (eff_rank). Отсортируйте по убыванию cost_ratio, затем по battle_name.

Поля в результирующей таблице: `battle_name`, `losses`, `avg_efficiency`, `equipment_used`, `loss_rank`, `eff_rank`, `cost_ratio`$desc$,
    clue = $clue$Считайте avg_efficiency отдельно по частям битвы с ROUND(AVG(mu.combat_efficiency)::numeric, 1)::float. При подсчёте потерь и снаряжения соединяйте military_service с условием пересечения дат ms.start_date <= b.end_date AND (ms.end_date IS NULL OR ms.end_date >= b.start_date). cost_ratio округлите до 2 знаков.$clue$,
    correct_query = $sql$WITH battle_units AS (
    SELECT bmu.battle_id,
           ROUND(AVG(mu.combat_efficiency)::numeric, 1)::float AS avg_efficiency
    FROM battle_military_unit bmu
    JOIN military_unit mu ON bmu.unit_id = mu.id
    GROUP BY bmu.battle_id
),
battle_soldiers AS (
    SELECT b.id AS battle_id,
           b.battle_name,
           COUNT(DISTINCT s.id) FILTER (WHERE s.status IN ('убит', 'пропал без вести'))::int AS losses,
           COALESCE(SUM(ea.quantity), 0)::int AS equipment_used
    FROM battle b
    JOIN battle_military_unit bmu ON b.id = bmu.battle_id
    LEFT JOIN military_service ms ON bmu.unit_id = ms.unit_id
         AND ms.start_date <= b.end_date
         AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)
    LEFT JOIN soldier s ON ms.soldier_id = s.id
    LEFT JOIN equipment_assignment ea ON s.id = ea.soldier_id
    GROUP BY b.id, b.battle_name
),
battle_stats AS (
    SELECT bs.battle_name,
           bs.losses,
           bu.avg_efficiency,
           bs.equipment_used
    FROM battle_soldiers bs
    JOIN battle_units bu ON bs.battle_id = bu.battle_id
)
SELECT battle_name,
       losses,
       avg_efficiency,
       equipment_used,
       DENSE_RANK() OVER (ORDER BY losses DESC)::int AS loss_rank,
       DENSE_RANK() OVER (ORDER BY avg_efficiency DESC)::int AS eff_rank,
       ROUND((losses / NULLIF(avg_efficiency, 0))::numeric, 2)::float AS cost_ratio
FROM battle_stats
ORDER BY cost_ratio DESC, battle_name;$sql$,
    expected_result = $json${"columns": ["battle_name", "losses", "avg_efficiency", "equipment_used", "loss_rank", "eff_rank", "cost_ratio"], "data": [["Ржевская битва", 4, 82.5, 121, 2, 20, 0.05], ["Сталинградская битва", 5, 93.4, 27, 1, 9, 0.05], ["Оборона Севастополя", 3, 82.4, 1, 3, 21, 0.04], ["Блокада Ленинграда", 2, 75.0, 0, 4, 25, 0.03], ["Операция \"Уран\"", 3, 93.7, 27, 3, 8, 0.03], ["Битва за Воронеж", 2, 92.3, 15, 4, 11, 0.02], ["Битва за Днепр", 2, 94.4, 12, 4, 7, 0.02], ["Битва за Москву", 2, 88.0, 121, 4, 16, 0.02], ["Восточно-Прусская операция", 2, 87.2, 2, 4, 17, 0.02], ["Корсунь-Шевченковская операция", 2, 90.0, 2, 4, 13, 0.02], ["Курская битва", 2, 89.1, 6, 4, 14, 0.02], ["Освобождение Киева", 2, 95.8, 14, 4, 6, 0.02], ["Демянская операция", 1, 78.0, 2, 5, 22, 0.01], ["Оборона Заполярья", 1, 73.9, 0, 5, 26, 0.01], ["Операция \"Багратион\"", 1, 92.8, 3, 5, 10, 0.01], ["Освобождение Минска", 1, 91.8, 2, 5, 12, 0.01], ["Харьковская операция", 1, 85.0, 0, 5, 19, 0.01], ["Балатонская операция", 0, 97.6, 2, 6, 2, 0.0], ["Битва за Берлин", 0, 98.2, 3, 6, 1, 0.0], ["Битва за Кавказ", 0, 96.7, 0, 6, 3, 0.0], ["Битва при Дебрецене", 0, 96.7, 0, 6, 3, 0.0], ["Будапештская операция", 0, 96.7, 0, 6, 3, 0.0], ["Висло-Одерская операция", 0, 96.4, 1, 6, 4, 0.0], ["Керченско-Эльтигенская операция", 0, 88.9, 0, 6, 15, 0.0], ["Маньчжурская операция", 0, 68.3, 0, 6, 27, 0.0], ["Оборона Брестской крепости", 0, 96.2, 0, 6, 5, 0.0], ["Оборона Тулы", 0, 85.2, 0, 6, 18, 0.0], ["Пражская операция", 0, 90.0, 0, 6, 13, 0.0], ["Прорыв блокады Ленинграда", 0, 75.2, 2, 6, 24, 0.0], ["Смоленское сражение", 0, 77.7, 121, 6, 23, 0.0], ["Таллинский переход", 0, 96.2, 0, 6, 5, 0.0]], "row_count": 31, "order_required": true, "order_keys": [{"column": "cost_ratio", "direction": "desc", "mode": "value"}, {"column": "battle_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte", "window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 62;

-- Mission 5.2 sync after game_db 004_qa_data_hygiene.sql (task_global_id = 107)
UPDATE public.tasks
SET expected_result = $json52${"mode": "ddl", "columns": ["full_name", "enlistment_city"], "data": [["Белов Алексей Николаевич", "Севастополь"], ["Борисов Фёдор Петрович", "Сталинград"], ["Фролов Павел Сергеевич", "Севастополь"]], "test_query": "SELECT * FROM get_unit_soldiers('1-я морская бригада') ORDER BY full_name;", "test_cases": [{"name": "Часть с бойцами (1-я морская бригада)", "sql": "SELECT * FROM get_unit_soldiers('1-я морская бригада') ORDER BY full_name;", "expected_data": [["Белов Алексей Николаевич", "Севастополь"], ["Борисов Фёдор Петрович", "Сталинград"], ["Фролов Павел Сергеевич", "Севастополь"]], "order_sensitive": true}, {"name": "Часть с несколькими бойцами (62-я армия)", "sql": "SELECT * FROM get_unit_soldiers('62-я армия') ORDER BY full_name;", "expected_data": [["Жуковский Виктор Михайлович", "Киев"], ["Павлов Яков Фёдорович", "Сталинград"], ["Петров Дмитрий Иванович", "Сталинград"], ["Смирнова Анна Васильевна", "Ленинград"]], "order_sensitive": true}, {"name": "Пустая часть без бойцов (7-я гвардейская миномётная дивизия)", "sql": "SELECT * FROM get_unit_soldiers('7-я гвардейская миномётная дивизия') ORDER BY full_name;", "expected_data": [], "order_sensitive": true}, {"name": "Строгое совпадение имени без подстроки ('армия')", "sql": "SELECT * FROM get_unit_soldiers('армия') ORDER BY full_name;", "expected_data": [], "order_sensitive": true}]}$json52$::jsonb
WHERE task_global_id = 107 AND mission_id = 5 AND task_id = 2;

-- Mission 5.3 sync after game_db 004_qa_data_hygiene.sql (task_global_id = 108)
UPDATE public.tasks
SET expected_result = $json53${"mode": "ddl", "columns": ["unit_id", "started_today", "ended_today", "is_open"], "data": [[1, false, true, false], [2, true, false, true]], "test_query": "CALL transfer_soldier(1, 2); SELECT unit_id, COALESCE(start_date = CURRENT_DATE, FALSE) AS started_today, COALESCE(end_date = CURRENT_DATE, FALSE) AS ended_today, (end_date IS NULL) AS is_open FROM military_service WHERE soldier_id = 1 ORDER BY id;", "test_cases": [{"name": "Старая запись солдата 1 закрыта, новая открыта во 2-й части", "sql": "CALL transfer_soldier(1, 2); SELECT unit_id, COALESCE(start_date = CURRENT_DATE, FALSE) AS started_today, COALESCE(end_date = CURRENT_DATE, FALSE) AS ended_today, (end_date IS NULL) AS is_open FROM military_service WHERE soldier_id = 1 ORDER BY id;", "expected_data": [[1, false, true, false], [2, true, false, true]], "order_sensitive": true}, {"name": "Записи других солдат не затронуты", "sql": "CALL transfer_soldier(1, 2); SELECT COUNT(*)::int AS total_rows, COUNT(*) FILTER (WHERE end_date IS NULL)::int AS open_rows, COUNT(*) FILTER (WHERE soldier_id <> 1 AND end_date = CURRENT_DATE)::int AS others_closed_today, COUNT(*) FILTER (WHERE soldier_id IN (6, 10) AND end_date IS NULL)::int AS other_open_preserved FROM military_service;", "expected_data": [[74, 3, 0, 2]]}]}$json53$::jsonb
WHERE task_global_id = 108 AND mission_id = 5 AND task_id = 3;

-- ============================================================================
-- Idempotent penalty refund audit log for the 8 critical broken DML tasks
-- task_global_id IN (4, 14, 40, 64, 76, 54, 57, 82)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.qa_score_refunds (
    id SERIAL PRIMARY KEY,
    refund_batch VARCHAR(64) NOT NULL,
    user_id INTEGER NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
    source_kind VARCHAR(32) NOT NULL,
    task_global_id INTEGER NOT NULL,
    refunded_events_count INTEGER NOT NULL,
    points_refunded INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT qa_score_refunds_uniq UNIQUE NULLS NOT DISTINCT (refund_batch, user_id, source_kind, task_global_id)
);

WITH critical_tasks AS (
    SELECT t.task_global_id,
           t.mission_id,
           CASE t.mission_id
               WHEN 0 THEN 10
               WHEN 1 THEN 30
               WHEN 2 THEN 50
               ELSE 0
           END AS penalty_per_fail
    FROM public.tasks t
    WHERE t.task_global_id IN (4, 14, 40, 64, 76, 54, 57, 82)
),
first_solves AS (
    SELECT u.user_id,
           ct.task_global_id,
           COALESCE(
               MIN(ue."timestamp") FILTER (
                   WHERE ue.event_type = 'task_submitted'
                     AND COALESCE((ue.payload->>'is_correct')::boolean, false) = true
               ),
               CASE
                   WHEN ts.solved_at IS NOT NULL
                   THEN (ts.solved_at::timestamp + interval '1 day') AT TIME ZONE 'UTC'
                   ELSE NULL
               END
           ) AS first_solve_ts
    FROM public.users u
    CROSS JOIN critical_tasks ct
    LEFT JOIN public.tasks_solved ts
      ON ts.user_id = u.user_id
     AND ts.task_global_id = ct.task_global_id
    LEFT JOIN public.user_events ue
      ON ue.user_id = u.user_id
     AND ue.task_id = ct.task_global_id
    GROUP BY u.user_id, ct.task_global_id, ts.solved_at
),
penalized_attempts AS (
    SELECT ue.user_id,
           ct.task_global_id,
           COUNT(*)::int AS failed_count,
           (COUNT(*) * ct.penalty_per_fail)::int AS refund_points
    FROM public.user_events ue
    JOIN critical_tasks ct
      ON ue.task_id = ct.task_global_id
    JOIN first_solves fs
      ON fs.user_id = ue.user_id
     AND fs.task_global_id = ue.task_id
    WHERE ue.event_type = 'task_submitted'
      AND COALESCE((ue.payload->>'is_correct')::boolean, true) = false
      AND (fs.first_solve_ts IS NULL OR ue."timestamp" < fs.first_solve_ts)
    GROUP BY ue.user_id, ct.task_global_id, ct.penalty_per_fail
    HAVING COUNT(*) > 0
),
inserted_refunds AS (
    INSERT INTO public.qa_score_refunds (
        refund_batch, user_id, source_kind, task_global_id, refunded_events_count, points_refunded
    )
    SELECT '021_dml_critical_8',
           pa.user_id,
           'dml_critical_penalty',
           pa.task_global_id,
           pa.failed_count,
           pa.refund_points
    FROM penalized_attempts pa
    ON CONFLICT (refund_batch, user_id, source_kind, task_global_id) DO NOTHING
    RETURNING user_id, task_global_id, refunded_events_count, points_refunded
),
user_totals AS (
    SELECT user_id,
           SUM(points_refunded)::int AS total_refund
    FROM inserted_refunds
    GROUP BY user_id
),
updated_users AS (
    UPDATE public.users u
    SET total_score = COALESCE(u.total_score, 0) + ut.total_refund
    FROM user_totals ut
    WHERE u.user_id = ut.user_id
    RETURNING u.user_id, ut.total_refund
)
INSERT INTO public.user_events (user_id, task_id, event_type, payload)
SELECT ir.user_id,
       ir.task_global_id,
       'qa_penalty_refund',
       jsonb_build_object(
           'refund_batch', '021_dml_critical_8',
           'source_kind', 'dml_critical_penalty',
           'refunded_events_count', ir.refunded_events_count,
           'points_refunded', ir.points_refunded
       )
FROM inserted_refunds ir
JOIN updated_users uu ON uu.user_id = ir.user_id;
