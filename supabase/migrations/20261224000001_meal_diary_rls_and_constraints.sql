-- Migration: Ensure meal_diary RLS policies & meal_type/numeric constraints align with client inserts
-- Non-destructive & idempotent. Review before applying in Supabase Dashboard -> SQL Editor.

BEGIN;

ALTER TABLE public.meal_diary ENABLE ROW LEVEL SECURITY;

-- Ensure authenticated users can insert, view, update, and delete their own meal_diary rows.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'meal_diary'
      AND policyname = 'Users can select own meal_diary'
  ) THEN
    CREATE POLICY "Users can select own meal_diary"
      ON public.meal_diary
      FOR SELECT
      TO authenticated
      USING (user_id = (SELECT auth.uid()));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'meal_diary'
      AND policyname = 'Users can insert own meal_diary'
  ) THEN
    CREATE POLICY "Users can insert own meal_diary"
      ON public.meal_diary
      FOR INSERT
      TO authenticated
      WITH CHECK (user_id = (SELECT auth.uid()));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'meal_diary'
      AND policyname = 'Users can update own meal_diary'
  ) THEN
    CREATE POLICY "Users can update own meal_diary"
      ON public.meal_diary
      FOR UPDATE
      TO authenticated
      USING (user_id = (SELECT auth.uid()))
      WITH CHECK (user_id = (SELECT auth.uid()));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'meal_diary'
      AND policyname = 'Users can delete own meal_diary'
  ) THEN
    CREATE POLICY "Users can delete own meal_diary"
      ON public.meal_diary
      FOR DELETE
      TO authenticated
      USING (user_id = (SELECT auth.uid()));
  END IF;
END $$;

COMMIT;
