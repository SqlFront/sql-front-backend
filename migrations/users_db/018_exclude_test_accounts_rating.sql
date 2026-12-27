-- Migration: 018_exclude_test_accounts_rating.sql
-- Feature: gamification / security-hygiene (SEC5)
-- Description: Add is_test_account flag to users and backfill obvious test accounts

ALTER TABLE public.users
ADD COLUMN IF NOT EXISTS is_test_account BOOLEAN NOT NULL DEFAULT FALSE;

CREATE INDEX IF NOT EXISTS idx_users_rating_active
ON public.users (total_score DESC)
WHERE is_test_account = FALSE;

UPDATE public.users
SET is_test_account = TRUE
WHERE is_test_account = FALSE
  AND (
    LOWER(login) ~ '^(test|qa|audit|demo)([_-]|$)'
    OR LOWER(COALESCE("group", '')) ~ '(тест|test)'
  );
