DELETE FROM public.users_achievements AS duplicate
USING public.users_achievements AS kept
WHERE duplicate.user_id = kept.user_id
  AND duplicate.achievement_id = kept.achievement_id
  AND (
      duplicate.level < kept.level
      OR (duplicate.level = kept.level AND duplicate.ctid < kept.ctid)
  );

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conrelid = 'public.users_achievements'::regclass
          AND contype = 'p'
    ) THEN
        ALTER TABLE public.users_achievements ADD PRIMARY KEY (user_id, achievement_id);
    END IF;
END
$$;

UPDATE public.achievements
SET rule_params = rule_params || '{"fallback_tag": "join"}'::jsonb
WHERE achievement_id = 11;

ALTER TABLE public.achievements DROP COLUMN IF EXISTS icon;
