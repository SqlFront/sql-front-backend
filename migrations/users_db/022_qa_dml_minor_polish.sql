-- ============================================================================
-- Migration: 022_qa_dml_minor_polish.sql
-- Database: users_db
-- Change: change-qa-dml-minor-statements-and-hints (Wave 2C: 57 minor/trivial)
-- Description:
--   1. Polish descriptions, titles, clues, empty-group wording, and ISO date
--      note (Task 1.10 / M1-38) across Missions 0-2 strictly after 021.
--   2. Keep LEFT JOIN on Task 0.13 (gid=14) matching Change 6 (M0-04).
--   3. Populate correct_query and Change 3 metadata for ALL remaining DML tasks
--      so 70/70 tasks have verified PG15 expected_result payloads.
-- ============================================================================

-- Task 0.1 (task_global_id = 1)
UPDATE public.tasks
SET title = $ttl$Архив личного состава$ttl$,
    description = $desc$Составьте список всех военнослужащих с указанием их полных имён и годов рождения. Это необходимо для анализа возрастного состава армии и планирования ресурсов.

Поля в результирующей таблице: `full_name`, `birth_year`$desc$,
    clue = $clue$Выберите столбцы `full_name` и `birth_year` из таблицы `soldier`.$clue$,
    correct_query = $sql$SELECT full_name, birth_year FROM soldier;$sql$,
    expected_result = $json${"columns": ["full_name", "birth_year"], "data": [["Алексеева Наталья Петровна", 1924], ["Антонов Глеб Викторович", 1921], ["Белов Алексей Николаевич", 1925], ["Белов Дмитрий Николаевич", 1917], ["Беляев Павел Дмитриевич", 1912], ["Борисов Фёдор Петрович", 1919], ["Буданова Екатерина Васильевна", 1916], ["Васнецова Татьяна Дмитриевна", 1923], ["Власов Артём Сергеевич", 1924], ["Волкова Елена Сергеевна", 1926], ["Воронцова Лидия Павловна", 1924], ["Горбачёв Алексей Дмитриевич", 1926], ["Гришин Алексей Петрович", 1918], ["Громов Михаил Сергеевич", 1919], ["Громова Екатерина Ивановна", 1925], ["Гусев Николай Васильевич", 1919], ["Давыдов Юрий Михайлович", 1923], ["Денисов Максим Игоревич", 1923], ["Егоров Павел Николаевич", 1920], ["Ершова Мария Алексеевна", 1923], ["Жуков Андрей Григорьевич", 1915], ["Жукова Елена Викторовна", 1923], ["Жуковский Виктор Михайлович", 1915], ["Зайцева Людмила Михайловна", 1924], ["Захаров Илья Константинович", 1921], ["Иванов Алексей Петрович", 1923], ["Иванов Сергей Викторович", 1920], ["Иванова Светлана Николаевна", 1923], ["Ивановский Виктор Олегович", 1921], ["Карпов Степан Ильич", 1920], ["Киселёва Вера Николаевна", 1924], ["Ковалёв Сергей Николаевич", 1925], ["Ковалёва Ольга Дмитриевна", 1921], ["Козлов Николай Семёнович", 1920], ["Комаров Дмитрий Алексеевич", 1918], ["Крылов Андрей Фёдорович", 1922], ["Крылова Надежда Фёдоровна", 1925], ["Кузнецов Артём Игоревич", 1926], ["Кузнецов Пётр Васильевич", 1916], ["Куликов Сергей Иванович", 1919], ["Лебедев Константин Петрович", 1919], ["Литвяк Лидия Владимировна", 1921], ["Марков Евгений Андреевич", 1921], ["Медведева Ирина Павловна", 1923], ["Мельникова Галина Ивановна", 1924], ["Михайлов Олег Сергеевич", 1922], ["Морозов Иван Кузьмич", 1914], ["Морозова Анна Сергеевна", 1922], ["Никулина Евдокия Андреевна", 1917], ["Новиков Александр Иванович", 1924], ["Орлов Денис Сергеевич", 1924], ["Орлова Вера Павловна", 1921], ["Павлов Яков Фёдорович", 1917], ["Петров Дмитрий Иванович", 1918], ["Попов Игорь Дмитриевич", 1921], ["Распопова Нина Максимовна", 1913], ["Романов Алексей Семёнович", 1922], ["Савельев Роман Олегович", 1922], ["Семёнова Валентина Михайловна", 1920], ["Сидоров Василий Павлович", 1919], ["Сидорова Екатерина Петровна", 1921], ["Смирнов Василий Иванович", 1911], ["Смирнова Анна Васильевна", 1925], ["Соколова Ольга Ивановна", 1920], ["Соколовская Надежда Викторовна", 1923], ["Сорокин Владимир Иванович", 1921], ["Тихонова Анна Григорьевна", 1923], ["Ткаченко Григорий Петрович", 1924], ["Ткаченко Иван Григорьевич", 1920], ["Фомин Виктор Степанович", 1920], ["Фролов Павел Сергеевич", 1923], ["Фёдоров Игорь Васильевич", 1913], ["Фёдорова Мария Ивановна", 1922]], "row_count": 73, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 1;

-- Task 0.2 (task_global_id = 2)
UPDATE public.tasks
SET title = $ttl$География сражений$ttl$,
    description = $desc$Определите все боевые операции, проведённые в Сталинграде (`location = 'Сталинград'`). Результаты помогут оценить стратегическую значимость этого региона.

Поля в результирующей таблице: `battle_name`$desc$,
    clue = $clue$Фильтрация по `location = 'Сталинград'` в таблице `battle`.$clue$,
    correct_query = $sql$SELECT battle_name FROM battle WHERE location = 'Сталинград';$sql$,
    expected_result = $json${"columns": ["battle_name"], "data": [["Операция \"Уран\""], ["Сталинградская битва"]], "row_count": 2, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 2;

-- Task 0.4 (task_global_id = 5)
UPDATE public.tasks
SET title = $ttl$Хроники войны$ttl$,
    description = $desc$Выведите список всех сражений с их названиями, датами начала и окончания и местоположениями, отсортированный в хронологическом порядке по дате начала (`start_date ASC`). Это ключ к пониманию этапов войны.

Поля в результирующей таблице: `battle_name`, `start_date`, `end_date`, `location`$desc$,
    clue = $clue$Выберите нужные поля из таблицы `battle` и отсортируйте по `start_date ASC`.$clue$,
    correct_query = $sql$SELECT battle_name, start_date, end_date, location FROM battle ORDER BY start_date ASC;$sql$,
    expected_result = $json${"columns": ["battle_name", "start_date", "end_date", "location"], "data": [["Оборона Брестской крепости", "1941-06-22", "1941-06-29", "Брест"], ["Оборона Заполярья", "1941-06-29", "1944-10-01", "Мурманск"], ["Смоленское сражение", "1941-07-10", "1941-09-10", "Смоленск"], ["Таллинский переход", "1941-08-27", "1941-08-30", "Балтийское море"], ["Блокада Ленинграда", "1941-09-08", "1944-01-27", "Ленинград"], ["Битва за Москву", "1941-09-30", "1942-04-20", "Москва"], ["Оборона Тулы", "1941-10-24", "1941-12-05", "Тула"], ["Оборона Севастополя", "1941-10-30", "1942-07-04", "Севастополь"], ["Ржевская битва", "1942-01-08", "1943-03-31", "Ржев"], ["Демянская операция", "1942-02-20", "1942-05-20", "Новгородская обл."], ["Харьковская операция", "1942-05-12", "1942-05-28", "Харьков"], ["Битва за Воронеж", "1942-06-28", "1943-01-25", "Воронеж"], ["Сталинградская битва", "1942-07-17", "1943-02-02", "Сталинград"], ["Битва за Кавказ", "1942-07-25", "1943-10-09", "Кавказ"], ["Операция \"Уран\"", "1942-11-19", "1943-02-02", "Сталинград"], ["Прорыв блокады Ленинграда", "1943-01-12", "1943-01-30", "Ленинград"], ["Курская битва", "1943-07-05", "1943-08-23", "Курск"], ["Битва за Днепр", "1943-08-26", "1943-12-23", "Днепр"], ["Керченско-Эльтигенская операция", "1943-10-31", "1943-12-11", "Керчь"], ["Освобождение Киева", "1943-11-03", "1943-11-13", "Киев"], ["Корсунь-Шевченковская операция", "1944-01-24", "1944-02-17", "Украина"], ["Операция \"Багратион\"", "1944-06-23", "1944-08-29", "Белоруссия"], ["Освобождение Минска", "1944-06-29", "1944-07-04", "Минск"], ["Битва при Дебрецене", "1944-10-06", "1944-10-29", "Венгрия"], ["Будапештская операция", "1944-10-29", "1945-02-13", "Венгрия"], ["Висло-Одерская операция", "1945-01-12", "1945-02-03", "Польша"], ["Восточно-Прусская операция", "1945-01-13", "1945-04-25", "Кёнигсберг"], ["Балатонская операция", "1945-03-06", "1945-03-15", "Венгрия"], ["Битва за Берлин", "1945-04-16", "1945-05-08", "Берлин"], ["Пражская операция", "1945-05-06", "1945-05-11", "Прага"], ["Маньчжурская операция", "1945-08-09", "1945-09-02", "Маньчжурия"]], "row_count": 31, "order_required": true, "order_keys": [{"column": "start_date", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 5;

-- Task 0.5 (task_global_id = 6)
UPDATE public.tasks
SET title = $ttl$Галерея героев$ttl$,
    description = $desc$Выведите только награждённых солдат и полученные ими награды (солдат без наград не включайте). Это основа для формирования мемориальных архивов.

Поля в результирующей таблице: `full_name`, `medal_name`$desc$,
    clue = $clue$Объедините таблицы `soldier`, `soldier_medal` и `medal` через `INNER JOIN`.$clue$,
    correct_query = $sql$SELECT s.full_name, m.medal_name
FROM soldier s
JOIN soldier_medal sm ON s.id = sm.soldier_id
JOIN medal m ON sm.medal_id = m.id;$sql$,
    expected_result = $json${"columns": ["full_name", "medal_name"], "data": [["Белов Алексей Николаевич", "Медаль \"За отвагу\""], ["Васнецова Татьяна Дмитриевна", "Медаль \"Партизану Отечественной войны\""], ["Громов Михаил Сергеевич", "Орден Отечественной войны"], ["Жуков Андрей Григорьевич", "Орден Красной Звезды"], ["Жуков Андрей Григорьевич", "Орден Отечественной войны"], ["Зайцева Людмила Михайловна", "Медаль \"За отвагу\""], ["Иванов Алексей Петрович", "Медаль \"За оборону Москвы\""], ["Иванов Алексей Петрович", "Медаль \"За отвагу\""], ["Иванов Алексей Петрович", "Орден Красной Звезды"], ["Иванов Сергей Викторович", "Медаль \"За отвагу\""], ["Козлов Николай Семёнович", "Медаль \"За отвагу\""], ["Козлов Николай Семёнович", "Орден Красной Звезды"], ["Кузнецов Пётр Васильевич", "Герой Советского Союза"], ["Кузнецов Пётр Васильевич", "Медаль \"За отвагу\""], ["Кузнецов Пётр Васильевич", "Орден Отечественной войны"], ["Морозов Иван Кузьмич", "Медаль \"За отвагу\""], ["Морозов Иван Кузьмич", "Орден Красной Звезды"], ["Новиков Александр Иванович", "Орден Красной Звезды"], ["Орлова Вера Павловна", "Орден Славы"], ["Павлов Яков Фёдорович", "Герой Советского Союза"], ["Павлов Яков Фёдорович", "Медаль \"За оборону Сталинграда\""], ["Петров Дмитрий Иванович", "Медаль \"За отвагу\""], ["Смирнова Анна Васильевна", "Медаль \"За оборону Сталинграда\""], ["Смирнова Анна Васильевна", "Орден Отечественной войны"], ["Соколова Ольга Ивановна", "Медаль \"За оборону Москвы\""], ["Соколова Ольга Ивановна", "Орден Красной Звезды"]], "row_count": 26, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 6;

-- Task 0.6 (task_global_id = 7)
UPDATE public.tasks
SET title = $ttl$Семейная история$ttl$,
    description = $desc$Выявите всех солдат с фамилией, начинающейся на «Иванов» (`full_name LIKE 'Иванов%'`). Возможно, это представители одной семьи.

Поля в результирующей таблице: `full_name`$desc$,
    clue = $clue$Используйте оператор `LIKE` с шаблоном `'Иванов%'` для поиска по началу строки `full_name`.$clue$,
    correct_query = $sql$SELECT full_name FROM soldier WHERE full_name LIKE 'Иванов%';$sql$,
    expected_result = $json${"columns": ["full_name"], "data": [["Иванов Алексей Петрович"], ["Иванов Сергей Викторович"], ["Иванова Светлана Николаевна"], ["Ивановский Виктор Олегович"]], "row_count": 4, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 7;

-- Task 0.7 (task_global_id = 8)
UPDATE public.tasks
SET title = $ttl$Элитные подразделения$ttl$,
    description = $desc$Найдите все воинские части (подразделения), в названии которых встречается слово «гвардейская» (в любом регистре). Такие части часто были элитой армии.

Поля в результирующей таблице: `unit_name`$desc$,
    clue = $clue$Используйте регистронезависимый поиск `ILIKE '%гвардейская%'` по столбцу `unit_name` таблицы `military_unit`.$clue$,
    correct_query = $sql$SELECT unit_name FROM military_unit WHERE unit_name ILIKE '%гвардейская%';$sql$,
    expected_result = $json${"columns": ["unit_name"], "data": [["1-я гвардейская танковая армия"], ["7-я гвардейская миномётная дивизия"], ["8-я гвардейская армия"]], "row_count": 3, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 8;

-- Task 0.8 (task_global_id = 9)
UPDATE public.tasks
SET title = $ttl$Артиллерийский учет$ttl$,
    description = $desc$Составьте список снаряжения, в названии которого есть «пушка». Это поможет оценить наличие тяжёлого вооружения.

Поля в результирующей таблице: `item_name`$desc$,
    clue = $clue$Используйте POSIX-оператор `~` для поиска по регулярному выражению: `item_name ~ 'пушка'`.$clue$,
    correct_query = $sql$SELECT item_name FROM equipment WHERE item_name ~ 'пушка';$sql$,
    expected_result = $json${"columns": ["item_name"], "data": [["45-мм противотанковая пушка"], ["76-мм дивизионная пушка ЗИС-3"]], "row_count": 2, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 9;

-- Task 0.9 (task_global_id = 10)
UPDATE public.tasks
SET title = $ttl$Отцовские корни$ttl$,
    description = $desc$Найдите солдат с отчеством «Петрович» или «Иванович». Данные могут быть полезны для генеалогических исследований.

Поля в результирующей таблице: `full_name`$desc$,
    clue = $clue$Используйте оператор `~` с альтернативой `|` внутри регулярного выражения: `full_name ~ '(Петрович|Иванович)$'`.$clue$,
    correct_query = $sql$SELECT full_name FROM soldier WHERE full_name ~ '(Петрович|Иванович)$';$sql$,
    expected_result = $json${"columns": ["full_name"], "data": [["Борисов Фёдор Петрович"], ["Гришин Алексей Петрович"], ["Иванов Алексей Петрович"], ["Куликов Сергей Иванович"], ["Лебедев Константин Петрович"], ["Новиков Александр Иванович"], ["Петров Дмитрий Иванович"], ["Смирнов Василий Иванович"], ["Сорокин Владимир Иванович"], ["Ткаченко Григорий Петрович"]], "row_count": 10, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 10;

-- Task 0.10 (task_global_id = 11)
UPDATE public.tasks
SET title = $ttl$Исключение стрелковых частей$ttl$,
    description = $desc$Выведите названия подразделений, не относящихся к стрелковым (не содержащих подстроку (основу) «стрелков» в названии). Это важно для анализа структуры войск.

Поля в результирующей таблице: `unit_name`$desc$,
    clue = $clue$Используйте `NOT LIKE '%стрелков%'` для исключения стрелковых частей.$clue$,
    correct_query = $sql$SELECT unit_name FROM military_unit WHERE unit_name NOT LIKE '%стрелков%';$sql$,
    expected_result = $json${"columns": ["unit_name"], "data": [["1-й отдельный чехословацкий батальон"], ["1-я гвардейская танковая армия"], ["1-я морская бригада"], ["101-й инженерно-сапёрный батальон"], ["101-й полк НКВД"], ["101-й учебный полк"], ["14-я отдельная штрафная рота"], ["16-я воздушная армия"], ["2-я ударная армия"], ["225-й отдельный инженерный батальон"], ["28-я дивизия народного ополчения"], ["3-я воздушная армия"], ["369-й отдельный батальон морской пехоты"], ["37-й гвардейский миномётный полк"], ["46-й гвардейский ночной бомбардировочный полк"], ["586-й женский истребительный авиаполк"], ["62-я армия"], ["7-я гвардейская миномётная дивизия"], ["8-я гвардейская армия"], ["88-й отдельный лыжный батальон"], ["Отдельная медико-санитарная рота"], ["Отдельный батальон связи №45"], ["Отдельный отряд собак-истребителей танков"], ["Отдельный отряд собак-миноискателей"]], "row_count": 24, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 11;

-- Task 0.11 (task_global_id = 12)
UPDATE public.tasks
SET title = $ttl$Короткие названия$ttl$,
    description = $desc$Найдите снаряжение, название которого состоит ровно из 4 символов. Возможно, это кодированные обозначения.

Поля в результирующей таблице: `item_name`$desc$,
    clue = $clue$Используйте `LIKE` с четырьмя символами подчёркивания `'____'`.$clue$,
    correct_query = $sql$SELECT item_name FROM equipment WHERE item_name LIKE '____';$sql$,
    expected_result = $json${"columns": ["item_name"], "data": [["ИС-2"], ["Ил-2"], ["М-31"], ["ПТРД"], ["Т-34"]], "row_count": 5, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 12;

-- Task 0.14 (task_global_id = 15)
UPDATE public.tasks
SET title = $ttl$Средний возраст солдат в 1945 году$ttl$,
    description = $desc$Рассчитайте средний возраст солдат в 1945 году по всем солдатам таблицы `soldier` независимо от их статуса по формуле `AVG(1945 - birth_year)`. Назовите столбец `average_age`. Это ключевой показатель для демографического анализа.

Поля в результирующей таблице: `average_age`$desc$,
    clue = $clue$Вычислите `AVG(1945 - birth_year)::float AS average_age` по таблице `soldier`.$clue$,
    correct_query = $sql$SELECT AVG(1945 - birth_year)::float AS average_age FROM soldier;$sql$,
    expected_result = $json${"columns": ["average_age"], "data": [[24.205479452054796]], "row_count": 1, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 15;

-- Task 0.15 (task_global_id = 3)
UPDATE public.tasks
SET title = $ttl$Логистика вооружений$ttl$,
    description = $desc$Определите общее количество снаряжения каждого типа (`SUM(quantity)`). Назовите вычисленное поле `total`. Это основа для оценки обеспеченности войск.

Поля в результирующей таблице: `equipment_type`, `total`$desc$,
    clue = $clue$Сгруппируйте таблицу `equipment` по `equipment_type` и примените `SUM(quantity)::int AS total`.$clue$,
    correct_query = $sql$SELECT equipment_type, SUM(quantity)::int AS total FROM equipment GROUP BY equipment_type;$sql$,
    expected_result = $json${"columns": ["equipment_type", "total"], "data": [["авиабомбы", 3200], ["артиллерия", 52], ["боеприпасы", 320200], ["инженерное", 914], ["медицина", 1730], ["миномёты", 42], ["оружие", 2225], ["противотанковые", 68], ["реактивная артиллерия", 12], ["реактивные снаряды", 1500], ["самолёты", 45], ["связь", 82], ["танки", 100]], "row_count": 13, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 3;

-- Task 0.17 (task_global_id = 17)
UPDATE public.tasks
SET title = $ttl$Идентификация званий$ttl$,
    description = $desc$Создайте строку, объединяющую ФИО солдата и его воинское звание в формате `'ФИО (звание)'`. Назовите получившееся поле `soldier_info`. Это упростит работу с архивными записями.

Поля в результирующей таблице: `soldier_info`$desc$,
    clue = $clue$Используйте конкатенацию строк `full_name || ' (' || rank || ')' AS soldier_info` из таблицы `soldier`.$clue$,
    correct_query = $sql$SELECT full_name || ' (' || rank || ')' AS soldier_info FROM soldier;$sql$,
    expected_result = $json${"columns": ["soldier_info"], "data": [["Алексеева Наталья Петровна (младший сержант)"], ["Антонов Глеб Викторович (сержант)"], ["Белов Алексей Николаевич (рядовой)"], ["Белов Дмитрий Николаевич (капитан)"], ["Беляев Павел Дмитриевич (подполковник)"], ["Борисов Фёдор Петрович (старшина)"], ["Буданова Екатерина Васильевна (старший лейтенант)"], ["Васнецова Татьяна Дмитриевна (сержант)"], ["Власов Артём Сергеевич (рядовой)"], ["Волкова Елена Сергеевна (ефрейтор)"], ["Воронцова Лидия Павловна (сержант)"], ["Горбачёв Алексей Дмитриевич (рядовой)"], ["Гришин Алексей Петрович (капитан)"], ["Громов Михаил Сергеевич (старшина)"], ["Громова Екатерина Ивановна (младший сержант)"], ["Гусев Николай Васильевич (сержант)"], ["Давыдов Юрий Михайлович (младший сержант)"], ["Денисов Максим Игоревич (рядовой)"], ["Егоров Павел Николаевич (сержант)"], ["Ершова Мария Алексеевна (ефрейтор)"], ["Жуков Андрей Григорьевич (капитан)"], ["Жукова Елена Викторовна (младший сержант)"], ["Жуковский Виктор Михайлович (полковник)"], ["Зайцева Людмила Михайловна (младший сержант)"], ["Захаров Илья Константинович (младший сержант)"], ["Иванов Алексей Петрович (рядовой)"], ["Иванов Сергей Викторович (старший сержант)"], ["Иванова Светлана Николаевна (младший лейтенант)"], ["Ивановский Виктор Олегович (лейтенант)"], ["Карпов Степан Ильич (сержант)"], ["Киселёва Вера Николаевна (ефрейтор)"], ["Ковалёв Сергей Николаевич (лейтенант)"], ["Ковалёва Ольга Дмитриевна (сержант)"], ["Козлов Николай Семёнович (лейтенант)"], ["Комаров Дмитрий Алексеевич (капитан)"], ["Крылов Андрей Фёдорович (ефрейтор)"], ["Крылова Надежда Фёдоровна (рядовой)"], ["Кузнецов Артём Игоревич (рядовой)"], ["Кузнецов Пётр Васильевич (майор)"], ["Куликов Сергей Иванович (старший сержант)"], ["Лебедев Константин Петрович (лейтенант)"], ["Литвяк Лидия Владимировна (младший лейтенант)"], ["Марков Евгений Андреевич (ефрейтор)"], ["Медведева Ирина Павловна (старшина)"], ["Мельникова Галина Ивановна (старший сержант)"], ["Михайлов Олег Сергеевич (сержант)"], ["Морозов Иван Кузьмич (полковник)"], ["Морозова Анна Сергеевна (ефрейтор)"], ["Никулина Евдокия Андреевна (гвардии капитан)"], ["Новиков Александр Иванович (ефрейтор)"], ["Орлов Денис Сергеевич (рядовой)"], ["Орлова Вера Павловна (младший сержант)"], ["Павлов Яков Фёдорович (сержант)"], ["Петров Дмитрий Иванович (сержант)"], ["Попов Игорь Дмитриевич (старший лейтенант)"], ["Распопова Нина Максимовна (лейтенант)"], ["Романов Алексей Семёнович (сержант)"], ["Савельев Роман Олегович (рядовой)"], ["Семёнова Валентина Михайловна (ефрейтор)"], ["Сидоров Василий Павлович (рядовой)"], ["Сидорова Екатерина Петровна (сержант)"], ["Смирнов Василий Иванович (генерал-майор)"], ["Смирнова Анна Васильевна (старшина медицинской службы)"], ["Соколова Ольга Ивановна (капитан медицинской службы)"], ["Соколовская Надежда Викторовна (майор медицинской службы)"], ["Сорокин Владимир Иванович (старший лейтенант)"], ["Тихонова Анна Григорьевна (рядовой)"], ["Ткаченко Григорий Петрович (рядовой)"], ["Ткаченко Иван Григорьевич (старший сержант)"], ["Фомин Виктор Степанович (лейтенант)"], ["Фролов Павел Сергеевич (рядовой)"], ["Фёдоров Игорь Васильевич (полковник)"], ["Фёдорова Мария Ивановна (ефрейтор)"]], "row_count": 73, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 17;

-- Task 0.18 (task_global_id = 18)
UPDATE public.tasks
SET title = $ttl$География призыва$ttl$,
    description = $desc$Определите количество уникальных городов, откуда призывались солдаты. Это покажет масштаб мобилизации.

Поля в результирующей таблице: `count`$desc$,
    clue = $clue$Используйте `COUNT(DISTINCT enlistment_city)::int AS count` по таблице `soldier`.$clue$,
    correct_query = $sql$SELECT COUNT(DISTINCT enlistment_city)::int AS count FROM soldier;$sql$,
    expected_result = $json${"columns": ["count"], "data": [[23]], "row_count": 1, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 18;

-- Task 0.19 (task_global_id = 19)
UPDATE public.tasks
SET title = $ttl$Эффективность подразделений$ttl$,
    description = $desc$Рассчитайте среднюю боевую эффективность (`AVG(combat_efficiency)`) для каждого типа частей. Вычисленное значение назовите `avg_efficiency`. Результат выведите в алфавитном порядке `unit_type`. Это поможет оценить их вклад в победу.

Поля в результирующей таблице: `unit_type`, `avg_efficiency`$desc$,
    clue = $clue$Сгруппируйте `military_unit` по `unit_type`, вычислите `AVG(combat_efficiency)::float AS avg_efficiency` и отсортируйте по `unit_type`.$clue$,
    correct_query = $sql$SELECT unit_type, AVG(combat_efficiency)::float AS avg_efficiency FROM military_unit GROUP BY unit_type ORDER BY unit_type;$sql$,
    expected_result = $json${"columns": ["unit_type", "avg_efficiency"], "data": [["авиация", 91.175], ["инженерные войска", 89.6], ["лыжные войска", 73.9], ["медицинская", 91.7], ["морская пехота", 85.65], ["общевойсковая", 88.66666666666667], ["пехота", 83.65714285714286], ["реактивная артиллерия", 93.5], ["резерв", 68.3], ["связисты", 85.2], ["спецназ", 86.63333333333334], ["танковые войска", 95.0]], "row_count": 12, "order_required": true, "order_keys": [{"column": "unit_type", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 19;

-- Task 0.20 (task_global_id = 20)
UPDATE public.tasks
SET title = $ttl$Статистика потерь$ttl$,
    description = $desc$Подсчитайте количество солдат по каждому статусу (`status`). Это основа для анализа людских потерь.

Поля в результирующей таблице: `status`, `count`$desc$,
    clue = $clue$Сгруппируйте строки таблицы `soldier` по `status` (`GROUP BY status`) и посчитайте `COUNT(*)::int AS count`.$clue$,
    correct_query = $sql$SELECT status, COUNT(*)::int AS count FROM soldier GROUP BY status;$sql$,
    expected_result = $json${"columns": ["status", "count"], "data": [["жив", 39], ["пропал без вести", 7], ["ранен", 13], ["убит", 14]], "row_count": 4, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 20;

-- Task 0.22 (task_global_id = 22)
UPDATE public.tasks
SET title = $ttl$Классификация эффективности$ttl$,
    description = $desc$Разделите части из `military_unit` на три категории по значению `combat_efficiency` (боевой эффективности). Столбец с категориями назовите `efficiency_category`. Это основа для стратегического планирования.

Примечание: используйте строковые метки `'Высокая'` (`combat_efficiency >= 90`), `'Средняя'` (`combat_efficiency >= 70 AND combat_efficiency < 90`) и `'Низкая'` (остальные случаи, включая `NULL`).

Поля в результирующей таблице: `unit_name`, `efficiency_category`$desc$,
    clue = $clue$Примените выражение `CASE` с проверкой `combat_efficiency >= 90`, `combat_efficiency >= 70` и `ELSE 'Низкая'`.$clue$,
    correct_query = $sql$SELECT unit_name,
       CASE
           WHEN combat_efficiency >= 90 THEN 'Высокая'
           WHEN combat_efficiency >= 70 THEN 'Средняя'
           ELSE 'Низкая'
       END AS efficiency_category
FROM military_unit;$sql$,
    expected_result = $json${"columns": ["unit_name", "efficiency_category"], "data": [["1-й отдельный чехословацкий батальон", "Средняя"], ["1-я гвардейская танковая армия", "Высокая"], ["1-я морская бригада", "Средняя"], ["101-й инженерно-сапёрный батальон", "Средняя"], ["101-й полк НКВД", "Высокая"], ["101-й учебный полк", "Низкая"], ["106-я стрелковая дивизия", "Средняя"], ["14-я отдельная штрафная рота", "Низкая"], ["150-я стрелковая дивизия", "Высокая"], ["16-я воздушная армия", "Средняя"], ["2-я ударная армия", "Средняя"], ["225-й отдельный инженерный батальон", "Средняя"], ["28-я дивизия народного ополчения", "Низкая"], ["3-я воздушная армия", "Средняя"], ["316-я стрелковая дивизия", "Средняя"], ["369-й отдельный батальон морской пехоты", "Средняя"], ["37-й гвардейский миномётный полк", "Высокая"], ["46-й гвардейский ночной бомбардировочный полк", "Высокая"], ["586-й женский истребительный авиаполк", "Высокая"], ["62-я армия", "Высокая"], ["64-я стрелковая дивизия", "Высокая"], ["7-я гвардейская миномётная дивизия", "Высокая"], ["8-я гвардейская армия", "Высокая"], ["88-й отдельный лыжный батальон", "Средняя"], ["95-я запасная стрелковая бригада", "Низкая"], ["Отдельная медико-санитарная рота", "Высокая"], ["Отдельный батальон связи №45", "Средняя"], ["Отдельный отряд собак-истребителей танков", "Средняя"], ["Отдельный отряд собак-миноискателей", "Средняя"]], "row_count": 29, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 22;

-- Task 0.23 (task_global_id = 23)
UPDATE public.tasks
SET title = $ttl$Годовой отчет сражений$ttl$,
    description = $desc$Определите, в какие годы начинались боевые операции, и подсчитайте их количество. Выведите год начала числом (`year`) и количество (`battles_count`). Отсортируйте по возрастанию `year`. (Учитывайте только год начала `start_date`).

Поля в результирующей таблице: `year`, `battles_count`$desc$,
    clue = $clue$Извлеките год с помощью `EXTRACT(YEAR FROM start_date)::int`, сгруппируйте по нему и отсортируйте по `year`.$clue$,
    correct_query = $sql$SELECT EXTRACT(YEAR FROM start_date)::int AS year,
       COUNT(*)::int AS battles_count
FROM battle
GROUP BY EXTRACT(YEAR FROM start_date)::int
ORDER BY year;$sql$,
    expected_result = $json${"columns": ["year", "battles_count"], "data": [[1941, 8], [1942, 7], [1943, 5], [1944, 5], [1945, 6]], "row_count": 5, "order_required": true, "order_keys": [{"column": "year", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 23;

-- Task 0.24 (task_global_id = 24)
UPDATE public.tasks
SET title = $ttl$Возраст призывника$ttl$,
    description = $desc$Рассчитайте возраст солдат на момент призыва (год призыва минус год рождения). Назовите колонку `enlistment_age`. Выведите ФИО и возраст.

Поля в результирующей таблице: `full_name`, `enlistment_age`$desc$,
    clue = $clue$Извлеките год из `enlistment_date` (`EXTRACT(YEAR FROM enlistment_date)::int`) и вычтите `birth_year`.$clue$,
    correct_query = $sql$SELECT full_name, (EXTRACT(YEAR FROM enlistment_date)::int - birth_year) AS enlistment_age FROM soldier;$sql$,
    expected_result = $json${"columns": ["full_name", "enlistment_age"], "data": [["Алексеева Наталья Петровна", 19], ["Антонов Глеб Викторович", 22], ["Белов Алексей Николаевич", 16], ["Белов Дмитрий Николаевич", 25], ["Беляев Павел Дмитриевич", 29], ["Борисов Фёдор Петрович", 22], ["Буданова Екатерина Васильевна", 26], ["Васнецова Татьяна Дмитриевна", 20], ["Власов Артём Сергеевич", 18], ["Волкова Елена Сергеевна", 17], ["Воронцова Лидия Павловна", 19], ["Горбачёв Алексей Дмитриевич", 17], ["Гришин Алексей Петрович", 23], ["Громов Михаил Сергеевич", 23], ["Громова Екатерина Ивановна", 18], ["Гусев Николай Васильевич", 22], ["Давыдов Юрий Михайлович", 19], ["Денисов Максим Игоревич", 20], ["Егоров Павел Николаевич", 23], ["Ершова Мария Алексеевна", 19], ["Жуков Андрей Григорьевич", 26], ["Жукова Елена Викторовна", 19], ["Жуковский Виктор Михайлович", 26], ["Зайцева Людмила Михайловна", 19], ["Захаров Илья Константинович", 21], ["Иванов Алексей Петрович", 18], ["Иванов Сергей Викторович", 22], ["Иванова Светлана Николаевна", 19], ["Ивановский Виктор Олегович", 22], ["Карпов Степан Ильич", 21], ["Киселёва Вера Николаевна", 18], ["Ковалёв Сергей Николаевич", 18], ["Ковалёва Ольга Дмитриевна", 21], ["Козлов Николай Семёнович", 21], ["Комаров Дмитрий Алексеевич", 24], ["Крылов Андрей Фёдорович", 20], ["Крылова Надежда Фёдоровна", 18], ["Кузнецов Артём Игоревич", 17], ["Кузнецов Пётр Васильевич", 25], ["Куликов Сергей Иванович", 23], ["Лебедев Константин Петрович", 22], ["Литвяк Лидия Владимировна", 21], ["Марков Евгений Андреевич", 22], ["Медведева Ирина Павловна", 19], ["Мельникова Галина Ивановна", 18], ["Михайлов Олег Сергеевич", 21], ["Морозов Иван Кузьмич", 27], ["Морозова Анна Сергеевна", 20], ["Никулина Евдокия Андреевна", 25], ["Новиков Александр Иванович", 20], ["Орлов Денис Сергеевич", 19], ["Орлова Вера Павловна", 22], ["Павлов Яков Фёдорович", 25], ["Петров Дмитрий Иванович", 23], ["Попов Игорь Дмитриевич", 22], ["Распопова Нина Максимовна", 29], ["Романов Алексей Семёнович", 22], ["Савельев Роман Олегович", 21], ["Семёнова Валентина Михайловна", 22], ["Сидоров Василий Павлович", 23], ["Сидорова Екатерина Петровна", 23], ["Смирнов Василий Иванович", 30], ["Смирнова Анна Васильевна", 17], ["Соколова Ольга Ивановна", 22], ["Соколовская Надежда Викторовна", 18], ["Сорокин Владимир Иванович", 22], ["Тихонова Анна Григорьевна", 20], ["Ткаченко Григорий Петрович", 18], ["Ткаченко Иван Григорьевич", 21], ["Фомин Виктор Степанович", 22], ["Фролов Павел Сергеевич", 18], ["Фёдоров Игорь Васильевич", 28], ["Фёдорова Мария Ивановна", 20]], "row_count": 73, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 24;

-- Task 0.25 (task_global_id = 25)
UPDATE public.tasks
SET title = $ttl$Демография частей$ttl$,
    description = $desc$Определите минимальный (`min`) и максимальный (`max`) возраст солдат на момент начала службы в части (используйте дату начала службы `military_service.start_date` и год рождения `soldier.birth_year`; возраст = `EXTRACT(YEAR FROM military_service.start_date)::int - soldier.birth_year`). Учитывайте только воинские части, в которых числится хотя бы один солдат по таблице `military_service` (части без военнослужащих не выводите). Отсортируйте по алфавиту `unit_name`.

Поля в результирующей таблице: `unit_name`, `min`, `max`$desc$,
    clue = $clue$Соедините `military_unit`, `military_service` и `soldier` через `INNER JOIN`, вычислите `MIN`/`MAX` от `EXTRACT(YEAR FROM ms.start_date)::int - s.birth_year` и отсортируйте по `mu.unit_name`.$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       MIN(EXTRACT(YEAR FROM ms.start_date)::int - s.birth_year) AS min,
       MAX(EXTRACT(YEAR FROM ms.start_date)::int - s.birth_year) AS max
FROM military_unit mu
JOIN military_service ms ON mu.id = ms.unit_id
JOIN soldier s ON ms.soldier_id = s.id
GROUP BY mu.unit_name
ORDER BY mu.unit_name;$sql$,
    expected_result = $json${"columns": ["unit_name", "min", "max"], "data": [["1-й отдельный чехословацкий батальон", 18, 25], ["1-я гвардейская танковая армия", 21, 27], ["1-я морская бригада", 16, 22], ["101-й инженерно-сапёрный батальон", 21, 22], ["101-й полк НКВД", 22, 22], ["101-й учебный полк", 19, 24], ["106-я стрелковая дивизия", 21, 22], ["14-я отдельная штрафная рота", 20, 23], ["150-я стрелковая дивизия", 19, 20], ["16-я воздушная армия", 22, 27], ["2-я ударная армия", 22, 23], ["225-й отдельный инженерный батальон", 19, 21], ["28-я дивизия народного ополчения", 17, 17], ["3-я воздушная армия", 20, 29], ["316-я стрелковая дивизия", 18, 28], ["369-й отдельный батальон морской пехоты", 18, 23], ["37-й гвардейский миномётный полк", 23, 31], ["46-й гвардейский ночной бомбардировочный полк", 18, 29], ["586-й женский истребительный авиаполк", 19, 26], ["62-я армия", 17, 27], ["64-я стрелковая дивизия", 19, 22], ["8-я гвардейская армия", 20, 22], ["88-й отдельный лыжный батальон", 21, 29], ["95-я запасная стрелковая бригада", 18, 19], ["Отдельная медико-санитарная рота", 18, 19], ["Отдельный батальон связи №45", 18, 19], ["Отдельный отряд собак-истребителей танков", 22, 23], ["Отдельный отряд собак-миноискателей", 17, 22]], "row_count": 28, "order_required": true, "order_keys": [{"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 25;

-- Task 0.26 (task_global_id = 26)
UPDATE public.tasks
SET title = $ttl$Городская аналитика$ttl$,
    description = $desc$Вычислите средний возраст солдат на момент призыва по городам призыва (`enlistment_city`). Выведите название города и средний возраст как `avg_age`, округлённый до целого через `ROUND(...::numeric)` (при значении `.5` округление от нуля вверх, без `DATE_PART`/`float8`). Города отсортируйте в обратном алфавитном порядке (`enlistment_city DESC`).

Примечание: используйте `EXTRACT(YEAR FROM enlistment_date)::int - birth_year`.

Поля в результирующей таблице: `enlistment_city`, `avg_age`$desc$,
    clue = $clue$Сгруппируйте таблицу `soldier` по `enlistment_city`, вычислите `ROUND(AVG((EXTRACT(YEAR FROM enlistment_date)::int - birth_year)::numeric))::int AS avg_age` и отсортируйте по `enlistment_city DESC`.$clue$,
    correct_query = $sql$SELECT enlistment_city,
       ROUND(AVG((EXTRACT(YEAR FROM enlistment_date)::int - birth_year)::numeric))::int AS avg_age
FROM soldier
GROUP BY enlistment_city
ORDER BY enlistment_city DESC;$sql$,
    expected_result = $json${"columns": ["enlistment_city", "avg_age"], "data": [["Челябинск", 20], ["Харьков", 22], ["Тула", 24], ["Ташкент", 21], ["Сталинград", 21], ["Смоленск", 20], ["Севастополь", 17], ["Свердловск", 22], ["Саратов", 20], ["Ростов-на-Дону", 20], ["Омск", 24], ["Новосибирск", 22], ["Мурманск", 25], ["Москва", 20], ["Минск", 26], ["Ленинград", 19], ["Курск", 22], ["Куйбышев", 25], ["Краснодар", 23], ["Киев", 28], ["Казань", 24], ["Горький", 20], ["Воронеж", 19]], "row_count": 23, "order_required": true, "order_keys": [{"column": "enlistment_city", "direction": "desc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 26;

-- Task 0.27 (task_global_id = 27)
UPDATE public.tasks
SET title = $ttl$Долгие сражения$ttl$,
    description = $desc$Найдите бои, длившиеся более 30 дней (`end_date - start_date > 30`). Вычисленный столбец назовите `duration_days = (end_date - start_date)::int` (разность дат в днях, без `+ 1`). Результат отсортируйте по убыванию длительности (`duration_days DESC`). Такие операции часто становились переломными.

Поля в результирующей таблице: `battle_name`, `duration_days`$desc$,
    clue = $clue$Вычислите `(end_date - start_date)::int AS duration_days` и отфильтруйте строки в `WHERE (end_date - start_date) > 30`, затем отсортируйте по `duration_days DESC`.$clue$,
    correct_query = $sql$SELECT battle_name,
       (end_date - start_date)::int AS duration_days
FROM battle
WHERE (end_date - start_date) > 30
ORDER BY duration_days DESC;$sql$,
    expected_result = $json${"columns": ["battle_name", "duration_days"], "data": [["Оборона Заполярья", 1190], ["Блокада Ленинграда", 871], ["Ржевская битва", 447], ["Битва за Кавказ", 441], ["Оборона Севастополя", 247], ["Битва за Воронеж", 211], ["Битва за Москву", 202], ["Сталинградская битва", 200], ["Битва за Днепр", 119], ["Будапештская операция", 107], ["Восточно-Прусская операция", 102], ["Демянская операция", 89], ["Операция \"Уран\"", 75], ["Операция \"Багратион\"", 67], ["Смоленское сражение", 62], ["Курская битва", 49], ["Оборона Тулы", 42], ["Керченско-Эльтигенская операция", 41]], "row_count": 18, "order_required": true, "order_keys": [{"column": "duration_days", "direction": "desc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 27;

-- Task 0.28 (task_global_id = 28)
UPDATE public.tasks
SET title = $ttl$История воинских частей$ttl$,
    description = $desc$Сгруппируйте части по году формирования (`formation_year` числом) и подсчитайте их количество (`units_count`). Отсортируйте результат по возрастанию `formation_year`.

Поля в результирующей таблице: `formation_year`, `units_count`$desc$,
    clue = $clue$Извлеките год из `formation_date` с помощью `EXTRACT(YEAR FROM formation_date)::int`, сгруппируйте и отсортируйте по `formation_year`.$clue$,
    correct_query = $sql$SELECT EXTRACT(YEAR FROM formation_date)::int AS formation_year,
       COUNT(*)::int AS units_count
FROM military_unit
GROUP BY EXTRACT(YEAR FROM formation_date)::int
ORDER BY formation_year;$sql$,
    expected_result = $json${"columns": ["formation_year", "units_count"], "data": [[1941, 8], [1942, 12], [1943, 8], [1944, 1]], "row_count": 4, "order_required": true, "order_keys": [{"column": "formation_year", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 28;

-- Task 0.29 (task_global_id = 29)
UPDATE public.tasks
SET title = $ttl$Молодая кровь$ttl$,
    description = $desc$Для каждой части определите год рождения самого молодого солдата (`MAX(birth_year)`). Учитывайте только воинские части, в которых числится хотя бы один солдат по таблице `military_service` (части без военнослужащих не выводите). Назовите вычисленный столбец `youngest_birth_year`, а результат отсортируйте по убыванию годов рождения (`youngest_birth_year DESC`).

Поля в результирующей таблице: `unit_name`, `youngest_birth_year`$desc$,
    clue = $clue$Соедините `military_unit`, `military_service` и `soldier` через `INNER JOIN`, сгруппируйте по `mu.id, mu.unit_name`, вычислите `MAX(s.birth_year) AS youngest_birth_year` и отсортируйте по `youngest_birth_year DESC`.$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       MAX(s.birth_year)::int AS youngest_birth_year
FROM military_unit mu
JOIN military_service ms ON mu.id = ms.unit_id
JOIN soldier s ON ms.soldier_id = s.id
GROUP BY mu.id, mu.unit_name
ORDER BY youngest_birth_year DESC;$sql$,
    expected_result = $json${"columns": ["unit_name", "youngest_birth_year"], "data": [["Отдельный отряд собак-миноискателей", 1926], ["28-я дивизия народного ополчения", 1926], ["Отдельный батальон связи №45", 1925], ["62-я армия", 1925], ["46-й гвардейский ночной бомбардировочный полк", 1925], ["1-я морская бригада", 1925], ["369-й отдельный батальон морской пехоты", 1925], ["150-я стрелковая дивизия", 1924], ["1-й отдельный чехословацкий батальон", 1924], ["225-й отдельный инженерный батальон", 1924], ["95-я запасная стрелковая бригада", 1924], ["Отдельная медико-санитарная рота", 1924], ["3-я воздушная армия", 1924], ["586-й женский истребительный авиаполк", 1923], ["316-я стрелковая дивизия", 1923], ["106-я стрелковая дивизия", 1923], ["8-я гвардейская армия", 1923], ["64-я стрелковая дивизия", 1923], ["101-й учебный полк", 1923], ["1-я гвардейская танковая армия", 1922], ["101-й инженерно-сапёрный батальон", 1922], ["14-я отдельная штрафная рота", 1922], ["Отдельный отряд собак-истребителей танков", 1921], ["88-й отдельный лыжный батальон", 1920], ["101-й полк НКВД", 1920], ["16-я воздушная армия", 1920], ["37-й гвардейский миномётный полк", 1919], ["2-я ударная армия", 1919]], "row_count": 28, "order_required": true, "order_keys": [{"column": "youngest_birth_year", "direction": "desc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 29;

-- Task 0.30 (task_global_id = 30)
UPDATE public.tasks
SET title = $ttl$Танковые части$ttl$,
    description = $desc$Найдите подразделения, оснащённые танками (`equipment_type = 'танки'`). Это важно для анализа бронетанковых сил.

Поля в результирующей таблице: `unit_name`$desc$,
    clue = $clue$Используйте подзапрос с `EXISTS`, проверяющий наличие строки в `equipment` с `e.unit_id = mu.id AND e.equipment_type = 'танки'`.$clue$,
    correct_query = $sql$SELECT mu.unit_name
FROM military_unit mu
WHERE EXISTS (
    SELECT 1 FROM equipment e
    WHERE e.unit_id = mu.id AND e.equipment_type = 'танки'
);$sql$,
    expected_result = $json${"columns": ["unit_name"], "data": [["1-я гвардейская танковая армия"], ["8-я гвардейская армия"]], "row_count": 2, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 30;

-- Task 0.32 (task_global_id = 34)
UPDATE public.tasks
SET title = $ttl$Неуничтоженные враги$ttl$,
    description = $desc$Определите вражеские части, которые не были ликвидированы в боях на советско-германском фронте (`destruction_date IS NULL`). Отсортируйте результат по названию части `unit_name` в обратном алфавитном порядке (`unit_name DESC`). Это может указывать на сохранившиеся резервные соединения.

Поля в результирующей таблице: `unit_name`$desc$,
    clue = $clue$Используйте `EXCEPT` (или фильтр `destruction_date IS NULL`) по таблице `enemy_unit` и отсортируйте по `unit_name DESC`.$clue$,
    correct_query = $sql$SELECT unit_name FROM enemy_unit
EXCEPT
SELECT unit_name FROM enemy_unit WHERE destruction_date IS NOT NULL
ORDER BY unit_name DESC;$sql$,
    expected_result = $json${"columns": ["unit_name"], "data": [["19-я армия"], ["1-я парашютная армия"]], "row_count": 2, "order_required": true, "order_keys": [{"column": "unit_name", "direction": "desc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 34;

-- Task 1.2 (task_global_id = 63)
UPDATE public.tasks
SET title = $ttl$Снабжение перед операцией$ttl$,
    description = $desc$Для воинских частей, у которых общее количество всего снаряжения на складе превышает 1000 единиц, выведите название части (`unit_name`), а также суммарное количество находящихся в ней боеприпасов (`ammunition_total`, `equipment_type = 'боеприпасы'`) и медикаментов (`medicine_total`, `equipment_type = 'медицина'`). Если нужного типа нет, выведите `0`. Отсортируйте по алфавиту `unit_name`.

Поля в результирующей таблице: `unit_name`, `ammunition_total`, `medicine_total`$desc$,
    clue = $clue$Сгруппируйте `military_unit` и `equipment` по `mu.id, mu.unit_name`, отфильтруйте `HAVING SUM(e.quantity) > 1000` и посчитайте суммы по типам через `COALESCE(SUM(e.quantity) FILTER (WHERE e.equipment_type = ...), 0)`.$clue$,
    correct_query = $sql$SELECT mu.unit_name,
       COALESCE(SUM(e.quantity) FILTER (WHERE e.equipment_type = 'боеприпасы'), 0)::int AS ammunition_total,
       COALESCE(SUM(e.quantity) FILTER (WHERE e.equipment_type = 'медицина'), 0)::int AS medicine_total
FROM military_unit mu
JOIN equipment e ON mu.id = e.unit_id
GROUP BY mu.id, mu.unit_name
HAVING SUM(e.quantity) > 1000
ORDER BY mu.unit_name;$sql$,
    expected_result = $json${"columns": ["unit_name", "ammunition_total", "medicine_total"], "data": [["1-я гвардейская танковая армия", 4200, 0], ["1-я морская бригада", 22000, 220], ["101-й инженерно-сапёрный батальон", 18000, 0], ["2-я ударная армия", 0, 0], ["3-я воздушная армия", 0, 0], ["316-я стрелковая дивизия", 77000, 0], ["37-й гвардейский миномётный полк", 18000, 0], ["586-й женский истребительный авиаполк", 6000, 0], ["62-я армия", 121000, 830], ["64-я стрелковая дивизия", 28000, 0], ["7-я гвардейская миномётная дивизия", 20000, 0], ["Отдельная медико-санитарная рота", 6000, 180]], "row_count": 12, "order_required": true, "order_keys": [{"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 63;

-- Task 1.7 (task_global_id = 75)
UPDATE public.tasks
SET title = $ttl$Первый и последний$ttl$,
    description = $desc$Определите первого и последнего солдата, вступившего в каждую часть (по `military_service.start_date`, при равенстве — по `military_service.id`). Учитывайте только воинские части, в которых числится хотя бы один солдат по таблице `military_service` (части без военнослужащих не выводите). Выведите название части (`unit_name`), ФИО первого (`first_enlisted`) и последнего (`last_enlisted`) вступившего солдата. Результат отсортируйте по `unit_id`.

Поля в результирующей таблице: `unit_name`, `first_enlisted`, `last_enlisted`$desc$,
    clue = $clue$Используйте `SELECT DISTINCT` (или подзапрос/CTE) с `FIRST_VALUE()` и `LAST_VALUE()` `OVER (PARTITION BY mu.id ORDER BY ms.start_date, ms.id)`. Для `LAST_VALUE` обязательно задайте рамку окна `ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING`.$clue$,
    correct_query = $sql$SELECT unit_name, first_enlisted, last_enlisted
FROM (
    SELECT DISTINCT mu.id AS unit_id,
           mu.unit_name,
           FIRST_VALUE(s.full_name) OVER w AS first_enlisted,
           LAST_VALUE(s.full_name) OVER w AS last_enlisted
    FROM military_unit mu
    JOIN military_service ms ON mu.id = ms.unit_id
    JOIN soldier s ON ms.soldier_id = s.id
    WINDOW w AS (
        PARTITION BY mu.id
        ORDER BY ms.start_date, ms.id
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    )
) sub
ORDER BY unit_id;$sql$,
    expected_result = $json${"columns": ["unit_name", "first_enlisted", "last_enlisted"], "data": [["316-я стрелковая дивизия", "Иванов Алексей Петрович", "Морозов Иван Кузьмич"], ["62-я армия", "Смирнова Анна Васильевна", "Павлов Яков Фёдорович"], ["1-я гвардейская танковая армия", "Ивановский Виктор Олегович", "Михайлов Олег Сергеевич"], ["150-я стрелковая дивизия", "Зайцева Людмила Михайловна", "Алексеева Наталья Петровна"], ["16-я воздушная армия", "Жуков Андрей Григорьевич", "Фомин Виктор Степанович"], ["2-я ударная армия", "Гусев Николай Васильевич", "Громов Михаил Сергеевич"], ["8-я гвардейская армия", "Попов Игорь Дмитриевич", "Орлова Вера Павловна"], ["3-я воздушная армия", "Фёдоров Игорь Васильевич", "Новиков Александр Иванович"], ["106-я стрелковая дивизия", "Васнецова Татьяна Дмитриевна", "Романов Алексей Семёнович"], ["14-я отдельная штрафная рота", "Сидоров Василий Павлович", "Захаров Илья Константинович"], ["1-я морская бригада", "Борисов Фёдор Петрович", "Фролов Павел Сергеевич"], ["Отдельная медико-санитарная рота", "Киселёва Вера Николаевна", "Медведева Ирина Павловна"], ["88-й отдельный лыжный батальон", "Беляев Павел Дмитриевич", "Карпов Степан Ильич"], ["101-й полк НКВД", "Лебедев Константин Петрович", "Семёнова Валентина Михайловна"], ["369-й отдельный батальон морской пехоты", "Ковалёв Сергей Николаевич", "Егоров Павел Николаевич"], ["1-й отдельный чехословацкий батальон", "Белов Дмитрий Николаевич", "Воронцова Лидия Павловна"], ["586-й женский истребительный авиаполк", "Иванова Светлана Николаевна", "Буданова Екатерина Васильевна"], ["28-я дивизия народного ополчения", "Горбачёв Алексей Дмитриевич", "Волкова Елена Сергеевна"], ["Отдельный отряд собак-истребителей танков", "Марков Евгений Андреевич", "Сидорова Екатерина Петровна"], ["37-й гвардейский миномётный полк", "Смирнов Василий Иванович", "Куликов Сергей Иванович"], ["Отдельный батальон связи №45", "Жукова Елена Викторовна", "Крылова Надежда Фёдоровна"], ["225-й отдельный инженерный батальон", "Савельев Роман Олегович", "Орлов Денис Сергеевич"], ["101-й учебный полк", "Гришин Алексей Петрович", "Давыдов Юрий Михайлович"], ["64-я стрелковая дивизия", "Ткаченко Иван Григорьевич", "Соколовская Надежда Викторовна"], ["46-й гвардейский ночной бомбардировочный полк", "Никулина Евдокия Андреевна", "Громова Екатерина Ивановна"], ["101-й инженерно-сапёрный батальон", "Морозова Анна Сергеевна", "Антонов Глеб Викторович"], ["Отдельный отряд собак-миноискателей", "Кузнецов Артём Игоревич", "Ковалёва Ольга Дмитриевна"], ["95-я запасная стрелковая бригада", "Власов Артём Сергеевич", "Ершова Мария Алексеевна"]], "row_count": 28, "order_required": true, "order_keys": [], "strict_order": true, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 75;

-- Task 1.10 (task_global_id = 67)
UPDATE public.tasks
SET title = $ttl$Снаряжение героев$ttl$,
    description = $desc$Найдите солдат, получивших снаряжение 12 января 1943 года. Сведения необходимы для учёта полевого снабжения бойцов на фронте. Примечание: дату в SQL задавайте в ISO-формате `'1943-01-12'` (`DATE '1943-01-12'`, формат `YYYY-MM-DD`, так как сервер использует `DateStyle = MDY`). Выведите уникальные ФИО солдат.

Поля в результирующей таблице: `full_name`$desc$,
    clue = $clue$Соедините `soldier` и `equipment_assignment` по `soldier_id` и отфильтруйте `issue_date = DATE '1943-01-12'` (формат `YYYY-MM-DD`).$clue$,
    correct_query = $sql$SELECT DISTINCT s.full_name
FROM soldier s
JOIN equipment_assignment ea ON s.id = ea.soldier_id
WHERE ea.issue_date = DATE '1943-01-12';$sql$,
    expected_result = $json${"columns": ["full_name"], "data": [["Павлов Яков Фёдорович"], ["Смирнова Анна Васильевна"]], "row_count": 2, "order_required": false, "order_keys": [], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 67;

-- Task 1.11 (task_global_id = 69)
UPDATE public.tasks
SET title = $ttl$Возрастные категории$ttl$,
    description = $desc$Посчитайте, сколько солдат в каждой возрастной группе на момент начала войны (`1941 - birth_year`). Используйте точные строковые метки `'< 18'`, `'18-25'` и `'> 25'` в столбце `age_group`, а количество солдат назовите `quantity`. Результат отсортируйте по убыванию `quantity`.

Поля в результирующей таблице: `age_group`, `quantity`$desc$,
    clue = $clue$Используйте `CASE` с условиями на `1941 - birth_year` (`< 18`, `BETWEEN 18 AND 25`, `> 25`), сгруппируйте по `age_group` и отсортируйте по `quantity DESC`.$clue$,
    correct_query = $sql$SELECT CASE
           WHEN (1941 - birth_year) < 18 THEN '< 18'
           WHEN (1941 - birth_year) BETWEEN 18 AND 25 THEN '18-25'
           ELSE '> 25'
       END AS age_group,
       COUNT(*)::int AS quantity
FROM soldier
GROUP BY age_group
ORDER BY quantity DESC;$sql$,
    expected_result = $json${"columns": ["age_group", "quantity"], "data": [["18-25", 49], ["< 18", 17], ["> 25", 7]], "row_count": 3, "order_required": true, "order_keys": [{"column": "quantity", "direction": "desc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 69;

-- Task 1.13 (task_global_id = 70)
UPDATE public.tasks
SET title = $ttl$Путь солдата$ttl$,
    description = $desc$Для проведения комплексного аудита материально-технического обеспечения выведите список выданного снаряжения с привязкой к бойцу и его воинской части. Выведите полное имя солдата (`full_name`), название подразделения (`unit_name`), наименование предмета (`item_name`), количество (`quantity`) и дату выдачи (`issue_date`). Отсортируйте результат по `full_name`, затем по `issue_date`.

Поля в результирующей таблице: `full_name`, `unit_name`, `item_name`, `quantity`, `issue_date`$desc$,
    clue = $clue$Используйте цепочку `INNER JOIN` для 5 таблиц: `soldier -> military_service -> military_unit`, а также `soldier -> equipment_assignment -> equipment`.$clue$,
    correct_query = $sql$SELECT s.full_name, u.unit_name, e.item_name, ea.quantity, ea.issue_date
FROM soldier s
JOIN military_service ms ON s.id = ms.soldier_id
JOIN military_unit u ON ms.unit_id = u.id
JOIN equipment_assignment ea ON s.id = ea.soldier_id
JOIN equipment e ON ea.equipment_id = e.id
ORDER BY s.full_name, ea.issue_date;$sql$,
    expected_result = $json${"columns": ["full_name", "unit_name", "item_name", "quantity", "issue_date"], "data": [["Белов Алексей Николаевич", "1-я морская бригада", "Винтовка СВТ-40", 1, "1941-10-25"], ["Васнецова Татьяна Дмитриевна", "106-я стрелковая дивизия", "ПТРД", 1, "1944-03-01"], ["Громов Михаил Сергеевич", "2-я ударная армия", "Сапёрная лопатка", 1, "1943-08-15"], ["Гусев Николай Васильевич", "2-я ударная армия", "Пистолет-пулемёт ППШ-41", 1, "1943-06-15"], ["Жуков Андрей Григорьевич", "16-я воздушная армия", "Ил-2", 1, "1943-05-05"], ["Зайцева Людмила Михайловна", "150-я стрелковая дивизия", "Снайперская винтовка СВТ-40", 1, "1943-04-10"], ["Иванов Алексей Петрович", "316-я стрелковая дивизия", "Патроны 7.62 мм", 120, "1942-03-02"], ["Иванов Алексей Петрович", "316-я стрелковая дивизия", "Винтовка Мосина", 1, "1942-03-02"], ["Козлов Николай Семёнович", "1-я гвардейская танковая армия", "Т-34", 1, "1943-07-10"], ["Кузнецов Пётр Васильевич", "1-я гвардейская танковая армия", "Танковая радиостанция 9-Р", 1, "1943-02-15"], ["Куликов Сергей Иванович", "37-й гвардейский миномётный полк", "Реактивные снаряды М-13", 12, "1943-02-01"], ["Новиков Александр Иванович", "3-я воздушная армия", "Пистолет-пулемёт ППШ-41", 1, "1944-09-10"], ["Орлова Вера Павловна", "8-я гвардейская армия", "Радиостанция РБМ-5", 1, "1943-07-10"], ["Орлова Вера Павловна", "8-я гвардейская армия", "Радиостанция РБМ-5", 1, "1945-01-20"], ["Павлов Яков Фёдорович", "62-я армия", "76-мм дивизионная пушка ЗИС-3", 1, "1942-11-15"], ["Павлов Яков Фёдорович", "62-я армия", "Аптечки полевые", 2, "1943-01-11"], ["Павлов Яков Фёдорович", "62-я армия", "Плазменные флаконы", 4, "1943-01-12"], ["Смирнова Анна Васильевна", "62-я армия", "Аптечки полевые", 5, "1943-01-12"], ["Смирнова Анна Васильевна", "62-я армия", "Плазменные флаконы", 3, "1943-01-13"], ["Соколова Ольга Ивановна", "16-я воздушная армия", "Аптечки бортовые", 3, "1942-09-15"]], "row_count": 20, "order_required": true, "order_keys": [{"column": "full_name", "direction": "asc", "mode": "value"}, {"column": "issue_date", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 70;

-- Task 1.15 (task_global_id = 71)
UPDATE public.tasks
SET title = $ttl$Боевые товарищи$ttl$,
    description = $desc$Выявите пары солдат, призванных из одного города. Чтобы избежать дубликатов `(А, Б)` и `(Б, А)`, добавьте условие `s1.id < s2.id` (где `s1` и `s2` — псевдонимы таблицы `soldier`). Назовите столбцы `soldier_name1`, `soldier_name2` и `common_city`. Отсортируйте по `soldier_name1`, затем по `soldier_name2`.

Поля в результирующей таблице: `soldier_name1`, `soldier_name2`, `common_city`$desc$,
    clue = $clue$Примените самосоединение таблицы `soldier s1 JOIN soldier s2 ON s1.enlistment_city = s2.enlistment_city AND s1.id < s2.id`.$clue$,
    correct_query = $sql$SELECT s1.full_name AS soldier_name1,
       s2.full_name AS soldier_name2,
       s1.enlistment_city AS common_city
FROM soldier s1
JOIN soldier s2 ON s1.enlistment_city = s2.enlistment_city AND s1.id < s2.id
ORDER BY soldier_name1, soldier_name2;$sql$,
    expected_result = $json${"columns": ["soldier_name1", "soldier_name2", "common_city"], "data": [["Алексеева Наталья Петровна", "Гусев Николай Васильевич", "Ленинград"], ["Белов Алексей Николаевич", "Фролов Павел Сергеевич", "Севастополь"], ["Белов Дмитрий Николаевич", "Давыдов Юрий Михайлович", "Новосибирск"], ["Беляев Павел Дмитриевич", "Никулина Евдокия Андреевна", "Куйбышев"], ["Беляев Павел Дмитриевич", "Фомин Виктор Степанович", "Куйбышев"], ["Борисов Фёдор Петрович", "Куликов Сергей Иванович", "Сталинград"], ["Борисов Фёдор Петрович", "Попов Игорь Дмитриевич", "Сталинград"], ["Буданова Екатерина Васильевна", "Власов Артём Сергеевич", "Саратов"], ["Буданова Екатерина Васильевна", "Ершова Мария Алексеевна", "Саратов"], ["Буданова Екатерина Васильевна", "Захаров Илья Константинович", "Саратов"], ["Буданова Екатерина Васильевна", "Киселёва Вера Николаевна", "Саратов"], ["Власов Артём Сергеевич", "Ершова Мария Алексеевна", "Саратов"], ["Волкова Елена Сергеевна", "Громова Екатерина Ивановна", "Горький"], ["Волкова Елена Сергеевна", "Жукова Елена Викторовна", "Горький"], ["Волкова Елена Сергеевна", "Орлов Денис Сергеевич", "Горький"], ["Волкова Елена Сергеевна", "Савельев Роман Олегович", "Горький"], ["Волкова Елена Сергеевна", "Сидоров Василий Павлович", "Горький"], ["Волкова Елена Сергеевна", "Сидорова Екатерина Петровна", "Горький"], ["Воронцова Лидия Павловна", "Алексеева Наталья Петровна", "Ленинград"], ["Воронцова Лидия Павловна", "Гусев Николай Васильевич", "Ленинград"], ["Горбачёв Алексей Дмитриевич", "Тихонова Анна Григорьевна", "Воронеж"], ["Гришин Алексей Петрович", "Ткаченко Иван Григорьевич", "Харьков"], ["Громов Михаил Сергеевич", "Иванов Сергей Викторович", "Свердловск"], ["Громов Михаил Сергеевич", "Карпов Степан Ильич", "Свердловск"], ["Громов Михаил Сергеевич", "Михайлов Олег Сергеевич", "Свердловск"], ["Громова Екатерина Ивановна", "Савельев Роман Олегович", "Горький"], ["Громова Екатерина Ивановна", "Сидоров Василий Павлович", "Горький"], ["Денисов Максим Игоревич", "Лебедев Константин Петрович", "Москва"], ["Жукова Елена Викторовна", "Громова Екатерина Ивановна", "Горький"], ["Жукова Елена Викторовна", "Савельев Роман Олегович", "Горький"], ["Жукова Елена Викторовна", "Сидоров Василий Павлович", "Горький"], ["Зайцева Людмила Михайловна", "Алексеева Наталья Петровна", "Ленинград"], ["Зайцева Людмила Михайловна", "Воронцова Лидия Павловна", "Ленинград"], ["Зайцева Людмила Михайловна", "Гусев Николай Васильевич", "Ленинград"], ["Захаров Илья Константинович", "Власов Артём Сергеевич", "Саратов"], ["Захаров Илья Константинович", "Ершова Мария Алексеевна", "Саратов"], ["Захаров Илья Константинович", "Киселёва Вера Николаевна", "Саратов"], ["Иванов Алексей Петрович", "Денисов Максим Игоревич", "Москва"], ["Иванов Алексей Петрович", "Иванова Светлана Николаевна", "Москва"], ["Иванов Алексей Петрович", "Лебедев Константин Петрович", "Москва"], ["Иванов Алексей Петрович", "Литвяк Лидия Владимировна", "Москва"], ["Иванов Алексей Петрович", "Соколовская Надежда Викторовна", "Москва"], ["Иванов Сергей Викторович", "Карпов Степан Ильич", "Свердловск"], ["Иванов Сергей Викторович", "Михайлов Олег Сергеевич", "Свердловск"], ["Иванова Светлана Николаевна", "Денисов Максим Игоревич", "Москва"], ["Иванова Светлана Николаевна", "Лебедев Константин Петрович", "Москва"], ["Иванова Светлана Николаевна", "Литвяк Лидия Владимировна", "Москва"], ["Ивановский Виктор Олегович", "Антонов Глеб Викторович", "Челябинск"], ["Ивановский Виктор Олегович", "Сорокин Владимир Иванович", "Челябинск"], ["Киселёва Вера Николаевна", "Власов Артём Сергеевич", "Саратов"], ["Киселёва Вера Николаевна", "Ершова Мария Алексеевна", "Саратов"], ["Ковалёв Сергей Николаевич", "Антонов Глеб Викторович", "Челябинск"], ["Ковалёв Сергей Николаевич", "Ивановский Виктор Олегович", "Челябинск"], ["Ковалёв Сергей Николаевич", "Крылова Надежда Фёдоровна", "Челябинск"], ["Ковалёв Сергей Николаевич", "Сорокин Владимир Иванович", "Челябинск"], ["Козлов Николай Семёнович", "Гришин Алексей Петрович", "Харьков"], ["Козлов Николай Семёнович", "Ткаченко Иван Григорьевич", "Харьков"], ["Комаров Дмитрий Алексеевич", "Медведева Ирина Павловна", "Казань"], ["Крылова Надежда Фёдоровна", "Антонов Глеб Викторович", "Челябинск"], ["Крылова Надежда Фёдоровна", "Ивановский Виктор Олегович", "Челябинск"], ["Крылова Надежда Фёдоровна", "Сорокин Владимир Иванович", "Челябинск"], ["Кузнецов Артём Игоревич", "Борисов Фёдор Петрович", "Сталинград"], ["Кузнецов Артём Игоревич", "Куликов Сергей Иванович", "Сталинград"], ["Кузнецов Артём Игоревич", "Попов Игорь Дмитриевич", "Сталинград"], ["Литвяк Лидия Владимировна", "Денисов Максим Игоревич", "Москва"], ["Литвяк Лидия Владимировна", "Лебедев Константин Петрович", "Москва"], ["Мельникова Галина Ивановна", "Борисов Фёдор Петрович", "Сталинград"], ["Мельникова Галина Ивановна", "Кузнецов Артём Игоревич", "Сталинград"], ["Мельникова Галина Ивановна", "Куликов Сергей Иванович", "Сталинград"], ["Мельникова Галина Ивановна", "Попов Игорь Дмитриевич", "Сталинград"], ["Михайлов Олег Сергеевич", "Карпов Степан Ильич", "Свердловск"], ["Морозов Иван Кузьмич", "Крылов Андрей Фёдорович", "Тула"], ["Морозова Анна Сергеевна", "Ковалёва Ольга Дмитриевна", "Ташкент"], ["Никулина Евдокия Андреевна", "Фомин Виктор Степанович", "Куйбышев"], ["Орлов Денис Сергеевич", "Громова Екатерина Ивановна", "Горький"], ["Орлов Денис Сергеевич", "Жукова Елена Викторовна", "Горький"], ["Орлов Денис Сергеевич", "Савельев Роман Олегович", "Горький"], ["Орлов Денис Сергеевич", "Сидоров Василий Павлович", "Горький"], ["Орлова Вера Павловна", "Беляев Павел Дмитриевич", "Куйбышев"], ["Орлова Вера Павловна", "Никулина Евдокия Андреевна", "Куйбышев"], ["Орлова Вера Павловна", "Фомин Виктор Степанович", "Куйбышев"], ["Павлов Яков Фёдорович", "Борисов Фёдор Петрович", "Сталинград"], ["Павлов Яков Фёдорович", "Кузнецов Артём Игоревич", "Сталинград"], ["Павлов Яков Фёдорович", "Куликов Сергей Иванович", "Сталинград"], ["Павлов Яков Фёдорович", "Мельникова Галина Ивановна", "Сталинград"], ["Павлов Яков Фёдорович", "Попов Игорь Дмитриевич", "Сталинград"], ["Петров Дмитрий Иванович", "Борисов Фёдор Петрович", "Сталинград"], ["Петров Дмитрий Иванович", "Кузнецов Артём Игоревич", "Сталинград"], ["Петров Дмитрий Иванович", "Куликов Сергей Иванович", "Сталинград"], ["Петров Дмитрий Иванович", "Мельникова Галина Ивановна", "Сталинград"], ["Петров Дмитрий Иванович", "Павлов Яков Фёдорович", "Сталинград"], ["Петров Дмитрий Иванович", "Попов Игорь Дмитриевич", "Сталинград"], ["Попов Игорь Дмитриевич", "Куликов Сергей Иванович", "Сталинград"], ["Распопова Нина Максимовна", "Романов Алексей Семёнович", "Омск"], ["Семёнова Валентина Михайловна", "Распопова Нина Максимовна", "Омск"], ["Семёнова Валентина Михайловна", "Романов Алексей Семёнович", "Омск"], ["Сидоров Василий Павлович", "Савельев Роман Олегович", "Горький"], ["Сидорова Екатерина Петровна", "Громова Екатерина Ивановна", "Горький"], ["Сидорова Екатерина Петровна", "Жукова Елена Викторовна", "Горький"], ["Сидорова Екатерина Петровна", "Орлов Денис Сергеевич", "Горький"], ["Сидорова Екатерина Петровна", "Савельев Роман Олегович", "Горький"], ["Сидорова Екатерина Петровна", "Сидоров Василий Павлович", "Горький"], ["Смирнов Василий Иванович", "Жуковский Виктор Михайлович", "Киев"], ["Смирнова Анна Васильевна", "Алексеева Наталья Петровна", "Ленинград"], ["Смирнова Анна Васильевна", "Воронцова Лидия Павловна", "Ленинград"], ["Смирнова Анна Васильевна", "Гусев Николай Васильевич", "Ленинград"], ["Смирнова Анна Васильевна", "Зайцева Людмила Михайловна", "Ленинград"], ["Соколова Ольга Ивановна", "Буданова Екатерина Васильевна", "Саратов"], ["Соколова Ольга Ивановна", "Власов Артём Сергеевич", "Саратов"], ["Соколова Ольга Ивановна", "Ершова Мария Алексеевна", "Саратов"], ["Соколова Ольга Ивановна", "Захаров Илья Константинович", "Саратов"], ["Соколова Ольга Ивановна", "Киселёва Вера Николаевна", "Саратов"], ["Соколова Ольга Ивановна", "Ткаченко Григорий Петрович", "Саратов"], ["Соколовская Надежда Викторовна", "Денисов Максим Игоревич", "Москва"], ["Соколовская Надежда Викторовна", "Иванова Светлана Николаевна", "Москва"], ["Соколовская Надежда Викторовна", "Лебедев Константин Петрович", "Москва"], ["Соколовская Надежда Викторовна", "Литвяк Лидия Владимировна", "Москва"], ["Сорокин Владимир Иванович", "Антонов Глеб Викторович", "Челябинск"], ["Ткаченко Григорий Петрович", "Буданова Екатерина Васильевна", "Саратов"], ["Ткаченко Григорий Петрович", "Власов Артём Сергеевич", "Саратов"], ["Ткаченко Григорий Петрович", "Ершова Мария Алексеевна", "Саратов"], ["Ткаченко Григорий Петрович", "Захаров Илья Константинович", "Саратов"], ["Ткаченко Григорий Петрович", "Киселёва Вера Николаевна", "Саратов"], ["Фёдоров Игорь Васильевич", "Комаров Дмитрий Алексеевич", "Казань"], ["Фёдоров Игорь Васильевич", "Медведева Ирина Павловна", "Казань"], ["Фёдорова Мария Ивановна", "Буданова Екатерина Васильевна", "Саратов"], ["Фёдорова Мария Ивановна", "Власов Артём Сергеевич", "Саратов"], ["Фёдорова Мария Ивановна", "Ершова Мария Алексеевна", "Саратов"], ["Фёдорова Мария Ивановна", "Захаров Илья Константинович", "Саратов"], ["Фёдорова Мария Ивановна", "Киселёва Вера Николаевна", "Саратов"], ["Фёдорова Мария Ивановна", "Соколова Ольга Ивановна", "Саратов"], ["Фёдорова Мария Ивановна", "Ткаченко Григорий Петрович", "Саратов"]], "row_count": 132, "order_required": true, "order_keys": [{"column": "soldier_name1", "direction": "asc", "mode": "value"}, {"column": "soldier_name2", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 71;

-- Task 1.16 (task_global_id = 43)
UPDATE public.tasks
SET title = $ttl$Гендерный баланс$ttl$,
    description = $desc$Определите части, где количество мужчин и женщин неравно. Выведите название части (`military_unit_name`) и отсортируйте результат в обратном алфавитном порядке (`military_unit_name DESC`). Это отразит гендерные особенности мобилизации.

Поля в результирующей таблице: `military_unit_name`$desc$,
    clue = $clue$Соедините `military_unit`, `military_service` и `soldier`, сгруппируйте по `mu.id, mu.unit_name` и сравните суммы по полу в `HAVING` с `SUM(CASE ...)`.$clue$,
    correct_query = $sql$SELECT mu.unit_name AS military_unit_name
FROM military_unit mu
JOIN military_service ms ON mu.id = ms.unit_id
JOIN soldier s ON ms.soldier_id = s.id
GROUP BY mu.id, mu.unit_name
HAVING SUM(CASE WHEN s.gender = 'мужской' THEN 1 ELSE 0 END)
    <> SUM(CASE WHEN s.gender = 'женский' THEN 1 ELSE 0 END)
ORDER BY military_unit_name DESC;$sql$,
    expected_result = $json${"columns": ["military_unit_name"], "data": [["Отдельный батальон связи №45"], ["Отдельная медико-санитарная рота"], ["88-й отдельный лыжный батальон"], ["8-я гвардейская армия"], ["62-я армия"], ["586-й женский истребительный авиаполк"], ["46-й гвардейский ночной бомбардировочный полк"], ["37-й гвардейский миномётный полк"], ["369-й отдельный батальон морской пехоты"], ["316-я стрелковая дивизия"], ["3-я воздушная армия"], ["225-й отдельный инженерный батальон"], ["2-я ударная армия"], ["16-я воздушная армия"], ["150-я стрелковая дивизия"], ["14-я отдельная штрафная рота"], ["101-й учебный полк"], ["1-я морская бригада"], ["1-я гвардейская танковая армия"], ["1-й отдельный чехословацкий батальон"]], "row_count": 20, "order_required": true, "order_keys": [{"column": "military_unit_name", "direction": "desc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 43;

-- Task 1.17 (task_global_id = 44)
UPDATE public.tasks
SET title = $ttl$Служившие в Сталинграде$ttl$,
    description = $desc$Найдите всех солдат, служивших в частях, дислоцированных в Сталинграде (`location = 'Сталинград'`). Сведения нужны для учёта личного состава частей сталинградского гарнизона. Отсортируйте результат по алфавиту `full_name`.

Поля в результирующей таблице: `full_name`$desc$,
    clue = $clue$Используйте `SELECT DISTINCT s.full_name FROM soldier s JOIN military_service ms ON s.id = ms.soldier_id WHERE ms.unit_id IN (SELECT id FROM military_unit WHERE location = 'Сталинград') ORDER BY s.full_name;`.$clue$,
    correct_query = $sql$SELECT DISTINCT s.full_name
FROM soldier s
JOIN military_service ms ON s.id = ms.soldier_id
WHERE ms.unit_id IN (
    SELECT id FROM military_unit WHERE location = 'Сталинград'
)
ORDER BY s.full_name;$sql$,
    expected_result = $json${"columns": ["full_name"], "data": [["Буданова Екатерина Васильевна"], ["Жуковский Виктор Михайлович"], ["Иванова Светлана Николаевна"], ["Киселёва Вера Николаевна"], ["Куликов Сергей Иванович"], ["Литвяк Лидия Владимировна"], ["Медведева Ирина Павловна"], ["Павлов Яков Фёдорович"], ["Петров Дмитрий Иванович"], ["Смирнов Василий Иванович"], ["Смирнова Анна Васильевна"], ["Соколовская Надежда Викторовна"], ["Ткаченко Григорий Петрович"], ["Ткаченко Иван Григорьевич"]], "row_count": 14, "order_required": true, "order_keys": [{"column": "full_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 44;

-- Task 1.18 (task_global_id = 72)
UPDATE public.tasks
SET title = $ttl$Чисто мужские/женские части$ttl$,
    description = $desc$Выведите названия частей, состоящих исключительно из мужчин или исключительно из женщин. Учитывайте только воинские части, в которых числится хотя бы один солдат по таблице `military_service` (части без военнослужащих не выводите). Назовите столбец `military_unit_name` и отсортируйте результат по алфавиту.

Поля в результирующей таблице: `military_unit_name`$desc$,
    clue = $clue$Примените `UNION` для объединения частей с мужчинами без женщин и с женщинами без мужчин (через `EXISTS` и `NOT EXISTS` по `military_service` и `soldier`).$clue$,
    correct_query = $sql$SELECT mu.unit_name AS military_unit_name
FROM military_unit mu
WHERE EXISTS (
    SELECT 1 FROM military_service ms JOIN soldier s ON ms.soldier_id = s.id
    WHERE ms.unit_id = mu.id AND s.gender = 'мужской'
) AND NOT EXISTS (
    SELECT 1 FROM military_service ms JOIN soldier s ON ms.soldier_id = s.id
    WHERE ms.unit_id = mu.id AND s.gender = 'женский'
)
UNION
SELECT mu.unit_name AS military_unit_name
FROM military_unit mu
WHERE EXISTS (
    SELECT 1 FROM military_service ms JOIN soldier s ON ms.soldier_id = s.id
    WHERE ms.unit_id = mu.id AND s.gender = 'женский'
) AND NOT EXISTS (
    SELECT 1 FROM military_service ms JOIN soldier s ON ms.soldier_id = s.id
    WHERE ms.unit_id = mu.id AND s.gender = 'мужской'
)
ORDER BY military_unit_name;$sql$,
    expected_result = $json${"columns": ["military_unit_name"], "data": [["1-я гвардейская танковая армия"], ["1-я морская бригада"], ["101-й учебный полк"], ["14-я отдельная штрафная рота"], ["2-я ударная армия"], ["225-й отдельный инженерный батальон"], ["3-я воздушная армия"], ["369-й отдельный батальон морской пехоты"], ["37-й гвардейский миномётный полк"], ["46-й гвардейский ночной бомбардировочный полк"], ["586-й женский истребительный авиаполк"], ["88-й отдельный лыжный батальон"], ["Отдельный батальон связи №45"]], "row_count": 13, "order_required": true, "order_keys": [{"column": "military_unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 72;

-- Task 1.19 (task_global_id = 46)
UPDATE public.tasks
SET title = $ttl$Накопление резервов призыва$ttl$,
    description = $desc$Для оценки темпов мобилизации рассчитайте общее количество призывников по годам и нарастающий итог призыва по годам. Выведите год призыва числом (`year`), число призванных в этом году (`yearly_enlisted`) и накопленный итог призыва (`cumulative_enlisted`). Отсортируйте по возрастанию `year`.

Поля в результирующей таблице: `year`, `yearly_enlisted`, `cumulative_enlisted`$desc$,
    clue = $clue$Используйте оконную агрегацию `SUM(COUNT(*)) OVER (ORDER BY EXTRACT(YEAR FROM enlistment_date)::int)` поверх группировки по годам.$clue$,
    correct_query = $sql$SELECT EXTRACT(YEAR FROM enlistment_date)::int AS year,
       COUNT(*)::int AS yearly_enlisted,
       SUM(COUNT(*)) OVER (ORDER BY EXTRACT(YEAR FROM enlistment_date)::int)::int AS cumulative_enlisted
FROM soldier
GROUP BY EXTRACT(YEAR FROM enlistment_date)::int
ORDER BY year;$sql$,
    expected_result = $json${"columns": ["year", "yearly_enlisted", "cumulative_enlisted"], "data": [[1941, 19, 19], [1942, 29, 48], [1943, 22, 70], [1944, 3, 73]], "row_count": 4, "order_required": true, "order_keys": [{"column": "year", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 46;

-- Task 1.21 (task_global_id = 73)
UPDATE public.tasks
SET title = $ttl$Долгосрочная служба$ttl$,
    description = $desc$Выявите солдат, чья завершённая служба длилась более трёх лет (`> 1095` дней). Учитывайте только завершённую службу (`military_service.end_date IS NOT NULL`); длительность службы вычисляйте по формуле `days = (military_service.end_date - military_service.start_date)::int`. Выведите полное имя солдата (`full_name`) и длительность в днях (`days`), отсортировав от меньшей длительности к большей.

Поля в результирующей таблице: `full_name`, `days`$desc$,
    clue = $clue$Отфильтруйте `ms.end_date IS NOT NULL` и `(ms.end_date - ms.start_date) > 1095`; длительность `days` вычислите как `(ms.end_date - ms.start_date)::int`.$clue$,
    correct_query = $sql$SELECT s.full_name,
       (ms.end_date - ms.start_date)::int AS days
FROM soldier s
JOIN military_service ms ON s.id = ms.soldier_id
WHERE ms.end_date IS NOT NULL
  AND (ms.end_date - ms.start_date) > 1095
ORDER BY days ASC;$sql$,
    expected_result = $json${"columns": ["full_name", "days"], "data": [["Громов Михаил Сергеевич", 1126], ["Беляев Павел Дмитриевич", 1132], ["Ершова Мария Алексеевна", 1151], ["Власов Артём Сергеевич", 1156], ["Давыдов Юрий Михайлович", 1184], ["Гришин Алексей Петрович", 1189], ["Лебедев Константин Петрович", 1404]], "row_count": 7, "order_required": true, "order_keys": [{"column": "days", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": [], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 73;

-- Task 1.22 (task_global_id = 50)
UPDATE public.tasks
SET title = $ttl$Силы противника на Курской дуге$ttl$,
    description = $desc$Определите подразделения противника, принимавшие участие в сражении на Курской дуге. Для этого с помощью CTE найдите идентификатор битвы, содержащей в названии «Курск», соедините таблицы `enemy_unit` и `battle_enemy_unit` и отсортируйте результат по алфавиту `unit_name`.

Поля в результирующей таблице: `unit_name`$desc$,
    clue = $clue$Используйте CTE для поиска битвы Курской дуги (`battle_name ILIKE '%Курск%'`) и свяжите с `battle_enemy_unit` и `enemy_unit`.$clue$,
    correct_query = $sql$WITH target_battle AS (
    SELECT id FROM battle WHERE battle_name ILIKE '%Курск%'
)
SELECT eu.unit_name
FROM enemy_unit eu
JOIN battle_enemy_unit beu ON eu.id = beu.enemy_unit_id
WHERE beu.battle_id IN (SELECT id FROM target_battle)
ORDER BY eu.unit_name;$sql$,
    expected_result = $json${"columns": ["unit_name"], "data": [["12-я танковая дивизия"], ["337-я пехотная дивизия"], ["503-й тяжёлый танковый батальон"], ["505-й инженерный батальон"], ["505-й тяжёлый танковый батальон"], ["Армейская группа \"Кемпф\""], ["Дивизия \"Великая Германия\""], ["Эскадра KG27 \"Бёльке\""], ["Эскадра StG2 \"Иммельман\""]], "row_count": 9, "order_required": true, "order_keys": [{"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 50;

-- Task 1.24 (task_global_id = 52)
UPDATE public.tasks
SET title = $ttl$Рейтинг эффективности подразделений$ttl$,
    description = $desc$Составьте рейтинг боевой эффективности воинских подразделений (исключив части, где `combat_efficiency IS NULL`). Выведите название подразделения (`unit_name`), показатель боевой эффективности (`combat_efficiency`), а также два ранга: `eff_rank` с помощью функции `RANK()` и `eff_dense_rank` с помощью `DENSE_RANK()` по убыванию `combat_efficiency`. Отсортируйте по убыванию `combat_efficiency`, затем по `unit_name`.

Поля в результирующей таблице: `unit_name`, `combat_efficiency`, `eff_rank`, `eff_dense_rank`$desc$,
    clue = $clue$Отфильтруйте `WHERE combat_efficiency IS NOT NULL` и примените `RANK() OVER (ORDER BY combat_efficiency DESC)` и `DENSE_RANK() OVER (ORDER BY combat_efficiency DESC)`.$clue$,
    correct_query = $sql$SELECT unit_name,
       combat_efficiency,
       RANK() OVER (ORDER BY combat_efficiency DESC)::int AS eff_rank,
       DENSE_RANK() OVER (ORDER BY combat_efficiency DESC)::int AS eff_dense_rank
FROM military_unit
WHERE combat_efficiency IS NOT NULL
ORDER BY combat_efficiency DESC, unit_name;$sql$,
    expected_result = $json${"columns": ["unit_name", "combat_efficiency", "eff_rank", "eff_dense_rank"], "data": [["8-я гвардейская армия", 98.5, 1, 1], ["150-я стрелковая дивизия", 97.8, 2, 2], ["46-й гвардейский ночной бомбардировочный полк", 96.7, 3, 3], ["37-й гвардейский миномётный полк", 96.5, 4, 4], ["101-й полк НКВД", 96.2, 5, 5], ["1-я гвардейская танковая армия", 95.0, 6, 6], ["586-й женский истребительный авиаполк", 94.1, 7, 7], ["64-я стрелковая дивизия", 92.4, 8, 8], ["62-я армия", 92.3, 9, 9], ["Отдельная медико-санитарная рота", 91.7, 10, 10], ["7-я гвардейская миномётная дивизия", 90.5, 11, 11], ["225-й отдельный инженерный батальон", 89.7, 12, 12], ["101-й инженерно-сапёрный батальон", 89.5, 13, 13], ["106-я стрелковая дивизия", 89.3, 14, 14], ["16-я воздушная армия", 88.9, 15, 15], ["369-й отдельный батальон морской пехоты", 88.9, 15, 15], ["316-я стрелковая дивизия", 85.5, 17, 16], ["Отдельный батальон связи №45", 85.2, 18, 17], ["1-й отдельный чехословацкий батальон", 85.0, 19, 18], ["3-я воздушная армия", 85.0, 19, 18], ["1-я морская бригада", 82.4, 21, 19], ["Отдельный отряд собак-истребителей танков", 82.4, 21, 19], ["Отдельный отряд собак-миноискателей", 81.3, 23, 20], ["2-я ударная армия", 75.2, 24, 21], ["88-й отдельный лыжный батальон", 73.9, 25, 22], ["28-я дивизия народного ополчения", 69.8, 26, 23], ["101-й учебный полк", 68.3, 27, 24], ["14-я отдельная штрафная рота", 65.8, 28, 25]], "row_count": 28, "order_required": true, "order_keys": [{"column": "combat_efficiency", "direction": "desc", "mode": "value"}, {"column": "unit_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 52;

-- Task 1.25 (task_global_id = 74)
UPDATE public.tasks
SET title = $ttl$Хронология призыва в подразделения$ttl$,
    description = $desc$Для каждого воинского подразделения определите порядок прибытия новобранцев. Учитывайте только воинские части, в которых числится хотя бы один солдат по таблице `military_service` (части без военнослужащих не выводите). Выведите наименование подразделения (`unit_name`), ФИО солдата (`full_name`), дату начала службы (`start_date`) и порядковый номер бойца в части (`recruit_order` через `ROW_NUMBER()` с сортировкой `ms.start_date, s.id`). Отсортируйте по `unit_name`, `recruit_order`.

Поля в результирующей таблице: `unit_name`, `full_name`, `start_date`, `recruit_order`$desc$,
    clue = $clue$Используйте `ROW_NUMBER() OVER (PARTITION BY u.id ORDER BY ms.start_date, s.id)::int AS recruit_order`.$clue$,
    correct_query = $sql$SELECT u.unit_name,
       s.full_name,
       ms.start_date,
       ROW_NUMBER() OVER (PARTITION BY u.id ORDER BY ms.start_date, s.id)::int AS recruit_order
FROM military_unit u
JOIN military_service ms ON u.id = ms.unit_id
JOIN soldier s ON ms.soldier_id = s.id
ORDER BY u.unit_name, recruit_order;$sql$,
    expected_result = $json${"columns": ["unit_name", "full_name", "start_date", "recruit_order"], "data": [["1-й отдельный чехословацкий батальон", "Белов Дмитрий Николаевич", "1942-05-25", 1], ["1-й отдельный чехословацкий батальон", "Мельникова Галина Ивановна", "1942-10-01", 2], ["1-й отдельный чехословацкий батальон", "Воронцова Лидия Павловна", "1943-02-01", 3], ["1-я гвардейская танковая армия", "Ивановский Виктор Олегович", "1943-01-22", 1], ["1-я гвардейская танковая армия", "Козлов Николай Семёнович", "1943-01-25", 2], ["1-я гвардейская танковая армия", "Кузнецов Пётр Васильевич", "1943-01-25", 3], ["1-я гвардейская танковая армия", "Сорокин Владимир Иванович", "1943-01-25", 4], ["1-я гвардейская танковая армия", "Михайлов Олег Сергеевич", "1943-01-25", 5], ["1-я морская бригада", "Борисов Фёдор Петрович", "1941-10-15", 1], ["1-я морская бригада", "Белов Алексей Николаевич", "1941-10-20", 2], ["1-я морская бригада", "Фролов Павел Сергеевич", "1941-10-25", 3], ["101-й инженерно-сапёрный батальон", "Морозова Анна Сергеевна", "1943-04-25", 1], ["101-й инженерно-сапёрный батальон", "Антонов Глеб Викторович", "1943-04-25", 2], ["101-й полк НКВД", "Лебедев Константин Петрович", "1941-07-05", 1], ["101-й полк НКВД", "Семёнова Валентина Михайловна", "1942-11-15", 2], ["101-й учебный полк", "Гришин Алексей Петрович", "1942-02-05", 1], ["101-й учебный полк", "Давыдов Юрий Михайлович", "1942-02-10", 2], ["106-я стрелковая дивизия", "Васнецова Татьяна Дмитриевна", "1944-01-15", 1], ["106-я стрелковая дивизия", "Романов Алексей Семёнович", "1944-01-15", 2], ["14-я отдельная штрафная рота", "Сидоров Василий Павлович", "1942-08-05", 1], ["14-я отдельная штрафная рота", "Крылов Андрей Фёдорович", "1942-08-05", 2], ["14-я отдельная штрафная рота", "Захаров Илья Константинович", "1942-08-10", 3], ["150-я стрелковая дивизия", "Зайцева Людмила Михайловна", "1943-03-15", 1], ["150-я стрелковая дивизия", "Денисов Максим Игоревич", "1943-03-18", 2], ["150-я стрелковая дивизия", "Алексеева Наталья Петровна", "1943-03-20", 3], ["16-я воздушная армия", "Жуков Андрей Григорьевич", "1942-08-05", 1], ["16-я воздушная армия", "Соколова Ольга Ивановна", "1942-08-05", 2], ["16-я воздушная армия", "Комаров Дмитрий Алексеевич", "1942-08-10", 3], ["16-я воздушная армия", "Фомин Виктор Степанович", "1942-08-15", 4], ["2-я ударная армия", "Гусев Николай Васильевич", "1941-09-10", 1], ["2-я ударная армия", "Громов Михаил Сергеевич", "1942-04-01", 2], ["225-й отдельный инженерный батальон", "Савельев Роман Олегович", "1943-05-20", 1], ["225-й отдельный инженерный батальон", "Орлов Денис Сергеевич", "1943-06-10", 2], ["28-я дивизия народного ополчения", "Горбачёв Алексей Дмитриевич", "1943-08-01", 1], ["28-я дивизия народного ополчения", "Волкова Елена Сергеевна", "1943-09-20", 2], ["3-я воздушная армия", "Фёдоров Игорь Васильевич", "1942-07-25", 1], ["3-я воздушная армия", "Новиков Александр Иванович", "1944-09-01", 2], ["316-я стрелковая дивизия", "Иванов Алексей Петрович", "1941-08-05", 1], ["316-я стрелковая дивизия", "Иванов Сергей Викторович", "1942-01-12", 2], ["316-я стрелковая дивизия", "Фёдорова Мария Ивановна", "1942-02-01", 3], ["316-я стрелковая дивизия", "Морозов Иван Кузьмич", "1942-08-05", 4], ["369-й отдельный батальон морской пехоты", "Ковалёв Сергей Николаевич", "1943-04-20", 1], ["369-й отдельный батальон морской пехоты", "Егоров Павел Николаевич", "1943-04-20", 2], ["37-й гвардейский миномётный полк", "Смирнов Василий Иванович", "1942-09-05", 1], ["37-й гвардейский миномётный полк", "Куликов Сергей Иванович", "1942-09-05", 2], ["46-й гвардейский ночной бомбардировочный полк", "Никулина Евдокия Андреевна", "1942-05-15", 1], ["46-й гвардейский ночной бомбардировочный полк", "Распопова Нина Максимовна", "1942-05-15", 2], ["46-й гвардейский ночной бомбардировочный полк", "Громова Екатерина Ивановна", "1943-03-05", 3], ["586-й женский истребительный авиаполк", "Иванова Светлана Николаевна", "1942-05-25", 1], ["586-й женский истребительный авиаполк", "Литвяк Лидия Владимировна", "1942-05-25", 2], ["586-й женский истребительный авиаполк", "Буданова Екатерина Васильевна", "1942-05-25", 3], ["62-я армия", "Смирнова Анна Васильевна", "1942-05-05", 1], ["62-я армия", "Петров Дмитрий Иванович", "1942-05-10", 2], ["62-я армия", "Жуковский Виктор Михайлович", "1942-05-15", 3], ["62-я армия", "Павлов Яков Фёдорович", "1942-09-05", 4], ["64-я стрелковая дивизия", "Ткаченко Иван Григорьевич", "1942-07-05", 1], ["64-я стрелковая дивизия", "Соколовская Надежда Викторовна", "1942-07-10", 2], ["8-я гвардейская армия", "Попов Игорь Дмитриевич", "1943-04-20", 1], ["8-я гвардейская армия", "Тихонова Анна Григорьевна", "1943-04-25", 2], ["8-я гвардейская армия", "Орлова Вера Павловна", "1943-07-05", 3], ["88-й отдельный лыжный батальон", "Беляев Павел Дмитриевич", "1941-12-10", 1], ["88-й отдельный лыжный батальон", "Карпов Степан Ильич", "1941-12-10", 2], ["95-я запасная стрелковая бригада", "Власов Артём Сергеевич", "1942-03-10", 1], ["95-я запасная стрелковая бригада", "Ершова Мария Алексеевна", "1942-03-15", 2], ["Отдельная медико-санитарная рота", "Киселёва Вера Николаевна", "1942-09-05", 1], ["Отдельная медико-санитарная рота", "Ткаченко Григорий Петрович", "1942-09-10", 2], ["Отдельная медико-санитарная рота", "Медведева Ирина Павловна", "1942-09-10", 3], ["Отдельный батальон связи №45", "Жукова Елена Викторовна", "1942-11-15", 1], ["Отдельный батальон связи №45", "Крылова Надежда Фёдоровна", "1943-04-20", 2], ["Отдельный отряд собак-истребителей танков", "Марков Евгений Андреевич", "1943-06-10", 1], ["Отдельный отряд собак-истребителей танков", "Сидорова Екатерина Петровна", "1944-02-01", 2], ["Отдельный отряд собак-миноискателей", "Кузнецов Артём Игоревич", "1943-08-05", 1], ["Отдельный отряд собак-миноискателей", "Ковалёва Ольга Дмитриевна", "1943-08-10", 2]], "row_count": 73, "order_required": true, "order_keys": [{"column": "unit_name", "direction": "asc", "mode": "value"}, {"column": "recruit_order", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 74;

-- Task 1.26 (task_global_id = 53)
UPDATE public.tasks
SET title = $ttl$Циклы снабжения подразделений$ttl$,
    description = $desc$Для анализа регулярности поставок снаряжения в части определите предыдущую и следующую даты поступления имущества. Выведите наименование подразделения (`unit_name`), название снаряжения (`item_name`), дату текущей поставки (`last_replenishment`), предыдущей (`prev_replenishment`) и следующей (`next_replenishment`) поставок в этой части. Отсортируйте результат по `unit_name`, `last_replenishment`, `item_name`.

Поля в результирующей таблице: `unit_name`, `item_name`, `last_replenishment`, `prev_replenishment`, `next_replenishment`$desc$,
    clue = $clue$Примените `LAG(e.last_replenishment)` и `LEAD(e.last_replenishment)` с `OVER (PARTITION BY u.id ORDER BY e.last_replenishment, e.item_name)`.$clue$,
    correct_query = $sql$SELECT u.unit_name,
       e.item_name,
       e.last_replenishment,
       LAG(e.last_replenishment) OVER (PARTITION BY u.id ORDER BY e.last_replenishment, e.item_name) AS prev_replenishment,
       LEAD(e.last_replenishment) OVER (PARTITION BY u.id ORDER BY e.last_replenishment, e.item_name) AS next_replenishment
FROM equipment e
JOIN military_unit u ON e.unit_id = u.id
ORDER BY u.unit_name, e.last_replenishment, e.item_name;$sql$,
    expected_result = $json${"columns": ["unit_name", "item_name", "last_replenishment", "prev_replenishment", "next_replenishment"], "data": [["1-я гвардейская танковая армия", "Танковая радиостанция 9-Р", "1943-02-12", null, "1943-07-01"], ["1-я гвардейская танковая армия", "Снаряды 76 мм", "1943-07-01", "1943-02-12", "1943-07-05"], ["1-я гвардейская танковая армия", "Т-34", "1943-07-05", "1943-07-01", null], ["1-я морская бригада", "Винтовка СВТ-40", "1941-10-18", null, "1941-10-25"], ["1-я морская бригада", "82-мм батальонный миномёт БМ-37", "1941-10-25", "1941-10-18", "1941-11-05"], ["1-я морская бригада", "Патроны 7.62 мм", "1941-11-05", "1941-10-25", "1941-12-03"], ["1-я морская бригада", "Аптечки полевые", "1941-12-03", "1941-11-05", "1942-04-12"], ["1-я морская бригада", "50-мм ротный миномёт РМ-38", "1942-04-12", "1941-12-03", null], ["101-й инженерно-сапёрный батальон", "Патроны 7.62 мм", "1943-05-14", null, null], ["106-я стрелковая дивизия", "ПТРД", "1944-02-28", null, null], ["150-я стрелковая дивизия", "Снайперская винтовка СВТ-40", "1943-04-05", null, "1944-01-15"], ["150-я стрелковая дивизия", "БМ-13 \"Катюша\"", "1944-01-15", "1943-04-05", null], ["16-я воздушная армия", "Аптечки бортовые", "1942-09-12", null, "1943-05-01"], ["16-я воздушная армия", "Ил-2", "1943-05-01", "1942-09-12", null], ["2-я ударная армия", "Пистолет-пулемёт ППШ-41", "1942-04-02", null, "1943-08-14"], ["2-я ударная армия", "Сапёрная лопатка", "1943-08-14", "1942-04-02", null], ["225-й отдельный инженерный батальон", "Миноискатель ВИМ-203", "1943-06-02", null, null], ["3-я воздушная армия", "Пистолет-пулемёт ППШ-41", "1943-01-10", null, "1943-09-05"], ["3-я воздушная армия", "ФАБ-100", "1943-09-05", "1943-01-10", null], ["316-я стрелковая дивизия", "122-мм гаубица М-30", "1941-09-12", null, "1941-11-18"], ["316-я стрелковая дивизия", "Патроны 7.62 мм", "1941-11-18", "1941-09-12", "1942-03-01"], ["316-я стрелковая дивизия", "Винтовка Мосина", "1942-03-01", "1941-11-18", "1942-05-10"], ["316-я стрелковая дивизия", "Радиостанция РБМ", "1942-05-10", "1942-03-01", "1942-05-28"], ["316-я стрелковая дивизия", "Патроны 7.62 мм (доп.)", "1942-05-28", "1942-05-10", null], ["37-й гвардейский миномётный полк", "Патроны 7.62 мм", "1942-10-08", null, "1943-01-20"], ["37-й гвардейский миномётный полк", "Реактивные снаряды М-13", "1943-01-20", "1942-10-08", null], ["586-й женский истребительный авиаполк", "Патроны 7.62 мм", "1942-06-18", null, null], ["62-я армия", "Патроны 7.62 мм", "1942-07-22", null, "1942-10-14"], ["62-я армия", "Снаряды 76 мм", "1942-10-14", "1942-07-22", "1942-11-10"], ["62-я армия", "76-мм дивизионная пушка ЗИС-3", "1942-11-10", "1942-10-14", "1942-12-03"], ["62-я армия", "Мины 82 мм", "1942-12-03", "1942-11-10", "1943-01-10"], ["62-я армия", "Аптечки полевые", "1943-01-10", "1942-12-03", "1943-12-01"], ["62-я армия", "Плазменные флаконы", "1943-12-01", "1943-01-10", null], ["64-я стрелковая дивизия", "45-мм противотанковая пушка", "1942-07-18", null, "1942-08-25"], ["64-я стрелковая дивизия", "Патроны 7.62 мм", "1942-08-25", "1942-07-18", null], ["7-я гвардейская миномётная дивизия", "М-31", "1942-12-01", null, "1942-12-01"], ["7-я гвардейская миномётная дивизия", "Патроны 7.62 мм", "1942-12-01", "1942-12-01", null], ["8-я гвардейская армия", "Радиостанция РБМ-5", "1943-05-18", null, "1944-10-01"], ["8-я гвардейская армия", "ИС-2", "1944-10-01", "1943-05-18", null], ["Отдельная медико-санитарная рота", "Патроны 7.62 мм", "1942-09-14", null, "1942-09-20"], ["Отдельная медико-санитарная рота", "Аптечки полевые", "1942-09-20", "1942-09-14", "1942-11-09"], ["Отдельная медико-санитарная рота", "Патроны 7.62 мм (повтор.)", "1942-11-09", "1942-09-20", null], ["Отдельный отряд собак-истребителей танков", "Индивидуальный пакет ППИ-1", "1943-06-15", null, null]], "row_count": 43, "order_required": true, "order_keys": [{"column": "unit_name", "direction": "asc", "mode": "value"}, {"column": "last_replenishment", "direction": "asc", "mode": "value"}, {"column": "item_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 53;

-- Task 2.7 (task_global_id = 59)
UPDATE public.tasks
SET title = $ttl$Критический дефицит снаряжения$ttl$,
    description = $desc$Для анализа состояния снабжения воинских подразделений выявите снаряжение, количество которого значительно отклоняется от среднего уровня по каждому типу (`equipment_type`). Примените оконные функции `AVG(quantity)` и `STDDEV(quantity)` внутри каждого `equipment_type` и присвойте статус: `'Критический дефицит'`, если `STDDEV > 0` и количество меньше среднего более чем на 1,5 стандартного отклонения (`quantity < AVG - 1.5 * STDDEV`); `'Дефицит'`, если количество ниже среднего; иначе `'Норма'`. Отсортируйте по `equipment_type`, `quantity`, `item_name`.

Поля в результирующей таблице: `equipment_type`, `item_name`, `unit_name`, `quantity`, `status`$desc$,
    clue = $clue$Примените оконные функции `AVG(e.quantity) OVER (PARTITION BY e.equipment_type)` и `STDDEV(e.quantity) OVER (PARTITION BY e.equipment_type)` в конструкции `CASE`.$clue$,
    correct_query = $sql$SELECT e.equipment_type,
       e.item_name,
       mu.unit_name,
       e.quantity,
       CASE
           WHEN STDDEV(e.quantity) OVER (PARTITION BY e.equipment_type) > 0
                AND e.quantity < AVG(e.quantity) OVER (PARTITION BY e.equipment_type) - 1.5 * STDDEV(e.quantity) OVER (PARTITION BY e.equipment_type)
           THEN 'Критический дефицит'
           WHEN e.quantity < AVG(e.quantity) OVER (PARTITION BY e.equipment_type)
           THEN 'Дефицит'
           ELSE 'Норма'
       END AS status
FROM equipment e
LEFT JOIN military_unit mu ON e.unit_id = mu.id
ORDER BY e.equipment_type, e.quantity, e.item_name;$sql$,
    expected_result = $json${"columns": ["equipment_type", "item_name", "unit_name", "quantity", "status"], "data": [["авиабомбы", "ФАБ-100", "3-я воздушная армия", 3200, "Норма"], ["артиллерия", "122-мм гаубица М-30", "316-я стрелковая дивизия", 12, "Дефицит"], ["артиллерия", "45-мм противотанковая пушка", "64-я стрелковая дивизия", 16, "Дефицит"], ["артиллерия", "76-мм дивизионная пушка ЗИС-3", "62-я армия", 24, "Норма"], ["боеприпасы", "Патроны 7.62 мм", "Отдельная медико-санитарная рота", 2500, "Дефицит"], ["боеприпасы", "Патроны 7.62 мм (повтор.)", "Отдельная медико-санитарная рота", 3500, "Дефицит"], ["боеприпасы", "Снаряды 76 мм", "1-я гвардейская танковая армия", 4200, "Дефицит"], ["боеприпасы", "Патроны 7.62 мм", "586-й женский истребительный авиаполк", 6000, "Дефицит"], ["боеприпасы", "Реактивные снаряды М-13", "37-й гвардейский миномётный полк", 6000, "Дефицит"], ["боеприпасы", "Патроны 7.62 мм", "37-й гвардейский миномётный полк", 12000, "Дефицит"], ["боеприпасы", "Снаряды 76 мм", "62-я армия", 15000, "Дефицит"], ["боеприпасы", "Патроны 7.62 мм", "101-й инженерно-сапёрный батальон", 18000, "Дефицит"], ["боеприпасы", "Патроны 7.62 мм", "7-я гвардейская миномётная дивизия", 20000, "Дефицит"], ["боеприпасы", "Патроны 7.62 мм", "1-я морская бригада", 22000, "Норма"], ["боеприпасы", "Мины 82 мм", "62-я армия", 26000, "Норма"], ["боеприпасы", "Патроны 7.62 мм", "64-я стрелковая дивизия", 28000, "Норма"], ["боеприпасы", "Патроны 7.62 мм", "316-я стрелковая дивизия", 35000, "Норма"], ["боеприпасы", "Патроны 7.62 мм (доп.)", "316-я стрелковая дивизия", 42000, "Норма"], ["боеприпасы", "Патроны 7.62 мм", "62-я армия", 80000, "Норма"], ["инженерное", "Миноискатель ВИМ-203", "225-й отдельный инженерный батальон", 64, "Дефицит"], ["инженерное", "Сапёрная лопатка", "2-я ударная армия", 850, "Норма"], ["медицина", "Аптечки полевые", "Отдельная медико-санитарная рота", 180, "Дефицит"], ["медицина", "Аптечки бортовые", "16-я воздушная армия", 190, "Дефицит"], ["медицина", "Аптечки полевые", "1-я морская бригада", 220, "Дефицит"], ["медицина", "Индивидуальный пакет ППИ-1", "Отдельный отряд собак-истребителей танков", 310, "Норма"], ["медицина", "Аптечки полевые", "62-я армия", 350, "Норма"], ["медицина", "Плазменные флаконы", "62-я армия", 480, "Норма"], ["миномёты", "82-мм батальонный миномёт БМ-37", "1-я морская бригада", 18, "Дефицит"], ["миномёты", "50-мм ротный миномёт РМ-38", "1-я морская бригада", 24, "Норма"], ["оружие", "Снайперская винтовка СВТ-40", "150-я стрелковая дивизия", 85, "Дефицит"], ["оружие", "Пистолет-пулемёт ППШ-41", "3-я воздушная армия", 140, "Дефицит"], ["оружие", "Винтовка СВТ-40", "1-я морская бригада", 320, "Дефицит"], ["оружие", "Пистолет-пулемёт ППШ-41", "2-я ударная армия", 480, "Норма"], ["оружие", "Винтовка Мосина", "316-я стрелковая дивизия", 1200, "Норма"], ["противотанковые", "ПТРД", "106-я стрелковая дивизия", 68, "Норма"], ["реактивная артиллерия", "БМ-13 \"Катюша\"", "150-я стрелковая дивизия", 12, "Норма"], ["реактивные снаряды", "М-31", "7-я гвардейская миномётная дивизия", 1500, "Норма"], ["самолёты", "Ил-2", "16-я воздушная армия", 45, "Норма"], ["связь", "Радиостанция РБМ", "316-я стрелковая дивизия", 15, "Дефицит"], ["связь", "Радиостанция РБМ-5", "8-я гвардейская армия", 22, "Дефицит"], ["связь", "Танковая радиостанция 9-Р", "1-я гвардейская танковая армия", 45, "Норма"], ["танки", "ИС-2", "8-я гвардейская армия", 42, "Дефицит"], ["танки", "Т-34", "1-я гвардейская танковая армия", 58, "Норма"]], "row_count": 43, "order_required": true, "order_keys": [{"column": "equipment_type", "direction": "asc", "mode": "value"}, {"column": "quantity", "direction": "asc", "mode": "value"}, {"column": "item_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 59;

-- Task 2.12 (task_global_id = 62)
UPDATE public.tasks
SET title = $ttl$Цена сражения$ttl$,
    description = $desc$Для каждой битвы рассчитайте общее количество безвозвратных потерь («убит» или «пропал без вести») среди солдат, участвовавших в ней (`losses`), среднюю исходную боевую эффективность участвовавших подразделений (`avg_efficiency`, округлите до 1 знака) и суммарный объём снаряжения, выданного участвовавшим солдатам за всё время службы (`equipment_used`, без ограничения по датам выдачи). Боец считается участником битвы, если служил в одном из подразделений битвы и период службы пересекается с датами битвы (`ms.start_date <= b.end_date AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)`). Вычислите `cost_ratio = ROUND((losses * 100.0 / NULLIF(avg_efficiency, 0))::numeric, 2)` (до 2 знаков, без вырождения в нули) и ранги `DENSE_RANK()` по убыванию `losses` (`loss_rank`) и по убыванию `avg_efficiency` (`eff_rank`). Отсортируйте по убыванию `cost_ratio`, затем по `battle_name`.

Поля в результирующей таблице: `battle_name`, `losses`, `avg_efficiency`, `equipment_used`, `loss_rank`, `eff_rank`, `cost_ratio`$desc$,
    clue = $clue$Считайте `avg_efficiency` отдельно по частям битвы с `ROUND(AVG(mu.combat_efficiency)::numeric, 1)::float`. При подсчёте потерь и снаряжения соединяйте `military_service` с пересечением дат `ms.start_date <= b.end_date AND (ms.end_date IS NULL OR ms.end_date >= b.start_date)` и `LEFT JOIN equipment_assignment` без фильтра по дате выдачи. `cost_ratio` считайте как `ROUND((losses * 100.0 / NULLIF(avg_efficiency, 0))::numeric, 2)::float`.$clue$,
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
       ROUND((losses * 100.0 / NULLIF(avg_efficiency, 0))::numeric, 2)::float AS cost_ratio
FROM battle_stats
ORDER BY cost_ratio DESC, battle_name;$sql$,
    expected_result = $json${"columns": ["battle_name", "losses", "avg_efficiency", "equipment_used", "loss_rank", "eff_rank", "cost_ratio"], "data": [["Сталинградская битва", 5, 93.4, 27, 1, 9, 5.35], ["Ржевская битва", 4, 82.5, 121, 2, 20, 4.85], ["Оборона Севастополя", 3, 82.4, 1, 3, 21, 3.64], ["Операция \"Уран\"", 3, 93.7, 27, 3, 8, 3.2], ["Блокада Ленинграда", 2, 75.0, 0, 4, 25, 2.67], ["Восточно-Прусская операция", 2, 87.2, 2, 4, 17, 2.29], ["Битва за Москву", 2, 88.0, 121, 4, 16, 2.27], ["Курская битва", 2, 89.1, 6, 4, 14, 2.24], ["Корсунь-Шевченковская операция", 2, 90.0, 2, 4, 13, 2.22], ["Битва за Воронеж", 2, 92.3, 15, 4, 11, 2.17], ["Битва за Днепр", 2, 94.4, 12, 4, 7, 2.12], ["Освобождение Киева", 2, 95.8, 14, 4, 6, 2.09], ["Оборона Заполярья", 1, 73.9, 0, 5, 26, 1.35], ["Демянская операция", 1, 78.0, 2, 5, 22, 1.28], ["Харьковская операция", 1, 85.0, 0, 5, 19, 1.18], ["Освобождение Минска", 1, 91.8, 2, 5, 12, 1.09], ["Операция \"Багратион\"", 1, 92.8, 3, 5, 10, 1.08], ["Балатонская операция", 0, 97.6, 2, 6, 2, 0.0], ["Битва за Берлин", 0, 98.2, 3, 6, 1, 0.0], ["Битва за Кавказ", 0, 96.7, 0, 6, 3, 0.0], ["Битва при Дебрецене", 0, 96.7, 0, 6, 3, 0.0], ["Будапештская операция", 0, 96.7, 0, 6, 3, 0.0], ["Висло-Одерская операция", 0, 96.4, 1, 6, 4, 0.0], ["Керченско-Эльтигенская операция", 0, 88.9, 0, 6, 15, 0.0], ["Маньчжурская операция", 0, 68.3, 0, 6, 27, 0.0], ["Оборона Брестской крепости", 0, 96.2, 0, 6, 5, 0.0], ["Оборона Тулы", 0, 85.2, 0, 6, 18, 0.0], ["Пражская операция", 0, 90.0, 0, 6, 13, 0.0], ["Прорыв блокады Ленинграда", 0, 75.2, 2, 6, 24, 0.0], ["Смоленское сражение", 0, 77.7, 121, 6, 23, 0.0], ["Таллинский переход", 0, 96.2, 0, 6, 5, 0.0]], "row_count": 31, "order_required": true, "order_keys": [{"column": "cost_ratio", "direction": "desc", "mode": "value"}, {"column": "battle_name", "direction": "asc", "mode": "value"}], "strict_order": false, "column_order_strict": true, "numeric_tolerance": 1e-06, "required_constructs": ["cte", "window"], "allow_string_number_coercion": false}$json$::jsonb
WHERE task_global_id = 62;

-- Text polish on Change 6 task 0.3 (task_global_id = 4)
UPDATE public.tasks
SET title = $ttl$Оптимизация численности$ttl$
WHERE task_global_id = 4;

-- Text polish on Change 6 task 0.13 (task_global_id = 14)
UPDATE public.tasks
SET title = $ttl$Сила в единстве$ttl$,
    clue = $clue$Соедините `military_unit` и `military_service` через `LEFT JOIN` (чтобы сохранить части без бойцов со значением `0`), сгруппируйте по `mu.id, mu.unit_name`, выведите `COUNT(DISTINCT ms.soldier_id)::int AS total_soldiers` и отсортируйте по `mu.unit_name`.$clue$
WHERE task_global_id = 14;

-- Text polish on Change 6 task 0.12 (task_global_id = 13)
UPDATE public.tasks
SET title = $ttl$Тип операции$ttl$,
    clue = $clue$Используйте регистронезависимый оператор `~*` с альтернативой `|` внутри шаблона: `battle_name ~* '(освобождение|оборона)'` (или `ILIKE`).$clue$
WHERE task_global_id = 13;

-- Text polish on Change 6 task 1.12 (task_global_id = 76)
UPDATE public.tasks
SET title = $ttl$Скользящие потери$ttl$,
    clue = $clue$Дата смерти — `end_date` из `military_service`. В CTE сгруппируйте бойцов со статусом `'убит'` и `EXTRACT(YEAR FROM ms.end_date) = 1942` по месяцу окончания службы; в основном запросе примените `ROUND(AVG(killed) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)::numeric, 2)::float` (`moving_avg` округлите до 2 знаков).$clue$
WHERE task_global_id = 76;

-- Text polish on Change 6 task 2.1 (task_global_id = 55)
UPDATE public.tasks
SET title = $ttl$Рейтинг героев$ttl$,
    description = $desc$Ранжируйте всех солдат, включая бойцов без наград (для них `medals_count = 0`), по убыванию количества полученных наград внутри их воинской части с помощью `DENSE_RANK()` (`PARTITION BY` подразделение). Выведите ФИО солдата (`full_name`), название подразделения (`unit_name`), количество наград (`medals_count`) и ранг (`medal_rank`). Отсортируйте результат по алфавиту `full_name`, затем по `unit_name`.

Поля в результирующей таблице: `full_name`, `unit_name`, `medals_count`, `medal_rank`$desc$
WHERE task_global_id = 55;

-- Text polish on Change 6 task 2.2 (task_global_id = 78)
UPDATE public.tasks
SET title = $ttl$Сравнение стратегий$ttl$
WHERE task_global_id = 78;

-- Text polish on Change 6 task 1.23 (task_global_id = 51)
UPDATE public.tasks
SET title = $ttl$Категории потерь под Сталинградом$ttl$,
    description = $desc$Оцените итоговые статусы советских бойцов, служивших в подразделениях Сталинградской битвы в период её проведения (через `battle_military_unit` и `battle`, где `ms.start_date <= b.end_date` и `(ms.end_date IS NULL OR ms.end_date >= b.start_date)`). С помощью CTE выделите уникальных бойцов и разделите их по итоговому статусу на две категории: «Безвозвратные потери» (статус `'убит'` или `'пропал без вести'`) и «Санитарные потери» (статус `'ранен'`), и объедините результаты через `UNION ALL`.

Поля в результирующей таблице: `loss_category`, `soldiers_count`$desc$
WHERE task_global_id = 51;
