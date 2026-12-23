-- Migration: Idempotent seed check for the 9 allergens defined in lib/models.dart
-- Verified on 2026-12-22: public.allergens ALREADY contains 10 rows:
--   1 Peanuts (High alert, true)
--   2 Tree Nuts (High alert, true)
--   3 Dairy (Lactose, false)
--   4 Gluten (Wheat, false)
--   5 Shellfish (High alert, true)
--   6 Eggs (All types, false)
--   7 Soy (Legumes, false)
--   8 Fish (Seafood, false)
--   9 Sesame (Seeds & oils, false)
--  10 Lupin (Legume, false)
--
-- This script is strictly idempotent and inserts ONLY missing allergen_name entries.
-- No duplicates will be created and existing rows (including Lupin) are untouched.

BEGIN;

DO $$
DECLARE
  v_row RECORD;
  v_next_id integer;
BEGIN
  FOR v_row IN
    SELECT * FROM (VALUES
      ('Peanuts',   'High alert',   true),
      ('Tree Nuts', 'High alert',   true),
      ('Dairy',     'Lactose',      false),
      ('Gluten',    'Wheat',        false),
      ('Shellfish', 'High alert',   true),
      ('Eggs',      'All types',    false),
      ('Soy',       'Legumes',      false),
      ('Fish',      'Seafood',      false),
      ('Sesame',    'Seeds & oils', false)
    ) AS t(allergen_name, note, high_alert)
  LOOP
    IF NOT EXISTS (
      SELECT 1 FROM public.allergens a
      WHERE lower(a.allergen_name) = lower(v_row.allergen_name)
    ) THEN
      SELECT COALESCE(MAX(allergen_id), 0) + 1 INTO v_next_id FROM public.allergens;
      INSERT INTO public.allergens (allergen_id, allergen_name, note, high_alert)
      VALUES (v_next_id, v_row.allergen_name, v_row.note, v_row.high_alert)
      ON CONFLICT (allergen_name) DO NOTHING;
    END IF;
  END LOOP;
END $$;

COMMIT;
