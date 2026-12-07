DO $$
DECLARE
    existing_primary_key name;
BEGIN
    SELECT conname INTO existing_primary_key
    FROM pg_constraint
    WHERE conrelid = 'public.user_events'::regclass
      AND contype = 'p';

    IF EXISTS (
        SELECT 1
        FROM pg_constraint AS pk
        JOIN pg_attribute AS col
          ON col.attrelid = pk.conrelid AND col.attnum = ANY(pk.conkey)
        WHERE pk.conrelid = 'public.user_events'::regclass
          AND pk.contype = 'p'
          AND col.attname = 'task_id'
    ) THEN
        EXECUTE format('ALTER TABLE public.user_events DROP CONSTRAINT %I', existing_primary_key);
        ALTER TABLE public.user_events ADD UNIQUE (user_id, task_id, "timestamp");
        existing_primary_key := NULL;
    END IF;

    IF existing_primary_key IS NULL THEN
        ALTER TABLE public.user_events ADD PRIMARY KEY (id, "timestamp");
    END IF;
END
$$;

ALTER TABLE public.user_events ALTER COLUMN task_id DROP NOT NULL;
