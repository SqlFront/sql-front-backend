-- Migration for Mission 5 (PL/pgSQL)

-- 1. Apply to game_db:
\c game_db
CREATE TABLE IF NOT EXISTS public.equipment_audit (
    id SERIAL PRIMARY KEY,
    item_name character varying NOT NULL,
    added_at date DEFAULT CURRENT_DATE
);

GRANT CREATE, USAGE ON SCHEMA public TO sql_runner;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO sql_runner;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO sql_runner;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO sql_runner;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO sql_runner;
