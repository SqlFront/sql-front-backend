-- ============================================================================
-- Migration: 004_qa_data_hygiene.sql
-- Database: game_db
-- Change: change-qa-game-db-data-hygiene (Wave 2A, 66 confirmed QA findings)
-- Description:
--   1. Schema DDL: add nullable soldier.specialty, add battle.outcome CHECK,
--      document soldier.specialty, battle.outcome, enemy_unit.destruction_date.
--   2. Move enemy unit 24 (18th SS "Horst Wessel") from military_unit to enemy_unit.
--   3. Deduplicate military_unit (17/27), battle (1/16, 8/28), enemy_unit (8/34),
--      fix enemy_unit names/destruction_dates and battle_enemy_unit chronology/theater.
--   4. Fix anachronistic/occupied enlistment cities, split rank vs specialty,
--      rebalance historical unit staffing (preserving unit 6 empty & Mission 5 invariants),
--      fix equipment & equipment_assignment realism/chronology, service & medal dates.
--   5. Populate battle.outcome and eliminate data degeneracy (P6).
--   6. Reset military_service_id_seq and ensure sql_runner SELECT grants.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. SCHEMA DDL
-- ----------------------------------------------------------------------------

ALTER TABLE public.soldier
    ADD COLUMN IF NOT EXISTS specialty character varying;

COMMENT ON COLUMN public.soldier.specialty IS 'Воинская специальность или должность';

ALTER TABLE public.battle
    ADD COLUMN IF NOT EXISTS outcome character varying(32);

COMMENT ON COLUMN public.battle.outcome IS 'Исход сражения: победа СССР, поражение СССР, тактическая ничья';

COMMENT ON COLUMN public.enemy_unit.destruction_date IS 'Дата разгрома/ликвидации или капитуляции соединения (NULL — не было разгромлено в боях на советско-германском фронте)';

-- ----------------------------------------------------------------------------
-- 2. MOVE ENEMY UNIT 24 (18th SS "Horst Wessel") OUT OF military_unit
-- ----------------------------------------------------------------------------

INSERT INTO public.enemy_unit (id, unit_name, unit_type, commander, location, formation_date, destruction_date)
VALUES (
    61,
    '18-я дивизия СС "Хорст Вессель"',
    'СС',
    'Август-Вильгельм Трабандт',
    'Венгрия',
    '1944-01-25',
    '1945-05-08'
)
ON CONFLICT (id) DO UPDATE SET
    unit_name = EXCLUDED.unit_name,
    unit_type = EXCLUDED.unit_type,
    commander = EXCLUDED.commander,
    location = EXCLUDED.location,
    formation_date = EXCLUDED.formation_date,
    destruction_date = EXCLUDED.destruction_date;

-- Move soldier 29 (Жукова Елена Викторовна, связисты) to soviet signal unit 22
UPDATE public.military_service
SET unit_id = 22
WHERE id = 29 AND unit_id = 24;

-- Remove erroneous Kursk link for SS unit 24; add real Kursk link for 1st Guards Tank Army (unit 3)
DELETE FROM public.battle_military_unit
WHERE battle_id = 4 AND unit_id = 24;

INSERT INTO public.battle_military_unit (battle_id, unit_id)
VALUES (4, 3)
ON CONFLICT (battle_id, unit_id) DO NOTHING;

-- Link enemy unit 61 to Budapest operation (1944-10-29..1945-02-13)
INSERT INTO public.battle_enemy_unit (battle_id, enemy_unit_id)
VALUES (10, 61)
ON CONFLICT (battle_id, enemy_unit_id) DO NOTHING;

DELETE FROM public.military_unit
WHERE id = 24;

-- ----------------------------------------------------------------------------
-- 3. DEDUPLICATION & enemy_unit / battle_enemy_unit FIXES
-- ----------------------------------------------------------------------------

-- 3a. Merge Czechoslovak battalion: 27 -> 17
UPDATE public.military_unit
SET unit_name = '1-й отдельный чехословацкий батальон',
    unit_type = 'пехота',
    location = 'Харьков',
    formation_date = '1942-01-30',
    combat_efficiency = 85.0
WHERE id = 17;

UPDATE public.military_service
SET unit_id = 17
WHERE unit_id = 27;

INSERT INTO public.battle_military_unit (battle_id, unit_id)
SELECT battle_id, 17
FROM public.battle_military_unit
WHERE unit_id = 27
ON CONFLICT (battle_id, unit_id) DO NOTHING;

DELETE FROM public.battle_military_unit
WHERE unit_id = 27;

DELETE FROM public.military_unit
WHERE id = 27;

-- 3b. Merge duplicate battles: 16 -> 1 (Brest Fortress), 28 -> 8 (Berlin)
INSERT INTO public.battle_military_unit (battle_id, unit_id)
SELECT 1, unit_id
FROM public.battle_military_unit
WHERE battle_id = 16
ON CONFLICT (battle_id, unit_id) DO NOTHING;

INSERT INTO public.battle_enemy_unit (battle_id, enemy_unit_id)
SELECT 1, enemy_unit_id
FROM public.battle_enemy_unit
WHERE battle_id = 16
ON CONFLICT (battle_id, enemy_unit_id) DO NOTHING;

DELETE FROM public.battle_military_unit WHERE battle_id = 16;
DELETE FROM public.battle_enemy_unit WHERE battle_id = 16;
DELETE FROM public.battle WHERE id = 16;

INSERT INTO public.battle_military_unit (battle_id, unit_id)
SELECT 8, unit_id
FROM public.battle_military_unit
WHERE battle_id = 28
ON CONFLICT (battle_id, unit_id) DO NOTHING;

INSERT INTO public.battle_enemy_unit (battle_id, enemy_unit_id)
SELECT 8, enemy_unit_id
FROM public.battle_enemy_unit
WHERE battle_id = 28
ON CONFLICT (battle_id, enemy_unit_id) DO NOTHING;

DELETE FROM public.battle_military_unit WHERE battle_id = 28;
DELETE FROM public.battle_enemy_unit WHERE battle_id = 28;
DELETE FROM public.battle WHERE id = 28;

-- 3c. Merge duplicate enemy_unit "Grossdeutschland": 34 -> 8
INSERT INTO public.battle_enemy_unit (battle_id, enemy_unit_id)
SELECT battle_id, 8
FROM public.battle_enemy_unit
WHERE enemy_unit_id = 34
ON CONFLICT (battle_id, enemy_unit_id) DO NOTHING;

DELETE FROM public.battle_enemy_unit WHERE enemy_unit_id = 34;

INSERT INTO public.battle_enemy_unit (battle_id, enemy_unit_id)
VALUES (4, 8)
ON CONFLICT (battle_id, enemy_unit_id) DO NOTHING;

DELETE FROM public.enemy_unit WHERE id = 34;

-- 3d. Historical names & destruction dates in enemy_unit
UPDATE public.enemy_unit
SET unit_name = 'Армейская группа "Кемпф"'
WHERE id = 2;

UPDATE public.enemy_unit
SET unit_name = 'Эскадра StG2 "Иммельман"'
WHERE id = 35;

UPDATE public.enemy_unit
SET destruction_date = '1945-05-08'
WHERE id IN (4, 11);

-- 205th Infantry Division surrendered in Courland in May 1945, not June 1944
UPDATE public.enemy_unit
SET destruction_date = '1945-05-08'
WHERE id = 49;

-- Add Japanese Kwantung Army for Manchurian operation (battle 25)
INSERT INTO public.enemy_unit (id, unit_name, unit_type, commander, location, formation_date, destruction_date)
VALUES (
    62,
    'Квантунская армия',
    'пехотная',
    'Отодзо Ямада',
    'Маньчжурия',
    '1919-04-12',
    '1945-09-02'
)
ON CONFLICT (id) DO NOTHING;

-- Add 2 enemy units not destroyed on Eastern Front (withdrawn/Western Front) so task 0.32 stays non-empty
INSERT INTO public.enemy_unit (id, unit_name, unit_type, commander, location, formation_date, destruction_date)
VALUES
    (63, '19-я армия', 'резервная', 'Фридрих Визе', 'Франция', '1943-08-26', NULL),
    (64, '1-я парашютная армия', 'резервная', 'Курт Штудент', 'Нидерланды', '1944-09-04', NULL)
ON CONFLICT (id) DO NOTHING;

-- Remove anachronistic/wrong-theater battle_enemy_unit links
DELETE FROM public.battle_enemy_unit WHERE (battle_id, enemy_unit_id) IN ((25, 31), (8, 48));

INSERT INTO public.battle_enemy_unit (battle_id, enemy_unit_id)
VALUES (25, 62)
ON CONFLICT (battle_id, enemy_unit_id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 4. BATTLE OUTCOMES & NEW BATTLES (P6 anti-degeneracy)
-- ----------------------------------------------------------------------------

UPDATE public.battle
SET outcome = CASE
    WHEN id IN (7, 11, 13) THEN 'поражение СССР'
    WHEN id IN (1, 14, 17) THEN 'тактическая ничья'
    ELSE 'победа СССР'
END;

ALTER TABLE public.battle
    ALTER COLUMN outcome SET NOT NULL,
    ALTER COLUMN outcome SET DEFAULT 'победа СССР';

ALTER TABLE public.battle
    DROP CONSTRAINT IF EXISTS battle_outcome_check;

ALTER TABLE public.battle
    ADD CONSTRAINT battle_outcome_check
    CHECK (outcome IN ('победа СССР', 'поражение СССР', 'тактическая ничья'));

-- Add battles for 0.2 (Stalingrad without 'Сталинград' in name) and 0.12 ('Освобождение' in name)
INSERT INTO public.battle (id, battle_name, start_date, end_date, location, result, importance_level, outcome)
VALUES
    (31, 'Операция "Уран"', '1942-11-19', '1943-02-02', 'Сталинград', 'окружение 6-й армии', 'стратегическая', 'победа СССР'),
    (32, 'Освобождение Киева', '1943-11-03', '1943-11-13', 'Киев', 'освобождение столицы УССР', 'стратегическая', 'победа СССР'),
    (33, 'Освобождение Минска', '1944-06-29', '1944-07-04', 'Минск', 'освобождение столицы БССР', 'стратегическая', 'победа СССР')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.battle_military_unit (battle_id, unit_id)
VALUES
    (3, 21),
    (31, 2),
    (31, 21),
    (31, 26),
    (32, 3),
    (32, 21),
    (33, 8),
    (33, 9)
ON CONFLICT (battle_id, unit_id) DO NOTHING;

INSERT INTO public.battle_enemy_unit (battle_id, enemy_unit_id)
VALUES
    (31, 1),
    (31, 19),
    (32, 26),
    (33, 6),
    (33, 9),
    -- Give enemy_unit 9 (9-я армия) a second victory (already has 11, add 13) for distinct top-3 counts in 2.8 (M2-35)
    (13, 9),
    -- Give enemy_unit 21 (11-я армия) a single victory (already has 7) and enemy_unit 44 (already has 11)
    (13, 17)
ON CONFLICT (battle_id, enemy_unit_id) DO NOTHING;

-- Keep battle 13 enemy_unit 17 valid (formed 1939-11-01, destroyed 1945-05-08) and battle 13 enemy_unit 9 valid (1940-05-15..1945-04-20)
-- Verify victory counts in battle_enemy_unit where outcome = 'поражение СССР' (battles 7, 11, 13):
--   9-я армия (9): 2 victories (11, 13)
--   others (11-я армия 21, 22-я пд 28, KG53 40, 131-я пд 56, 299-я пд 44, Дивизия "Мёртвая голова" 17): 1 victory each

-- ----------------------------------------------------------------------------
-- 5. MILITARY UNITS: attributes, renames, new NULL-efficiency unit 31
-- ----------------------------------------------------------------------------

UPDATE public.military_unit SET unit_type = 'общевойсковая' WHERE id = 8;
UPDATE public.military_unit SET unit_name = '586-й женский истребительный авиаполк' WHERE id = 18;

-- Keep unit 6 (7-я гвардейская миномётная дивизия) at 0 soldiers!
-- Add unit 31 with combat_efficiency IS NULL (for Task 1.24 / M1-71)
INSERT INTO public.military_unit (id, unit_name, unit_type, location, formation_date, combat_efficiency)
VALUES (31, '95-я запасная стрелковая бригада', 'резерв', 'Саратов', '1942-03-01', NULL)
ON CONFLICT (id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 6. EXISTING SOLDIERS (1..40): cities, occupation dates, rank/specialty split
--    Preserving Mission 5 invariants:
--      soldier 1: birth_year=1923, enlistment_date='1941-08-01', open in unit 1
--      soldier 2: birth_year=1925, enlistment_date='1942-01-15'
--      soldier 7: birth_year=1917, enlistment_date='1942-09-01' (city -> 'Сталинград')
--      soldier 15: birth_year=1920, enlistment_date='1942-06-15' (city -> 'Саратов')
-- ----------------------------------------------------------------------------

-- Anachronistic city names
UPDATE public.soldier SET enlistment_city = 'Сталинград' WHERE id = 7;
UPDATE public.soldier SET enlistment_city = 'Куйбышев' WHERE id = 19;

-- Occupied-city enlistments fixed (keeping valid ages >= 16 and compatriot pairs for 1.15)
UPDATE public.soldier SET enlistment_city = 'Саратов', enlistment_date = '1942-01-20' WHERE id = 5;
UPDATE public.soldier SET enlistment_city = 'Куйбышев' WHERE id = 10;
UPDATE public.soldier SET enlistment_city = 'Саратов' WHERE id = 15;
UPDATE public.soldier SET enlistment_city = 'Саратов', birth_year = 1924, enlistment_date = '1942-09-05' WHERE id = 18;
UPDATE public.soldier SET enlistment_city = 'Горький' WHERE id = 25;
UPDATE public.soldier SET enlistment_date = '1941-09-01' WHERE id = 26;
UPDATE public.soldier SET enlistment_city = 'Челябинск' WHERE id = 27;
UPDATE public.soldier SET enlistment_city = 'Горький', birth_year = 1924, enlistment_date = '1943-06-01' WHERE id = 28;
UPDATE public.soldier SET enlistment_city = 'Горький' WHERE id = 29;
UPDATE public.soldier SET enlistment_city = 'Ташкент' WHERE id = 34;
UPDATE public.soldier SET enlistment_city = 'Ташкент' WHERE id = 40;

-- Marines 14 and 39 aligned to 1941-1942 Sevastopol defense (before occupation 1942-07-04)
UPDATE public.soldier SET enlistment_date = '1941-10-15' WHERE id = 14;
UPDATE public.soldier SET birth_year = 1923, enlistment_date = '1941-10-18' WHERE id = 39;

-- Split rank (strictly RKKA military ranks) and specialty for all 40 existing soldiers
UPDATE public.soldier SET rank = v.rank, specialty = v.specialty
FROM (VALUES
    (1,  'рядовой',                    'стрелок'),
    (2,  'старшина медицинской службы','медсестра'),
    (3,  'сержант',                    'артиллерист'),
    (4,  'лейтенант',                  'танкист'),
    (5,  'ефрейтор',                   'санитар'),
    (6,  'капитан',                    'лётчик'),
    (7,  'сержант',                    'стрелок'),
    (8,  'младший сержант',            'снайпер'),
    (9,  'старшина',                   'сапёр'),
    (10, 'младший сержант',            'радист'),
    (11, 'ефрейтор',                   'кавалерист'),
    (12, 'сержант',                    'разведчик'),
    (13, 'майор',                      'командир подразделения'),
    (14, 'рядовой',                    'морской пехотинец'),
    (15, 'капитан медицинской службы', 'хирург'),
    (16, 'полковник',                  'артиллерист'),
    (17, 'ефрейтор',                   'зенитчик'),
    (18, 'рядовой',                    'стрелок'),
    (19, 'подполковник',               'кавалерист'),
    (20, 'ефрейтор',                   'связист'),
    (21, 'лейтенант',                  'танкист'),
    (22, 'старший сержант',            'снайпер'),
    (23, 'полковник',                  'лётчик'),
    (24, 'рядовой',                    'стрелок'),
    (25, 'сержант',                    'радист'),
    (26, 'генерал-майор',              'артиллерист'),
    (27, 'рядовой',                    'санитар'),
    (28, 'рядовой',                    'стрелок'),
    (29, 'младший сержант',            'радист'),
    (30, 'капитан',                    'инженер'),
    (31, 'старший сержант',            'танкист'),
    (32, 'сержант',                    'снайпер'),
    (33, 'полковник',                  'артиллерист'),
    (34, 'ефрейтор',                   'радист'),
    (35, 'рядовой',                    'стрелок'),
    (36, 'майор медицинской службы',   'хирург'),
    (37, 'капитан',                    'инженер'),
    (38, 'младший сержант',            'зенитчик'),
    (39, 'рядовой',                    'морской пехотинец'),
    (40, 'сержант',                    'разведчик')
) AS v(id, rank, specialty)
WHERE public.soldier.id = v.id;

-- ----------------------------------------------------------------------------
-- 7. EXISTING MILITARY_SERVICE (1..40): unit reassignments & chronology fixes
--    Every row MUST satisfy: start_date >= mu.formation_date AND start_date >= s.enlistment_date
--    Casualties MUST overlap at least one battle of their unit.
--    Keep soldier 1 (unit 1), 6 (unit 5), 10 (unit 8) with end_date IS NULL (Mission 5.3).
-- ----------------------------------------------------------------------------

UPDATE public.military_service SET unit_id = v.unit_id, start_date = v.start_date, end_date = v.end_date
FROM (VALUES
    (1,  1,  DATE '1941-08-05', NULL),
    (2,  2,  DATE '1942-05-05', DATE '1943-01-15'),
    (3,  2,  DATE '1942-05-10', DATE '1942-11-20'), -- убит, overlaps battle 3 (Stalingrad)
    (4,  3,  DATE '1943-01-25', DATE '1944-04-20'), -- убит, overlaps battle 4 (Kursk) & 20
    (5,  1,  DATE '1942-02-01', DATE '1942-11-15'), -- пропал без вести, overlaps battle 2 & 11
    (6,  5,  DATE '1942-08-05', NULL),              -- open (Mission 5.3)
    (7,  2,  DATE '1942-09-05', DATE '1943-02-02'),
    (8,  4,  DATE '1943-03-15', DATE '1945-04-30'),
    (9,  7,  DATE '1942-04-01', DATE '1945-05-01'), -- > 1095 days (1126)
    (10, 8,  DATE '1943-07-05', NULL),              -- open (Mission 5.3)
    (11, 9,  DATE '1944-09-01', DATE '1945-03-15'), -- убит, overlaps battle 24
    (12, 10, DATE '1944-01-15', DATE '1945-02-10'), -- пропал без вести, overlaps battle 24
    (13, 3,  DATE '1943-01-25', DATE '1944-12-01'),
    (14, 12, DATE '1941-10-20', DATE '1942-06-25'), -- marine moved to unit 12, убит, overlaps battle 7
    (15, 5,  DATE '1942-08-05', DATE '1945-04-30'),
    (16, 1,  DATE '1942-08-05', DATE '1943-03-15'), -- colonel moved out of penal company 11 -> unit 1
    (17, 19, DATE '1943-09-20', DATE '1944-05-09'), -- Волкова (ПВО) moved out of unit 12 -> unit 19
    (18, 13, DATE '1942-09-10', DATE '1942-11-28'), -- убит, overlaps battle 3 (Stalingrad)
    (19, 14, DATE '1941-12-10', DATE '1945-01-15'), -- > 1095 days (1132)
    (20, 15, DATE '1942-11-15', DATE '1945-05-10'), -- пропал без вести, overlaps battle 11
    (21, 16, DATE '1943-04-20', DATE '1944-11-30'),
    (22, 17, DATE '1942-10-01', DATE '1943-02-02'),
    (23, 9,  DATE '1942-07-25', DATE '1944-08-20'), -- male col moved out of unit 18 -> unit 9, убит, overlaps battle 5
    (24, 19, DATE '1943-08-01', DATE '1944-06-06'), -- пропал без вести, overlaps battle 6
    (25, 20, DATE '1944-02-01', DATE '1945-05-09'),
    (26, 21, DATE '1942-09-05', DATE '1943-11-12'), -- убит, overlaps battle 3 & 15
    (27, 22, DATE '1943-04-20', DATE '1945-05-09'), -- s27 enlisted 1943-04-12
    (28, 23, DATE '1943-06-10', DATE '1943-07-25'), -- пропал без вести, overlaps battle 4
    (29, 22, DATE '1942-11-15', DATE '1943-07-22'), -- moved from SS 24 -> signal bn 22
    (30, 25, DATE '1942-02-05', DATE '1945-05-09'), -- > 1095 days (1189)
    (31, 26, DATE '1942-07-05', DATE '1943-02-02'),
    (32, 17, DATE '1943-02-01', DATE '1944-02-05'), -- merged 27->17, убит, overlaps battle 20
    (33, 2,  DATE '1942-05-15', DATE '1945-05-09'), -- male col moved out of unit 28 -> unit 2, пропал без вести, overlaps 3/15/21
    (34, 29, DATE '1943-04-25', DATE '1944-06-06'),
    (35, 30, DATE '1943-08-05', DATE '1945-04-30'),
    (36, 26, DATE '1942-07-10', DATE '1943-11-20'),
    (37, 17, DATE '1942-05-25', DATE '1942-05-27'), -- merged 27->17, убит, overlaps battle 13 (Kharkov, May 1942!)
    (38, 28, DATE '1943-03-05', DATE '1945-02-01'), -- female Громова stays in unit 28
    (39, 12, DATE '1941-10-25', DATE '1942-07-02'), -- marine moved to unit 12, пропал без вести, overlaps battle 7
    (40, 30, DATE '1943-08-10', DATE '1944-12-10')
) AS v(id, unit_id, start_date, end_date)
WHERE public.military_service.id = v.id;

-- Fix soldier 3 medal (cannot receive Berlin 1945 medal after dying in Nov 1942)
UPDATE public.soldier_medal
SET medal_id = 3, award_date = '1942-09-15'
WHERE soldier_id = 3;

-- Fix soldier 14 medal (was Stalingrad 1943 after dying in Sevastopol 1942)
UPDATE public.soldier_medal
SET medal_id = 3, award_date = '1942-05-10'
WHERE soldier_id = 14;

-- Soldier 12 award_date '1944-07-20' is now <= ms.end_date '1945-02-10' and >= establishment_date '1943-02-02'

-- ----------------------------------------------------------------------------
-- 8. NEW SOLDIERS (41..76) & MILITARY_SERVICE (41..76) FOR ANTI-DEGENERACY (P6)
--    Goals:
--      - >= 2 'Иванов%' + trap 'Ивановский Виктор Олегович' (Task 0.6 / M0-20)
--      - Most units have 2-5 soldiers, some <= 2 and some >= 3 (Task 0.3 HAVING <= 2 filters!)
--      - Mixed units (3:1, 1:4, 2:3) and >= 3 single-gender units with >= 2 soldiers
--        (female: 18, 28; male: 3, 11, 12, 16)
--      - Tie ms.start_date pairs in >= 2 units (Task 1.25 / M1-71)
--      - Killed ('убит') soldiers dying in 5 distinct months of 1942 (Jan, Mar, May, Aug, Nov)
--        with >= 2 killed in Nov 1942 (Task 1.12 / M1-13)
--      - Unit 31 (combat_efficiency IS NULL) has soldiers
--      - Unit 6 has 0 soldiers
--      - All ages at enlistment >= 16, no occupied-city enlistments, all casualties overlap battles
-- ----------------------------------------------------------------------------

INSERT INTO public.soldier (id, full_name, birth_year, gender, rank, branch, specialty, enlistment_city, status, enlistment_date)
VALUES
    -- Ivanov / Ivanovsky cluster for 0.6 (M0-20)
    (41, 'Иванова Светлана Николаевна',    1923, 'женский', 'младший лейтенант', 'авиация',            'лётчик',            'Москва',       'жив',   '1942-05-01'),
    (42, 'Иванов Сергей Викторович',       1920, 'мужской', 'старший сержант',   'танковые войска',    'танкист',           'Свердловск',   'убит',  '1942-01-10'),
    (43, 'Ивановский Виктор Олегович',     1921, 'мужской', 'лейтенант',         'танковые войска',    'танкист',           'Челябинск',    'жив',   '1943-01-10'),
    -- Female pilots for unit 18 (586th women's fighter regt)
    (44, 'Литвяк Лидия Владимировна',      1921, 'женский', 'младший лейтенант', 'авиация',            'лётчик',            'Москва',       'убит',  '1942-05-22'),
    (45, 'Буданова Екатерина Васильевна',  1916, 'женский', 'старший лейтенант', 'авиация',            'лётчик',            'Саратов',      'ранен', '1942-05-22'),
    -- Female aviators for unit 28 (46th guards night bomber regt)
    (46, 'Никулина Евдокия Андреевна',     1917, 'женский', 'гвардии капитан',   'авиация',            'лётчик',            'Куйбышев',     'жив',   '1942-05-12'),
    (47, 'Распопова Нина Максимовна',      1913, 'женский', 'лейтенант',         'авиация',            'лётчик',            'Омск',         'ранен', '1942-05-12'),
    -- Enlisted/junior NCOs for penal company unit 11 (NO senior officers!)
    (48, 'Сидоров Василий Павлович',       1919, 'мужской', 'рядовой',           'пехота',             'стрелок',           'Горький',      'убит',  '1942-08-02'),
    (49, 'Крылов Андрей Фёдорович',        1922, 'мужской', 'ефрейтор',          'инженерные войска',  'сапёр',             'Тула',         'ранен', '1942-08-02'),
    (50, 'Захаров Илья Константинович',    1921, 'мужской', 'младший сержант',   'пехота',             'стрелок',           'Саратов',      'жив',   '1942-08-05'),
    -- Marines for unit 12 (Sevastopol 1941-1942, single-gender male)
    (51, 'Борисов Фёдор Петрович',         1919, 'мужской', 'старшина',          'морская пехота',     'морской пехотинец', 'Сталинград',   'убит',  '1941-10-12'),
    -- Pure male unit 3 (1st Guards Tank Army)
    (52, 'Сорокин Владимир Иванович',      1921, 'мужской', 'старший лейтенант', 'танковые войска',    'танкист',           'Челябинск',    'жив',   '1943-01-22'),
    (53, 'Михайлов Олег Сергеевич',        1922, 'мужской', 'сержант',           'танковые войска',    'механик-водитель',  'Свердловск',   'ранен', '1943-01-22'),
    -- Pure male unit 16 (369th marine bn)
    (54, 'Егоров Павел Николаевич',        1920, 'мужской', 'сержант',           'морская пехота',     'морской пехотинец', 'Краснодар',    'жив',   '1943-04-16'),
    -- Fill unit 4 (150th rifle div) -> mixed
    (55, 'Денисов Максим Игоревич',        1923, 'мужской', 'рядовой',           'пехота',             'стрелок',           'Москва',       'жив',   '1943-03-14'),
    (56, 'Алексеева Наталья Петровна',     1924, 'женский', 'младший сержант',   'пехота',             'снайпер',           'Ленинград',    'жив',   '1943-03-18'),
    -- Fill unit 5 (16th air army) -> mixed 3:1
    (57, 'Комаров Дмитрий Алексеевич',     1918, 'мужской', 'капитан',           'авиация',            'лётчик',            'Казань',       'жив',   '1942-08-05'),
    (58, 'Фомин Виктор Степанович',        1920, 'мужской', 'лейтенант',         'авиация',            'штурман',           'Куйбышев',     'ранен', '1942-08-10'),
    -- Fill unit 7 (2nd shock army)
    (59, 'Гусев Николай Васильевич',       1919, 'мужской', 'сержант',           'пехота',             'стрелок',           'Ленинград',    'жив',   '1941-09-05'),
    -- Fill unit 8 (8th guards army) -> mixed
    (60, 'Попов Игорь Дмитриевич',         1921, 'мужской', 'старший лейтенант', 'пехота',             'командир роты',     'Сталинград',   'жив',   '1943-04-15'),
    (61, 'Тихонова Анна Григорьевна',      1923, 'женский', 'рядовой',           'медицинская служба', 'санитар',           'Воронеж',      'жив',   '1943-04-20'),
    -- Fill unit 10 (106th rifle div)
    (62, 'Романов Алексей Семёнович',      1922, 'мужской', 'сержант',           'пехота',             'стрелок',           'Омск',         'жив',   '1944-01-12'),
    -- Fill unit 13 (medical co) -> mixed 1:3
    (63, 'Киселёва Вера Николаевна',       1924, 'женский', 'ефрейтор',          'медицинская служба', 'медсестра',         'Саратов',      'жив',   '1942-09-02'),
    (64, 'Медведева Ирина Павловна',       1923, 'женский', 'старшина',          'медицинская служба', 'санинструктор',     'Казань',       'жив',   '1942-09-05'),
    -- Fill unit 14 (88th ski bn)
    (65, 'Карпов Степан Ильич',            1920, 'мужской', 'сержант',           'разведка',           'разведчик',         'Свердловск',   'убит',  '1941-12-05'),
    -- Fill unit 15 (101st NKVD regt)
    (66, 'Лебедев Константин Петрович',    1919, 'мужской', 'лейтенант',         'НКВД',               'стрелок',           'Москва',       'жив',   '1941-07-01'),
    -- Fill unit 20 (AT dog unit)
    (67, 'Марков Евгений Андреевич',       1921, 'мужской', 'ефрейтор',          'пехота',             'вожатый-кинолог',   'Курск',        'жив',   '1943-06-05'),
    -- Fill unit 21 (37th guards mortar regt)
    (68, 'Куликов Сергей Иванович',        1919, 'мужской', 'старший сержант',   'артиллерия',         'артиллерист',       'Сталинград',   'жив',   '1942-09-02'),
    -- Fill unit 23 (225th engineer bn)
    (69, 'Савельев Роман Олегович',        1922, 'мужской', 'рядовой',           'инженерные войска',  'сапёр',             'Горький',      'жив',   '1943-05-15'),
    -- Fill unit 25 (101st training regt)
    (70, 'Давыдов Юрий Михайлович',        1923, 'мужской', 'младший сержант',   'пехота',             'инструктор',        'Новосибирск',  'жив',   '1942-02-05'),
    -- Fill unit 29 (101st engineer-sapper bn)
    (71, 'Антонов Глеб Викторович',        1921, 'мужской', 'сержант',           'инженерные войска',  'сапёр',             'Челябинск',    'жив',   '1943-04-22'),
    -- Fill unit 31 (95th reserve rifle brigade, combat_efficiency IS NULL)
    (72, 'Власов Артём Сергеевич',         1924, 'мужской', 'рядовой',           'пехота',             'стрелок',           'Саратов',      'жив',   '1942-03-05'),
    (73, 'Ершова Мария Алексеевна',        1923, 'женский', 'ефрейтор',          'связисты',           'связист',           'Саратов',      'жив',   '1942-03-10')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.military_service (id, soldier_id, unit_id, start_date, end_date)
VALUES
    (41, 41, 18, '1942-05-25', '1945-05-09'),
    (42, 42, 1,  '1942-01-12', '1942-01-28'), -- убит, Jan 1942, overlaps battle 2 (Moscow)
    (43, 43, 3,  '1943-01-22', '1945-05-09'), -- male unit 3
    (44, 44, 18, '1942-05-25', '1942-08-24'), -- убит, Aug 1942, overlaps battle 3 (Stalingrad)
    (45, 45, 18, '1942-05-25', '1944-09-01'), -- tie start_date with 41 & 44 in unit 18!
    (46, 46, 28, '1942-05-15', '1945-05-09'),
    (47, 47, 28, '1942-05-15', '1944-11-20'), -- tie start_date with 46 in unit 28!
    (48, 48, 11, '1942-08-05', '1942-08-29'), -- убит, Aug 1942 (2nd in Aug!), overlaps battle 11 (Rzhev)
    (49, 49, 11, '1942-08-05', '1943-02-10'),
    (50, 50, 11, '1942-08-10', '1943-04-01'),
    (51, 51, 12, '1941-10-15', '1942-03-19'), -- убит, Mar 1942, overlaps battle 7 (Sevastopol)
    (52, 52, 3,  '1943-01-25', '1945-05-09'),
    (53, 53, 3,  '1943-01-25', '1944-10-10'), -- tie start_date with 4 & 13 in unit 3!
    (54, 54, 16, '1943-04-20', '1944-12-15'),
    (55, 55, 4,  '1943-03-18', '1945-05-09'),
    (56, 56, 4,  '1943-03-20', '1945-05-09'),
    (57, 57, 5,  '1942-08-10', '1945-05-09'),
    (58, 58, 5,  '1942-08-15', '1944-07-01'),
    (59, 59, 7,  '1941-09-10', '1944-01-30'),
    (60, 60, 8,  '1943-04-20', '1945-05-09'),
    (61, 61, 8,  '1943-04-25', '1945-05-09'),
    (62, 62, 10, '1944-01-15', '1945-05-09'),
    (63, 63, 13, '1942-09-05', '1945-05-09'),
    (64, 64, 13, '1942-09-10', '1945-05-09'),
    (65, 65, 14, '1941-12-10', '1942-03-25'), -- убит, Mar 1942 (2nd in Mar!), overlaps battle 6 & 18
    (66, 66, 15, '1941-07-05', '1945-05-09'),
    (67, 67, 20, '1943-06-10', '1945-05-09'),
    (68, 68, 21, '1942-09-05', '1945-05-09'),
    (69, 69, 23, '1943-05-20', '1945-05-09'),
    (70, 70, 25, '1942-02-10', '1945-05-09'),
    (71, 71, 29, '1943-04-25', '1945-05-09'),
    (72, 72, 31, '1942-03-10', '1945-05-09'),
    (73, 73, 31, '1942-03-15', '1945-05-09')
ON CONFLICT (id) DO NOTHING;

-- Summary of killed ('убит') in 1942 by month (ms.end_date):
--   Jan 1942 (month 1):  soldier 42 (1942-01-28) -> 1
--   Mar 1942 (month 3):  soldiers 51 (1942-03-19), 65 (1942-03-25) -> 2
--   May 1942 (month 5):  soldier 37 (1942-05-27) -> 1
--   Jun 1942 (month 6):  soldier 14 (1942-06-25) -> 1
--   Aug 1942 (month 8):  soldiers 44 (1942-08-24), 48 (1942-08-29) -> 2
--   Nov 1942 (month 11): soldiers 3 (1942-11-20), 18 (1942-11-28) -> 2
--   (6 distinct months in 1942, 9 killed total -> non-degenerate moving average in Task 1.12!)

-- ----------------------------------------------------------------------------
-- 9. MULTIPLE MEDALS (Task 2.1 / M2-18 & Task 2.10 / M2-40)
--    All dates satisfy: award_date >= s.enlistment_date, award_date >= m.establishment_date,
--    and for 'убит'/'пропал без вести': award_date <= ms.end_date
-- ----------------------------------------------------------------------------

INSERT INTO public.soldier_medal (soldier_id, medal_id, award_date)
VALUES
    -- Multi-medal soldiers (2-3 medals each) + same-unit ties (unit 1, unit 2, unit 3)
    (1,  2, '1943-05-10'),
    (1,  5, '1944-05-15'), -- soldier 1: 3 medals
    (16, 2, '1943-02-20'), -- tie in unit 1 with soldier 1? (16 has 1, 1 has 3)
    (16, 3, '1942-12-01'), -- soldier 16: 2 medals
    (42, 3, '1942-01-25'), -- unit 1 medal 3 awarded >= 2 (soldiers 1, 16, 42)!
    (2,  6, '1943-01-10'), -- soldier 2: 2 medals (unit 2)
    (7,  6, '1943-01-28'), -- soldier 7: 2 medals (unit 2 tie with soldier 2!) + unit 2 medal 6 awarded = 2!
    (4,  2, '1943-08-25'), -- unit 3
    (13, 3, '1943-09-10'), -- soldier 13: 2 medals (unit 3)
    (13, 4, '1944-03-15'), -- soldier 13: 3 medals
    (4,  3, '1943-09-15'), -- unit 3 medal 3 awarded = 2 (soldiers 4, 13)!
    (6,  4, '1943-08-30'), -- soldier 6: 2 medals (unit 5)
    (15, 2, '1943-10-05')  -- soldier 15: 2 medals (unit 5 tie with soldier 6!)
ON CONFLICT (soldier_id, medal_id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 10. EQUIPMENT & EQUIPMENT_ASSIGNMENT: realism, varied dates, P6 anti-degeneracy
--     IMPORTANT: NO item_name may have LENGTH(item_name) = 4 (Task 0.11)!
-- ----------------------------------------------------------------------------

-- Fix equipment 6 (БМ-13 "Катюша" -> реактивная артиллерия) and 22/23 (full names & realistic qty)
UPDATE public.equipment SET equipment_type = 'реактивная артиллерия' WHERE id = 6;
UPDATE public.equipment SET item_name = '82-мм батальонный миномёт БМ-37', quantity = 18, last_replenishment = '1941-10-25' WHERE id = 22;
UPDATE public.equipment SET item_name = '50-мм ротный миномёт РМ-38', quantity = 24, last_replenishment = '1942-04-12' WHERE id = 23;

-- Replace boilerplate '1942-03-05' and dates < mu.formation_date with varied realistic dates & scaled qty
UPDATE public.equipment SET quantity = 35000, last_replenishment = '1941-11-18' WHERE id = 2;  -- unit 1 (div, form 1941-07-15)
UPDATE public.equipment SET quantity = 80000, last_replenishment = '1942-07-22' WHERE id = 15; -- unit 2 (army, form 1942-05-01)
UPDATE public.equipment SET quantity = 2500,  last_replenishment = '1942-09-14' WHERE id = 16; -- unit 13 (med co, form 1942-09-01)
UPDATE public.equipment SET quantity = 6000,  last_replenishment = '1942-06-18' WHERE id = 17; -- unit 18 (regt, form 1942-05-20)
UPDATE public.equipment SET quantity = 12000, last_replenishment = '1942-10-08' WHERE id = 18; -- unit 21 (regt, form 1942-09-01)
UPDATE public.equipment SET quantity = 28000, last_replenishment = '1942-08-25' WHERE id = 19; -- unit 26 (div, form 1942-07-01)
UPDATE public.equipment SET quantity = 180,   last_replenishment = '1942-09-20' WHERE id = 21; -- unit 13 (med co, form 1942-09-01)
UPDATE public.equipment SET quantity = 220,   last_replenishment = '1941-12-03' WHERE id = 24; -- unit 12 (bde, form 1941-10-10)

-- New equipment for anti-degeneracy:
--   - sniper rifle/ammo for unit 4 (fixes ea 6)
--   - radio gear for unit 8 (fixes ea 9)
--   - ammo/saddle for unit 9 (fixes ea 10)
--   - radio/tank ammo for unit 3 (fixes ea 12)
--   - medkits/flight gear for unit 5 (fixes ea 13)
--   - extra Kursk supplies for 1.5 (M1-27)
--   - second Stalingrad 'артиллерия' (fractional per_soldier) + Moscow 'артиллерия' (1.9 / M1-35)
--   - multiple 'боеприпасы' replenishments across 1941, 1942 (distinct dates), 1943 (1.14 / M1-14)
--   - equipment quantities in [mean + 1.0*stddev, mean + 1.5*stddev] range (2.7 / M2-34)
INSERT INTO public.equipment (id, unit_id, equipment_type, item_name, quantity, last_replenishment)
VALUES
    (25, 4,  'оружие',       'Снайперская винтовка СВТ-40', 85,    '1943-04-05'),
    (26, 8,  'связь',        'Радиостанция РБМ-5',          22,    '1943-05-18'),
    (27, 9,  'оружие',       'Пистолет-пулемёт ППШ-41',     140,   '1943-01-10'),
    (28, 3,  'связь',        'Танковая радиостанция 9-Р',   45,    '1943-02-12'),
    (29, 5,  'медицина',     'Аптечки бортовые',            190,   '1942-09-12'),
    -- Extra Kursk supplies (units 3, 5, 20, 23, 29) for Task 1.5
    (30, 23, 'инженерное',   'Миноискатель ВИМ-203',        64,    '1943-06-02'),
    (31, 29, 'боеприпасы',   'Патроны 7.62 мм',             18000, '1943-05-14'),
    (32, 3,  'боеприпасы',   'Снаряды 76 мм',               4200,  '1943-07-01'),
    (33, 20, 'медицина',     'Индивидуальный пакет ППИ-1',  310,   '1943-06-15'),
    -- Second Stalingrad 'артиллерия' + Moscow 'артиллерия' (outside Stalingrad) for Task 1.9
    (34, 26, 'артиллерия',   '45-мм противотанковая пушка', 16,    '1942-07-18'),
    (35, 1,  'артиллерия',   '122-мм гаубица М-30',         12,    '1941-09-12'),
    -- Multiple 'боеприпасы' replenishments for Task 1.14 (1941, 1942, 1943)
    (36, 1,  'боеприпасы',   'Патроны 7.62 мм (доп.)',      42000, '1942-05-28'),
    (37, 2,  'боеприпасы',   'Снаряды 76 мм',               15000, '1942-10-14'),
    (38, 12, 'боеприпасы',   'Патроны 7.62 мм',             22000, '1941-11-05'),
    (39, 13, 'боеприпасы',   'Патроны 7.62 мм (повтор.)',   3500,  '1942-11-09'),
    (40, 21, 'боеприпасы',   'Реактивные снаряды М-13',     6000,  '1943-01-20'),
    -- Weapon for 1941-1944 consecutive issue series (Task 2.9)
    (41, 12, 'оружие',       'Винтовка СВТ-40',             320,   '1941-10-18'),
    (42, 7,  'оружие',       'Пистолет-пулемёт ППШ-41',     480,   '1942-04-02'),
    -- Additional ammo item calibrated to fall near 1.2 sigma (above mean+1.0*sd, below mean+1.5*sd) for Task 2.7
    (43, 2,  'боеприпасы',   'Мины 82 мм',                  26000, '1942-12-03')
ON CONFLICT (id) DO NOTHING;

-- Fix existing equipment_assignment anomalies (ea 6, 9, 10, 12, 13) so 100% satisfy:
--   e.unit_id = ms.unit_id, ea.quantity <= e.quantity, ea.issue_date BETWEEN ms.start_date AND COALESCE(ms.end_date, '9999-12-31')
UPDATE public.equipment_assignment SET soldier_id = 1,  equipment_id = 1,  issue_date = '1942-03-02', quantity = 1   WHERE id = 1;
UPDATE public.equipment_assignment SET soldier_id = 1,  equipment_id = 2,  issue_date = '1942-03-02', quantity = 120 WHERE id = 2;
UPDATE public.equipment_assignment SET soldier_id = 2,  equipment_id = 3,  issue_date = '1943-01-12', quantity = 5   WHERE id = 3;
UPDATE public.equipment_assignment SET soldier_id = 4,  equipment_id = 5,  issue_date = '1943-07-10', quantity = 1   WHERE id = 4;
UPDATE public.equipment_assignment SET soldier_id = 7,  equipment_id = 4,  issue_date = '1942-11-15', quantity = 1   WHERE id = 5;
UPDATE public.equipment_assignment SET soldier_id = 8,  equipment_id = 25, issue_date = '1943-04-10', quantity = 1   WHERE id = 6;  -- sniper gets SVT-40 in unit 4
UPDATE public.equipment_assignment SET soldier_id = 6,  equipment_id = 7,  issue_date = '1943-05-05', quantity = 1   WHERE id = 7;
UPDATE public.equipment_assignment SET soldier_id = 9,  equipment_id = 9,  issue_date = '1943-08-15', quantity = 1   WHERE id = 8;
UPDATE public.equipment_assignment SET soldier_id = 10, equipment_id = 26, issue_date = '1943-07-10', quantity = 1   WHERE id = 9;  -- radio op gets RBM-5 in unit 8
UPDATE public.equipment_assignment SET soldier_id = 11, equipment_id = 27, issue_date = '1944-09-10', quantity = 1   WHERE id = 10; -- soldier 11 gets PPSh in unit 9 during service
UPDATE public.equipment_assignment SET soldier_id = 12, equipment_id = 12, issue_date = '1944-03-01', quantity = 1   WHERE id = 11;
UPDATE public.equipment_assignment SET soldier_id = 13, equipment_id = 28, issue_date = '1943-02-15', quantity = 1   WHERE id = 12; -- unit 3 soldier gets unit 3 radio
UPDATE public.equipment_assignment SET soldier_id = 15, equipment_id = 29, issue_date = '1942-09-15', quantity = 3   WHERE id = 13; -- unit 5 soldier gets unit 5 medkits

-- Additional equipment_assignment rows for:
--   - Task 1.10 (M1-40): >= 2 issues on '1943-01-12' + boundary issues on '1943-01-11' and '1943-01-13'
--   - Task 2.9 (M2-38): 'оружие' issued 4 consecutive years (1941, 1942, 1943, 1944) and 'медицина' with gap (1942, 1944)
INSERT INTO public.equipment_assignment (id, soldier_id, equipment_id, issue_date, quantity)
VALUES
    -- 1943-01-11, 1943-01-12 (2nd issue on target date!), 1943-01-13
    (14, 7,  3,  '1943-01-11', 2),  -- unit 2
    (15, 7,  14, '1943-01-12', 4),  -- unit 2 (2nd soldier on 1943-01-12!)
    (16, 2,  14, '1943-01-13', 3),  -- unit 2
    -- 4 consecutive years for 'оружие' (1941, 1942, 1943, 1944):
    (17, 14, 41, '1941-10-25', 1),  -- unit 12 (1941)
    -- (1942 already has ea 1: soldier 1, equipment 1, 1942-03-02)
    (18, 59, 42, '1943-06-15', 1),  -- unit 7 (1943)
    -- (1944 already has ea 10: soldier 11, equipment 27, 1944-09-10)
    -- Gap year for 'медицина' (1942, 1943, 1944 already covered; add 'инженерное' gap 1943 -> 1945? Use 'связь' 1943 & 1945!)
    (19, 10, 26, '1945-01-20', 1),  -- unit 8, 'связь' in 1945 (gap in 1944: 1943 & 1945)
    -- Also keep 'боеприпасы' in 1942 & 1943
    (20, 68, 40, '1943-02-01', 12)  -- unit 21, 'боеприпасы' in 1943
ON CONFLICT (id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 11. RESET SEQUENCE & ENSURE sql_runner GRANTS
-- ----------------------------------------------------------------------------

SELECT setval('public.military_service_id_seq', COALESCE((SELECT MAX(id) FROM public.military_service), 0) + 1, false);
GRANT SELECT ON ALL TABLES IN SCHEMA public TO sql_runner;
GRANT USAGE, SELECT, UPDATE ON SEQUENCE public.military_service_id_seq TO sql_runner;
