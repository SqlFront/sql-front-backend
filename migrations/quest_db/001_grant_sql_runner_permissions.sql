-- Migration 001 for quest_db: Grant SELECT and UPDATE privileges to sql_runner
-- Fixes InsufficientPrivilegeError: permission denied for table decision (and decision_factory, items, track_segments)
-- on existing persistent volumes where init-scripts/00-init-databases.sh does not re-run.

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'sql_runner') THEN
        EXECUTE 'GRANT CONNECT ON DATABASE quest_db TO sql_runner';
        EXECUTE 'GRANT USAGE ON SCHEMA public TO sql_runner';
        EXECUTE 'GRANT SELECT, UPDATE ON ALL TABLES IN SCHEMA public TO sql_runner';
        EXECUTE 'GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO sql_runner';
        EXECUTE 'ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, UPDATE ON TABLES TO sql_runner';
        EXECUTE 'ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO sql_runner';
    END IF;
END $$;
