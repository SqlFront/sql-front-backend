-- ============================================================================
-- Migration: 005_hidden_test_schema.sql
-- Database: game_db
-- Change: change-qa-dml-checker-and-anti-cheat (Phase B)
-- Description:
--   Create isolated read-only schema `game_hidden` cloning the 11 game_db data
--   tables after 004_qa_data_hygiene.sql, copying baseline rows, and inserting
--   synthetic boundary/anti-literal rows (IDs >= 10001) to defeat hardcoded
--   literal answers and catch off-by-one boundary bugs (M0-48, M0-21, etc.).
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS game_hidden;

-- 1. Clone all 11 data tables (structure, defaults, CHECK/UNIQUE/PK constraints, indexes)
CREATE TABLE IF NOT EXISTS game_hidden.military_unit (LIKE public.military_unit INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.soldier (LIKE public.soldier INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.military_service (LIKE public.military_service INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.medal (LIKE public.medal INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.soldier_medal (LIKE public.soldier_medal INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.equipment (LIKE public.equipment INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.equipment_assignment (LIKE public.equipment_assignment INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.battle (LIKE public.battle INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.battle_military_unit (LIKE public.battle_military_unit INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.enemy_unit (LIKE public.enemy_unit INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);
CREATE TABLE IF NOT EXISTS game_hidden.battle_enemy_unit (LIKE public.battle_enemy_unit INCLUDING DEFAULTS INCLUDING CONSTRAINTS INCLUDING INDEXES);

-- 2. Recreate internal foreign keys inside game_hidden idempotently
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_ms_soldier_fkey') THEN
        ALTER TABLE game_hidden.military_service ADD CONSTRAINT gh_ms_soldier_fkey FOREIGN KEY (soldier_id) REFERENCES game_hidden.soldier(id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_ms_unit_fkey') THEN
        ALTER TABLE game_hidden.military_service ADD CONSTRAINT gh_ms_unit_fkey FOREIGN KEY (unit_id) REFERENCES game_hidden.military_unit(id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_sm_soldier_fkey') THEN
        ALTER TABLE game_hidden.soldier_medal ADD CONSTRAINT gh_sm_soldier_fkey FOREIGN KEY (soldier_id) REFERENCES game_hidden.soldier(id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_sm_medal_fkey') THEN
        ALTER TABLE game_hidden.soldier_medal ADD CONSTRAINT gh_sm_medal_fkey FOREIGN KEY (medal_id) REFERENCES game_hidden.medal(id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_eq_unit_fkey') THEN
        ALTER TABLE game_hidden.equipment ADD CONSTRAINT gh_eq_unit_fkey FOREIGN KEY (unit_id) REFERENCES game_hidden.military_unit(id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_ea_soldier_fkey') THEN
        ALTER TABLE game_hidden.equipment_assignment ADD CONSTRAINT gh_ea_soldier_fkey FOREIGN KEY (soldier_id) REFERENCES game_hidden.soldier(id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_ea_equipment_fkey') THEN
        ALTER TABLE game_hidden.equipment_assignment ADD CONSTRAINT gh_ea_equipment_fkey FOREIGN KEY (equipment_id) REFERENCES game_hidden.equipment(id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_bmu_battle_fkey') THEN
        ALTER TABLE game_hidden.battle_military_unit ADD CONSTRAINT gh_bmu_battle_fkey FOREIGN KEY (battle_id) REFERENCES game_hidden.battle(id) ON DELETE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_bmu_unit_fkey') THEN
        ALTER TABLE game_hidden.battle_military_unit ADD CONSTRAINT gh_bmu_unit_fkey FOREIGN KEY (unit_id) REFERENCES game_hidden.military_unit(id) ON DELETE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_beu_battle_fkey') THEN
        ALTER TABLE game_hidden.battle_enemy_unit ADD CONSTRAINT gh_beu_battle_fkey FOREIGN KEY (battle_id) REFERENCES game_hidden.battle(id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'gh_beu_enemy_unit_fkey') THEN
        ALTER TABLE game_hidden.battle_enemy_unit ADD CONSTRAINT gh_beu_enemy_unit_fkey FOREIGN KEY (enemy_unit_id) REFERENCES game_hidden.enemy_unit(id);
    END IF;
END $$;

-- 3. Copy cleaned baseline rows from public (in FK-safe order)
INSERT INTO game_hidden.military_unit SELECT * FROM public.military_unit ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.soldier SELECT * FROM public.soldier ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.military_service SELECT * FROM public.military_service ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.medal SELECT * FROM public.medal ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.soldier_medal SELECT * FROM public.soldier_medal ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.equipment SELECT * FROM public.equipment ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.equipment_assignment SELECT * FROM public.equipment_assignment ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.battle SELECT * FROM public.battle ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.battle_military_unit SELECT * FROM public.battle_military_unit ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.enemy_unit SELECT * FROM public.enemy_unit ON CONFLICT DO NOTHING;
INSERT INTO game_hidden.battle_enemy_unit SELECT * FROM public.battle_enemy_unit ON CONFLICT DO NOTHING;

-- 4. Insert synthetic boundary & anti-literal rows (IDs >= 10001)
-- 4a. Boundary military_unit rows:
--   10001: combat_efficiency = 70.0 (M0-48 >=70 vs >70), earliest formation_date '1941-06-22' (0.16)
--   10002: combat_efficiency = 90.0 (M0-48 >=90 vs >90), tank unit in Stalingrad (0.30, 1.9)
--   10003: combat_efficiency IS NULL (1.24)
--   10004: 0 soldiers (empty unit boundary)
--   10005: 2 soldiers (<= 2 boundary for Task 0.3)
--   10006: 3 soldiers (> 2 boundary for Task 0.3)
--   10007: 500 soldiers (<= 500 boundary)
--   10008: 501 soldiers (> 500 boundary), latest formation_date '1945-04-01' (0.16)
INSERT INTO game_hidden.military_unit (id, unit_name, unit_type, location, formation_date, combat_efficiency)
VALUES
    (10001, 'Скрытая 70-я стрелковая дивизия',   'пехота',          'Курск',      '1941-06-22', 70.0),
    (10002, 'Скрытая 90-я танковая бригада',     'танковые войска', 'Сталинград', '1942-07-01', 90.0),
    (10003, 'Скрытый резервный батальон',        'резерв',          'Ленинград',  '1942-02-01', NULL),
    (10004, 'Скрытая пустая рота',               'пехота',          'Москва',     '1943-01-15', 74.5),
    (10005, 'Скрытый парный взвод (2 бойца)',    'разведка',        'Орёл',       '1942-05-01', 81.0),
    (10006, 'Скрытый тройной взвод (3 бойца)',   'пехота',          'Курск',      '1942-06-01', 83.0),
    (10007, 'Скрытый полк 500 бойцов',           'пехота',          'Сталинград', '1942-08-01', 86.0),
    (10008, 'Скрытый полк 501 боец',             'пехота',          'Берлин',     '1945-04-01', 88.0)
ON CONFLICT (id) DO NOTHING;

-- 4b. Targeted boundary soldiers (age <18, 18, 25, >25, new city, Ivanov, killed/wounded/missing)
INSERT INTO game_hidden.soldier (id, full_name, birth_year, gender, rank, branch, specialty, enlistment_city, status, enlistment_date)
VALUES
    (10001, 'Иванов Пётр Скрытый',        1925, 'мужской', 'рядовой',           'пехота',             'стрелок',   'Архангельск', 'жив',              '1942-05-10'), -- age 17 (<18)
    (10002, 'Соколова Нина Скрытая',      1924, 'женский', 'ефрейтор',          'разведка',           'разведчик', 'Архангельск', 'жив',              '1942-05-12'), -- age 18
    (10003, 'Громов Андрей Скрытый',      1917, 'мужской', 'сержант',           'пехота',             'стрелок',   'Молотов',     'жив',              '1942-06-05'), -- age 25
    (10004, 'Воронова Ольга Скрытая',     1910, 'женский', 'старшина',          'пехота',             'снайпер',   'Молотов',     'жив',              '1942-06-06'), -- age 32 (>25)
    (10005, 'Степанов Виктор Скрытый',    1920, 'мужской', 'лейтенант',         'пехота',             'стрелок',   'Москва',      'убит',             '1942-06-10'),
    (10006, 'Титов Николай Скрытый',      1919, 'мужской', 'сержант',           'пехота',             'стрелок',   'Курск',       'убит',             '1941-06-25'),
    (10007, 'Крылова Елена Скрытая',      1922, 'женский', 'старший сержант',   'танковые войска',    'радист',    'Сталинград',  'ранен',            '1942-07-05'),
    (10008, 'Морозов Олег Скрытый',       1921, 'мужской', 'рядовой',           'пехота',             'стрелок',   'Ленинград',   'пропал без вести', '1942-02-10'),
    (10009, 'Федотов Илья Скрытый',       1920, 'мужской', 'лейтенант',         'танковые войска',    'танкист',   'Сталинград',  'жив',              '1942-07-05'),
    (10010, 'Орлова Анна Скрытая',        1922, 'женский', 'младший сержант',   'медицинская служба', 'медсестра', 'Саратов',     'жив',              '1942-07-10')
ON CONFLICT (id) DO NOTHING;

-- Generate 500 soldiers for unit 10007 (IDs 10101..10600)
INSERT INTO game_hidden.soldier (id, full_name, birth_year, gender, rank, branch, specialty, enlistment_city, status, enlistment_date)
SELECT
    10100 + g,
    'Боец-500-' || g,
    1918 + (g % 8),
    CASE WHEN g % 5 = 0 THEN 'женский' ELSE 'мужской' END,
    'рядовой',
    'пехота',
    'стрелок',
    'Свердловск',
    CASE WHEN g % 20 = 0 THEN 'ранен' ELSE 'жив' END,
    DATE '1942-08-05'
FROM generate_series(1, 500) AS g
ON CONFLICT (id) DO NOTHING;

-- Generate 501 soldiers for unit 10008 (IDs 11001..11501)
INSERT INTO game_hidden.soldier (id, full_name, birth_year, gender, rank, branch, specialty, enlistment_city, status, enlistment_date)
SELECT
    11000 + g,
    'Боец-501-' || g,
    1919 + (g % 7),
    CASE WHEN g % 4 = 0 THEN 'женский' ELSE 'мужской' END,
    'рядовой',
    'пехота',
    'стрелок',
    'Челябинск',
    'жив',
    DATE '1945-04-02'
FROM generate_series(1, 501) AS g
ON CONFLICT (id) DO NOTHING;

-- 4c. military_service assignments in game_hidden
INSERT INTO game_hidden.military_service (id, soldier_id, unit_id, start_date, end_date)
VALUES
    -- Unit 10005: exactly 2 soldiers
    (10001, 10001, 10005, '1942-05-12', '1945-05-09'),
    (10002, 10002, 10005, '1942-05-14', '1944-11-01'),
    -- Unit 10006: exactly 3 soldiers
    (10003, 10003, 10006, '1942-06-10', '1945-05-09'),
    (10004, 10004, 10006, '1942-06-12', '1944-08-20'),
    (10005, 10005, 10006, '1942-06-15', '1942-09-12'), -- убит Sep 1942
    -- Unit 10001 (eff=70.0): 1 soldier (veteran > 1095 days)
    (10006, 10006, 10001, '1941-06-28', '1944-07-05'), -- убит Jul 1944 (> 1095 days)
    -- Unit 10002 (eff=90.0): 3 soldiers in Stalingrad tank unit
    (10007, 10007, 10002, '1942-07-08', '1943-12-20'), -- ранен Dec 1943
    (10009, 10009, 10002, '1942-07-08', '1945-05-09'),
    (10010, 10010, 10002, '1942-07-12', '1945-05-09'),
    -- Unit 10003 (eff=NULL): 1 soldier
    (10008, 10008, 10003, '1942-02-15', '1942-08-25')
ON CONFLICT (id) DO NOTHING;

-- Unit 10007: 500 soldiers
INSERT INTO game_hidden.military_service (id, soldier_id, unit_id, start_date, end_date)
SELECT 10100 + g, 10100 + g, 10007, DATE '1942-08-10', DATE '1945-05-09'
FROM generate_series(1, 500) AS g
ON CONFLICT (id) DO NOTHING;

-- Unit 10008: 501 soldiers
INSERT INTO game_hidden.military_service (id, soldier_id, unit_id, start_date, end_date)
SELECT 11000 + g, 11000 + g, 10008, DATE '1945-04-05', DATE '1945-05-09'
FROM generate_series(1, 501) AS g
ON CONFLICT (id) DO NOTHING;

-- 4d. Battles & enemy units
INSERT INTO game_hidden.battle (id, battle_name, start_date, end_date, location, result, importance_level, outcome)
VALUES
    (10001, 'Оборона скрытого рубежа',    '1942-08-01', '1942-09-10', 'Сталинград', 'временный отход',    'тактическая',    'поражение СССР'),
    (10002, 'Освобождение скрытого узла', '1944-03-01', '1944-03-20', 'Курск',      'успешное наступление','стратегическая', 'победа СССР')
ON CONFLICT (id) DO NOTHING;

INSERT INTO game_hidden.battle_military_unit (battle_id, unit_id)
VALUES
    (10001, 10002),
    (10001, 10003),
    (10001, 10006),
    (10002, 10001),
    (10002, 10005),
    (10002, 10007)
ON CONFLICT (battle_id, unit_id) DO NOTHING;

INSERT INTO game_hidden.enemy_unit (id, unit_name, unit_type, commander, location, formation_date, destruction_date)
VALUES
    (10001, 'Скрытая резервная дивизия', 'резервная', 'Ганс Шмидт', 'Рур',    '1942-01-01', NULL),
    (10002, 'Скрытый танковый корпус',   'танковая',  'Отто Мюллер','Курск',  '1942-04-01', '1945-05-08')
ON CONFLICT (id) DO NOTHING;

INSERT INTO game_hidden.battle_enemy_unit (battle_id, enemy_unit_id)
VALUES
    (10001, 10002),
    (10001, 9),
    (10002, 10002)
ON CONFLICT (battle_id, enemy_unit_id) DO NOTHING;

-- 4e. Equipment, assignments, and medals
INSERT INTO game_hidden.equipment (id, unit_id, equipment_type, item_name, quantity, last_replenishment)
VALUES
    (10001, 10002, 'артиллерия', '152-мм гаубица Д-1',        14,   '1942-10-05'),
    (10002, 10002, 'боеприпасы', 'Снаряды 152 мм',            4500, '1942-10-08'),
    (10003, 10002, 'боеприпасы', 'Снаряды 152 мм (резерв)',   2800, '1942-12-10'),
    (10004, 10001, 'танки',      'КВ-1С',                     35,   '1943-06-15'),
    (10005, 10002, 'медицина',   'Скрытые аптечки полевые',   120,  '1942-12-20')
ON CONFLICT (id) DO NOTHING;

INSERT INTO game_hidden.equipment_assignment (id, soldier_id, equipment_id, issue_date, quantity)
VALUES
    (10001, 10007, 10001, '1943-01-12', 1),
    (10002, 10007, 10002, '1942-10-20', 10),
    (10003, 10009, 10005, '1943-01-12', 2)
ON CONFLICT (id) DO NOTHING;

INSERT INTO game_hidden.soldier_medal (soldier_id, medal_id, award_date)
VALUES
    (10006, 2, '1943-01-15'),
    (10006, 3, '1942-05-09'),
    (10007, 6, '1943-02-10')
ON CONFLICT (soldier_id, medal_id) DO NOTHING;

-- 5. Restrict privileges strictly to read-only for sql_runner
REVOKE ALL ON SCHEMA game_hidden FROM PUBLIC;
GRANT USAGE ON SCHEMA game_hidden TO sql_runner;
GRANT SELECT ON ALL TABLES IN SCHEMA game_hidden TO sql_runner;
