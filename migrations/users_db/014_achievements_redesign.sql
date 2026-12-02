ALTER TABLE public.achievements
    ADD COLUMN IF NOT EXISTS rule_type character varying,
    ADD COLUMN IF NOT EXISTS rule_params jsonb NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS tiers jsonb,
    ADD COLUMN IF NOT EXISTS hint character varying,
    ADD COLUMN IF NOT EXISTS is_secret boolean NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS is_hidden boolean NOT NULL DEFAULT false;

ALTER TABLE public.achievements ALTER COLUMN historical_info DROP NOT NULL;

ALTER TABLE public.users_achievements
    ADD COLUMN IF NOT EXISTS awarded_at timestamp without time zone,
    ADD COLUMN IF NOT EXISTS level integer NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS level_dates jsonb NOT NULL DEFAULT '{}'::jsonb;

UPDATE public.tasks
SET tags = array_remove(tags, 'window')
WHERE mission_id = 0 AND task_id = 15;

UPDATE public.tasks
SET tags = array_append(tags, 'stalingrad')
WHERE mission_id = 1 AND task_id = 23
  AND NOT ('stalingrad' = ANY(COALESCE(tags, '{}')));

UPDATE public.tasks
SET tags = array_append(tags, 'efficiency')
WHERE (mission_id, task_id) IN ((0, 19), (0, 21), (0, 22), (1, 4), (1, 24), (2, 2), (2, 4), (2, 10), (2, 12))
  AND NOT ('efficiency' = ANY(COALESCE(tags, '{}')));

UPDATE public.tasks
SET tags = array_append(tags, 'join')
WHERE (mission_id, task_id) IN ((0, 5), (1, 4), (1, 13), (1, 15), (1, 22), (2, 6), (2, 10))
  AND NOT ('join' = ANY(COALESCE(tags, '{}')));

INSERT INTO public.achievements
    (achievement_id, category_name, icon, name, description, historical_info, tag, required_count,
     rule_type, rule_params, tiers, hint, is_secret, is_hidden)
VALUES
    (1, 'Путь по курсу', '', 'Боевое крещение', 'Решить первую задачу',
     '22 июня 1941 года одними из первых удар приняли защитники Брестской крепости: пограничники, бойцы стрелковых частей и войск НКВД. Оборона крепости продолжалась до 20-х чисел июля.',
     NULL, 1, 'solved_count', '{}', NULL, NULL, false, false),
    (2, 'Путь по курсу', '', 'Стратег-новичок', 'Решить 10 лёгких задач',
     NULL, 'easy', 10, 'solved_tag', '{"tag": "easy"}', NULL, NULL, false, false),
    (3, 'Путь по курсу', '', 'Опытный командир', 'Решить 20 задач средней сложности',
     NULL, 'medium', 20, 'solved_tag', '{"tag": "medium"}', NULL, NULL, false, false),
    (4, 'Путь по курсу', '', 'Ветеран SQL-фронта', 'Решить 10 сложных задач',
     NULL, 'hard', 10, 'solved_tag', '{"tag": "hard"}', NULL, NULL, false, false),
    (5, 'Мастерство', '', 'Мастер оконных функций', 'Решить 5 задач на оконные функции',
     NULL, 'window', 5, 'solved_tag', '{"tag": "window"}', NULL, NULL, false, false),
    (6, 'Мастерство', '', 'Мастер CTE', 'Решить 3 задачи с WITH (CTE)',
     NULL, 'cte', 3, 'solved_tag', '{"tag": "cte"}', NULL, NULL, false, false),
    (7, 'История', '', 'Защитник Сталинграда', 'Решить все 5 задач про Сталинград',
     'Символом обороны Сталинграда стал Дом Павлова на площади 9 Января. 27 сентября 1942 года разведгруппа во главе с сержантом Яковом Павловым выбила противника из четырёхэтажного дома и заняла в нём оборону. Дом удерживали 58 дней.',
     'stalingrad', 5, 'solved_tag', '{"tag": "stalingrad"}', NULL, NULL, false, false),
    (8, 'История', '', 'Блокадный хлеб', 'Решить 5 задач на снабжение',
     'В блокадном Ленинграде хлеб выдавали по карточкам. С 20 ноября по 25 декабря 1941 года рабочим полагалось 250 граммов в день, служащим, иждивенцам и детям — 125 граммов. С 25 декабря нормы начали повышать: помогла Дорога жизни.',
     'supply', 5, 'solved_tag', '{"tag": "supply"}', NULL, NULL, false, false),
    (9, 'История', '', 'Освободитель Берлина', 'Скрыта до появления новых миссий',
     NULL, 'final', 15, 'solved_tag', '{"tag": "final"}', NULL, NULL, false, true),
    (10, 'История', '', 'Стратег Победы', 'Решить 7 задач на анализ эффективности операций',
     'Г. К. Жуков с конца августа 1942 года был заместителем Верховного главнокомандующего. Войска Донского фронта под командованием К. К. Рокоссовского с 10 января по 2 февраля 1943 года завершили разгром окружённой под Сталинградом группировки.',
     'efficiency', 7, 'solved_tag', '{"tag": "efficiency"}', NULL, NULL, false, false),
    (11, 'Мастерство', '', 'Связист', 'Решить 5 задач на JOIN',
     NULL, 'join', 5, 'solved_tag', '{"tag": "join"}', NULL, NULL, false, false),
    (12, 'Мастерство', '', 'КПП', 'Решить задачи, в которых база сама не пускает неверные данные: 3.4, 3.8, 3.12 и 5.5',
     NULL, NULL, 4, 'solved_tasks', '{"tasks": [[3, 4], [3, 8], [3, 12], [5, 5]]}', NULL, NULL, false, false),
    (13, 'Мастерство', '', 'Своим умом', 'Решайте задачи без покупки подсказок. Чем больше, тем выше степень',
     NULL, NULL, NULL, 'no_clue', '{}', '[20, 40, 70]', NULL, false, false),
    (14, 'Мастерство', '', 'Меткий расчёт', 'Решайте задачи с первой попытки, кроме миссии 0. Чем больше, тем выше степень',
     'Почётное звание «Ворошиловский стрелок» с нагрудным знаком Осоавиахим учредил 29 декабря 1932 года. Звание присваивали двух степеней.',
     NULL, NULL, 'first_try', '{"exclude_missions": [0]}', '[10, 25, 45]', NULL, false, false),
    (15, 'Мастерство', '', 'Исследователь SQL', 'Открывайте ссылки на документацию в подсказках по теории. Чем больше, тем выше степень',
     NULL, NULL, NULL, 'event_keys', '{"event": "theory_doc_opened"}', '[5, 15, 40]', NULL, false, false),
    (16, 'История', '', 'Подполье', 'Решить все задачи миссий 3 и 4',
     'На оккупированной территории действовали подпольные группы: собирали сведения о противнике, укрывали людей на явочных квартирах и передавали разведданные через связных.',
     NULL, NULL, 'solved_missions', '{"missions": [3, 4]}', NULL, NULL, false, false),
    (17, 'История', '', 'Хранитель памяти', 'Открыть «Подробнее» во всех исторических справках',
     'Сведения о погибших и пропавших без вести защитниках Отечества собраны в открытых базах Минобороны. С 2015 года портал «Память народа» объединяет базы «Мемориал» и «Подвиг народа»: по ним можно узнать судьбу своих родственников.',
     NULL, 11, 'event_keys', '{"event": "history_source_opened"}', NULL, NULL, false, false),
    (18, 'Квест «Надежда»', '', 'Отряд «Надежда»', 'Пройти квест «Надежда» всеми тремя путями',
     'Для руководства партизанами 30 мая 1942 года создали Центральный штаб партизанского движения. В январе 1943 года партизан было больше 100 тысяч, ещё через год — около 200 тысяч.',
     NULL, 3, 'quest_scenes', '{"quest_id": "hope", "scenes": ["chapter_5_1_10_6", "chapter_5_1_20_end", "chapter_5_2_end"]}', NULL, NULL, false, false),
    (19, 'Засекречено', '', 'Знакомое лицо', 'Решить задачу 4.6 «Боец Гриша» и пройти квест «Надежда»',
     NULL, NULL, 1, 'task_and_quest', '{"task": [4, 6], "quest_id": "hope", "scenes": ["chapter_5_1_10_6", "chapter_5_1_20_end", "chapter_5_2_end"]}', NULL, 'Вам это лицо кажется знакомым…', true, false),
    (20, 'Засекречено', '', 'Ориентир для лётчиков', 'Пройти квест «Надежда»: завод уничтожен бомбардировкой',
     'Подпольщики в посёлке Сеща собирали сведения о немецком аэродроме, с которого бомбардировщики летали на Москву. Благодаря этим данным советская авиация смогла нанести по нему успешный удар.',
     NULL, 1, 'quest_scenes', '{"quest_id": "hope", "scenes": ["chapter_5_1_10_6"]}', NULL, 'Иногда помощь приходит с неба…', true, false),
    (21, 'Засекречено', '', 'Подрывник', 'Пройти квест «Надежда»: завод подорван своими силами',
     'В ночь на 30 июля 1943 года на станции Осиповичи партизаны провели одну из крупнейших диверсий войны.',
     NULL, 1, 'quest_scenes', '{"quest_id": "hope", "scenes": ["chapter_5_1_20_end"]}', NULL, 'Отряд справится и сам…', true, false),
    (22, 'Засекречено', '', 'Рельсовая война', 'Пройти квест «Надежда»: поезд с танками уничтожен на мосту',
     'Операция советских партизан, начавшаяся в ночь на 3 августа 1943 года. Её план разработал Центральный штаб партизанского движения, чтобы помочь Красной армии в Курской битве: партизаны массово подрывали рельсы в тылу врага до середины сентября.',
     NULL, 1, 'quest_scenes', '{"quest_id": "hope", "scenes": ["chapter_5_2_end"]}', NULL, 'Не все дороги ведут к заводу…', true, false),
    (23, 'Засекречено', '', 'Упорство', 'Решить задачу, на которой до этого ошибся 7 раз',
     NULL, NULL, 1, 'persistence', '{"failures": 7}', NULL, 'Не сдавайтесь…', true, false)
ON CONFLICT (achievement_id) DO UPDATE SET
    category_name = EXCLUDED.category_name,
    icon = EXCLUDED.icon,
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    historical_info = EXCLUDED.historical_info,
    tag = EXCLUDED.tag,
    required_count = EXCLUDED.required_count,
    rule_type = EXCLUDED.rule_type,
    rule_params = EXCLUDED.rule_params,
    tiers = EXCLUDED.tiers,
    hint = EXCLUDED.hint,
    is_secret = EXCLUDED.is_secret,
    is_hidden = EXCLUDED.is_hidden;

DO $$
BEGIN
    IF to_regclass('public.achievements_achievement_id_seq') IS NOT NULL THEN
        PERFORM setval('public.achievements_achievement_id_seq', (SELECT MAX(achievement_id) FROM public.achievements));
    END IF;
END $$;
