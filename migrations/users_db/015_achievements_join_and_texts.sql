UPDATE public.achievements
SET description = 'Решить 15 задач, используя JOIN',
    tag = NULL,
    required_count = 15,
    rule_type = 'solved_query',
    rule_params = '{"pattern": "join"}'
WHERE achievement_id = 11;

UPDATE public.achievements
SET historical_info = 'Почётное звание «Ворошиловский стрелок» с нагрудным знаком Осоавиахим учредил 29 декабря 1932 года.'
WHERE achievement_id = 14;
