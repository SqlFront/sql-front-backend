-- Migration 002 for quest_db: QA hygiene for quest "Надежда" (hope)
-- Covers Q-02, Q-07, Q-08, Q-17, Q-18, Q-19.
-- Touches ONLY public.map, public.is_sensitive, and public.critical_objects.
-- Does NOT modify chapter_5_* tables or revoke permissions granted by migration 001.

-- Q-18: Reclassify directly occupied facilities from 'civilian' to 'military'
UPDATE public.map
SET status = 'military'
WHERE id IN (30, 66, 68, 69, 70, 76, 96, 98);

-- Clarify descriptions for Q-18 reclassified military objects and retained civilian enterprises
UPDATE public.critical_objects SET description = 'Университет: используется под военный госпиталь.' WHERE id = 68;
UPDATE public.critical_objects SET description = 'Санаторий: переоборудован под военный госпиталь.' WHERE id = 69;
UPDATE public.critical_objects SET description = 'Теннисный корт: используется как военный склад.' WHERE id = 98;
UPDATE public.critical_objects SET description = 'Фабрика текстиля: гражданское предприятие, часть продукции реквизируется для нужд оккупационной администрации.' WHERE id = 35;
UPDATE public.critical_objects SET description = 'Завод по переработке: гражданское предприятие, часть продукции реквизируется для нужд оккупационной администрации.' WHERE id = 36;
UPDATE public.critical_objects SET description = 'Мясокомбинат: гражданское предприятие, часть продукции реквизируется для нужд оккупационной администрации.' WHERE id = 86;

-- Q-07: Replace anachronisms (1942-1944 setting) in public.map and public.critical_objects
UPDATE public.map SET name = 'Батарея реактивных миномётов', description = 'реактивная артиллерия' WHERE id = 44;
UPDATE public.critical_objects SET description = 'Батарея реактивных миномётов: замаскированные позиции, охрана расчёта.' WHERE id = 44;

UPDATE public.map SET name = 'Секретный склад спецвооружения', description = 'спецбоеприпасы' WHERE id = 45;
UPDATE public.critical_objects SET description = 'Секретный склад спецвооружения: секретный объект, круглосуточная охрана.' WHERE id = 45;

UPDATE public.map SET name = 'Универмаг' WHERE id = 67;
UPDATE public.critical_objects SET description = 'Универмаг: гражданский объект, частично работает.' WHERE id = 67;

UPDATE public.map SET name = 'Комсомольский сквер' WHERE id = 74;
UPDATE public.critical_objects SET description = 'Комсомольский сквер: гражданский объект.' WHERE id = 74;

UPDATE public.map SET name = 'Гастроном' WHERE id = 90;
UPDATE public.critical_objects SET description = 'Гастроном: работает с ограниченным ассортиментом.' WHERE id = 90;

UPDATE public.map SET name = 'Городской стадион' WHERE id = 99;
UPDATE public.critical_objects SET description = 'Городской стадион: закрыт.' WHERE id = 99;

-- Q-08: Synchronize critical_objects.id = 3 with map.id = 3 ('Арсенал №1')
UPDATE public.critical_objects
SET description = 'Арсенал №1: усиленная охрана, бетонные стены, прожекторы и смена караула каждые 8 ч.'
WHERE id = 3;

-- Q-17: Replace Latin letter suffixes with numeric Russian indices (no homoglyphs)
UPDATE public.map SET name = 'Жилые кварталы №1' WHERE id = 31;
UPDATE public.critical_objects SET description = 'Жилые кварталы №1: гражданский сектор.' WHERE id = 31;

UPDATE public.map SET name = 'Жилые кварталы №2' WHERE id = 32;
UPDATE public.critical_objects SET description = 'Жилые кварталы №2: гражданский сектор.' WHERE id = 32;

UPDATE public.map SET name = 'Жилые кварталы №3' WHERE id = 33;
UPDATE public.critical_objects SET description = 'Жилые кварталы №3: гражданский сектор.' WHERE id = 33;

UPDATE public.map SET name = 'Склад боеприпасов №2' WHERE id = 77;
UPDATE public.critical_objects SET description = 'Склад боеприпасов №2: охрана, используется для артиллерии.' WHERE id = 77;

UPDATE public.map SET name = 'Жилые кварталы №4' WHERE id = 81;
UPDATE public.critical_objects SET description = 'Жилые кварталы №4: гражданский сектор.' WHERE id = 81;

UPDATE public.map SET name = 'Жилые кварталы №5' WHERE id = 82;
UPDATE public.critical_objects SET description = 'Жилые кварталы №5: гражданский сектор.' WHERE id = 82;

UPDATE public.map SET name = 'Жилые кварталы №6' WHERE id = 83;
UPDATE public.critical_objects SET description = 'Жилые кварталы №6: гражданский сектор.' WHERE id = 83;

-- Q-17: Differentiate near-duplicate object names/descriptions
UPDATE public.map SET name = 'Товарная ж/д станция', description = 'грузовые пути' WHERE id = 15;
UPDATE public.critical_objects SET description = 'Товарная ж/д станция: патрулирование, проверка всех грузов.' WHERE id = 15;

UPDATE public.map SET name = 'База ГСМ бронетехники', description = 'топливо для техники' WHERE id = 57;
UPDATE public.critical_objects SET description = 'База ГСМ бронетехники: охраняется, запасы для бронетехники.' WHERE id = 57;

UPDATE public.map SET name = 'Узел шифрованной связи', description = 'шифрованная связь' WHERE id = 59;
UPDATE public.critical_objects SET description = 'Узел шифрованной связи: охрана, шифрование сообщений.' WHERE id = 59;

-- Q-17: Resolve duplicate coordinates (id = 79 vs id = 17) and shift grid from Tula (54/37) to occupied sector (53/30)
UPDATE public.map
SET coordinates = '53.193 N 30.573 E'
WHERE id = 79 AND coordinates IN ('54.190 N 37.570 E', '53.190 N 30.570 E');

UPDATE public.map
SET coordinates = regexp_replace(coordinates, '^54\.([0-9]{3}) N 37\.([0-9]{3}) E$', '53.\1 N 30.\2 E')
WHERE coordinates ~ '^54\.[0-9]{3} N 37\.[0-9]{3} E$';

-- Q-02: Eliminate top-5 boundary tie at importance = 46
UPDATE public.is_sensitive SET importance = 48 WHERE id = 3;
UPDATE public.is_sensitive SET importance = 47 WHERE id = 4;
UPDATE public.is_sensitive SET importance = 46 WHERE id = 27;

UPDATE public.is_sensitive SET importance = 45 WHERE id IN (29, 34, 40);
UPDATE public.is_sensitive SET importance = 44 WHERE id IN (38, 39);
UPDATE public.is_sensitive SET importance = 43 WHERE id IN (41, 42);
UPDATE public.is_sensitive SET importance = 42 WHERE id IN (44, 45);
UPDATE public.is_sensitive SET importance = 41 WHERE id = 54;

-- Reclassified military object 30 gets military-range importance (< 46)
UPDATE public.is_sensitive SET importance = 22 WHERE id = 30;

-- Q-19: Populate missing 35 rows (id 66..100) idempotently (table has no PK/UNIQUE constraint on id)
INSERT INTO public.is_sensitive (id, importance)
SELECT v.id, v.importance
FROM (VALUES
    (66, 30),
    (67, 4),
    (68, 28),
    (69, 26),
    (70, 18),
    (71, 12),
    (72, 2),
    (73, 8),
    (74, 1),
    (75, 2),
    (76, 34),
    (77, 38),
    (78, 32),
    (79, 36),
    (80, 6),
    (81, 1),
    (82, 1),
    (83, 1),
    (84, 5),
    (85, 6),
    (86, 9),
    (87, 3),
    (88, 4),
    (89, 7),
    (90, 4),
    (91, 5),
    (92, 1),
    (93, 1),
    (94, 8),
    (95, 5),
    (96, 16),
    (97, 1),
    (98, 20),
    (99, 1),
    (100, 6)
) AS v(id, importance)
WHERE NOT EXISTS (
    SELECT 1 FROM public.is_sensitive s WHERE s.id = v.id
);

COMMENT ON TABLE public.is_sensitive IS 'Категория важности объектов карты (1–50), связь по id = map.id';
