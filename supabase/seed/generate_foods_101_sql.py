"""Generates idempotent Supabase SQL migration for all 101 Food-101 AI items."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[2]
json_path = root / "supabase" / "seed" / "foods_101.json"
sql_path = root / "supabase" / "migrations" / "20261224000002_seed_foods_101.sql"

items = json.loads(json_path.read_text(encoding="utf-8"))
assert len(items) == 101, f"Expected 101 items, found {len(items)}"
labels = [x["label"] for x in items]
assert len(set(labels)) == 101, "Duplicate labels found!"


def sql_str(value: str) -> str:
    return "'" + str(value).replace("'", "''") + "'"


def sql_arr(values: list[str]) -> str:
    if not values:
        return "ARRAY[]::text[]"
    return "ARRAY[" + ", ".join(sql_str(v) for v in values) + "]::text[]"


lines = [
    "-- Migration: Add unique label, is_estimate, and typical_allergens columns to public.meals",
    "-- and idempotently seed all 101 Food-101 AI labels from supabase/seed/foods_101.json.",
    "-- Safe to run multiple times; NEVER deletes existing meals or unrelated rows.",
    "",
    "BEGIN;",
    "",
    "ALTER TABLE public.meals",
    "  ADD COLUMN IF NOT EXISTS label text,",
    "  ADD COLUMN IF NOT EXISTS is_estimate boolean NOT NULL DEFAULT false,",
    "  ADD COLUMN IF NOT EXISTS typical_allergens text[] NOT NULL DEFAULT ARRAY[]::text[];",
    "",
    "-- Backfill label from external_id for existing rows that don't have one yet.",
    "UPDATE public.meals",
    "SET label = external_id",
    "WHERE label IS NULL AND external_id IS NOT NULL;",
    "",
    "-- Ensure label uniqueness (allows multiple NULLs if any legacy row lacks a label).",
    "CREATE UNIQUE INDEX IF NOT EXISTS idx_meals_label_unique",
    "  ON public.meals (label)",
    "  WHERE label IS NOT NULL;",
    "",
    "-- Ensure meal_id sequence is past existing rows before inserting new records.",
    "SELECT setval(",
    "  pg_get_serial_sequence('public.meals', 'meal_id'),",
    "  COALESCE((SELECT MAX(meal_id) FROM public.meals), 1),",
    "  true",
    ");",
    "",
    "-- Upsert all 101 AI class foods by exact label.",
    "INSERT INTO public.meals (",
    "  label,",
    "  external_id,",
    "  dish_name,",
    "  meal_name,",
    "  meal_type,",
    "  portion_grams,",
    "  calories,",
    "  protein_g,",
    "  carbs_g,",
    "  fats_g,",
    "  typical_allergens,",
    "  is_estimate,",
    "  nutrition_status,",
    "  nutrition_source_note",
    ") VALUES",
]

rows_sql = []
for item in items:
    row = ", ".join([
        sql_str(item["label"]),
        sql_str(item["label"]),
        sql_str(item["name"]),
        sql_str(item["name"]),
        sql_str(item["mealType"]),
        str(item["portionGrams"]),
        str(item["calories"]),
        str(item["proteinG"]),
        str(item["carbsG"]),
        str(item["fatsG"]),
        sql_arr(item.get("typicalAllergens", [])),
        "true" if item.get("isEstimate", True) else "false",
        sql_str("estimated"),
        sql_str("Estimated typical serving values for AI Food-101 label"),
    ])
    rows_sql.append(f"  ({row})")

lines.append(",\n".join(rows_sql))
lines.extend([
    "ON CONFLICT (label) WHERE label IS NOT NULL DO UPDATE SET",
    "  external_id = EXCLUDED.external_id,",
    "  dish_name = EXCLUDED.dish_name,",
    "  meal_name = EXCLUDED.meal_name,",
    "  meal_type = EXCLUDED.meal_type,",
    "  portion_grams = EXCLUDED.portion_grams,",
    "  calories = EXCLUDED.calories,",
    "  protein_g = EXCLUDED.protein_g,",
    "  carbs_g = EXCLUDED.carbs_g,",
    "  fats_g = EXCLUDED.fats_g,",
    "  typical_allergens = EXCLUDED.typical_allergens,",
    "  is_estimate = EXCLUDED.is_estimate,",
    "  nutrition_status = EXCLUDED.nutrition_status,",
    "  nutrition_source_note = EXCLUDED.nutrition_source_note;",
    "",
    "-- Also sync typical_allergens into meal_ingredients/allergens? Left untouched so",
    "-- curated ingredient-level links remain authoritative and non-destructive.",
    "",
    "COMMIT;",
    "",
    "-- Verification queries:",
    "-- 1) Confirm all 101 AI labels exist:",
    "--    SELECT count(*) AS ai_label_count FROM public.meals WHERE label IS NOT NULL;",
    "-- 2) Verify cup_cakes:",
    "--    SELECT label, dish_name, meal_type, portion_grams, calories, protein_g, carbs_g, fats_g, typical_allergens, is_estimate",
    "--    FROM public.meals WHERE label = 'cup_cakes';",
])

sql_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(f"Wrote {sql_path} ({len(items)} foods)")
