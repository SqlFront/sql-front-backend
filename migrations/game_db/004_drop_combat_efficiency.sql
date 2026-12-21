ALTER TABLE public.military_unit
    DROP COLUMN IF EXISTS location,
    DROP COLUMN IF EXISTS combat_efficiency;
