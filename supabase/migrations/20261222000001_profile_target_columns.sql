-- Migration: Add optional target, clinical note, and reminder columns to public.user_profiles
-- Non-destructive: uses ADD COLUMN IF NOT EXISTS with safe nullable/default values.
-- Review before applying in Supabase Dashboard -> SQL Editor.

BEGIN;

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS meal_reminders boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS protein_target_g integer,
  ADD COLUMN IF NOT EXISTS carbs_target_g integer,
  ADD COLUMN IF NOT EXISTS fats_target_g integer,
  ADD COLUMN IF NOT EXISTS clinical_note text,
  ADD COLUMN IF NOT EXISTS scanner_meal_gate boolean NOT NULL DEFAULT false;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'user_profiles_protein_target_g_check'
      AND conrelid = 'public.user_profiles'::regclass
  ) THEN
    ALTER TABLE public.user_profiles
      ADD CONSTRAINT user_profiles_protein_target_g_check
      CHECK (protein_target_g IS NULL OR protein_target_g >= 0);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'user_profiles_carbs_target_g_check'
      AND conrelid = 'public.user_profiles'::regclass
  ) THEN
    ALTER TABLE public.user_profiles
      ADD CONSTRAINT user_profiles_carbs_target_g_check
      CHECK (carbs_target_g IS NULL OR carbs_target_g >= 0);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'user_profiles_fats_target_g_check'
      AND conrelid = 'public.user_profiles'::regclass
  ) THEN
    ALTER TABLE public.user_profiles
      ADD CONSTRAINT user_profiles_fats_target_g_check
      CHECK (fats_target_g IS NULL OR fats_target_g >= 0);
  END IF;
END $$;

COMMIT;
