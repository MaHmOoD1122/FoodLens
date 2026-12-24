-- Migration: Add unique label, is_estimate, and typical_allergens columns to public.meals
-- and idempotently seed all 101 Food-101 AI labels from supabase/seed/foods_101.json.
-- Safe to run multiple times; NEVER deletes existing meals or unrelated rows.

BEGIN;

ALTER TABLE public.meals
  ADD COLUMN IF NOT EXISTS label text,
  ADD COLUMN IF NOT EXISTS is_estimate boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS typical_allergens text[] NOT NULL DEFAULT ARRAY[]::text[];

-- Backfill label from external_id for existing rows that don't have one yet.
UPDATE public.meals
SET label = external_id
WHERE label IS NULL AND external_id IS NOT NULL;

-- Ensure label uniqueness (allows multiple NULLs if any legacy row lacks a label).
CREATE UNIQUE INDEX IF NOT EXISTS idx_meals_label_unique
  ON public.meals (label)
  WHERE label IS NOT NULL;

-- Ensure meal_id sequence is past existing rows before inserting new records.
SELECT setval(
  pg_get_serial_sequence('public.meals', 'meal_id'),
  COALESCE((SELECT MAX(meal_id) FROM public.meals), 1),
  true
);

-- Upsert all 101 AI class foods by exact label.
INSERT INTO public.meals (
  label,
  external_id,
  dish_name,
  meal_name,
  meal_type,
  portion_grams,
  calories,
  protein_g,
  carbs_g,
  fats_g,
  typical_allergens,
  is_estimate,
  nutrition_status,
  nutrition_source_note
) VALUES
  ('apple_pie', 'apple_pie', 'Apple Pie', 'Apple Pie', 'Dessert', 150, 360, 3, 52, 16, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('baby_back_ribs', 'baby_back_ribs', 'Baby Back Ribs', 'Baby Back Ribs', 'Main Course', 280, 620, 42, 24, 40, ARRAY['Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('baklava', 'baklava', 'Baklava', 'Baklava', 'Dessert', 85, 360, 6, 40, 20, ARRAY['Tree Nuts', 'Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('beef_carpaccio', 'beef_carpaccio', 'Beef Carpaccio', 'Beef Carpaccio', 'Appetizer', 140, 240, 24, 2, 15, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('beef_tartare', 'beef_tartare', 'Beef Tartare', 'Beef Tartare', 'Appetizer', 160, 280, 25, 4, 18, ARRAY['Eggs', 'Fish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('beet_salad', 'beet_salad', 'Beet Salad', 'Beet Salad', 'Salad', 220, 230, 7, 20, 14, ARRAY['Dairy', 'Tree Nuts']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('beignets', 'beignets', 'Beignets', 'Beignets', 'Dessert', 130, 410, 7, 54, 18, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('bibimbap', 'bibimbap', 'Bibimbap', 'Bibimbap', 'Main Course', 420, 580, 24, 76, 18, ARRAY['Eggs', 'Soy', 'Sesame', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('bread_pudding', 'bread_pudding', 'Bread Pudding', 'Bread Pudding', 'Dessert', 180, 410, 10, 56, 16, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('breakfast_burrito', 'breakfast_burrito', 'Breakfast Burrito', 'Breakfast Burrito', 'Breakfast', 260, 540, 24, 48, 28, ARRAY['Gluten', 'Eggs', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('bruschetta', 'bruschetta', 'Bruschetta', 'Bruschetta', 'Appetizer', 140, 240, 6, 30, 10, ARRAY['Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('caesar_salad', 'caesar_salad', 'Caesar salad', 'Caesar salad', 'Salad', 250, 360, 18, 16, 24, ARRAY['Dairy', 'Eggs', 'Fish', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('cannoli', 'cannoli', 'Cannoli', 'Cannoli', 'Dessert', 110, 330, 7, 34, 18, ARRAY['Gluten', 'Dairy', 'Eggs', 'Tree Nuts']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('caprese_salad', 'caprese_salad', 'Caprese Salad', 'Caprese Salad', 'Salad', 200, 280, 14, 8, 22, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('carrot_cake', 'carrot_cake', 'Carrot Cake', 'Carrot Cake', 'Dessert', 150, 460, 6, 58, 23, ARRAY['Gluten', 'Dairy', 'Eggs', 'Tree Nuts']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('ceviche', 'ceviche', 'Ceviche', 'Ceviche', 'Seafood', 200, 210, 26, 12, 6, ARRAY['Fish', 'Shellfish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('cheesecake', 'cheesecake', 'Cheesecake', 'Cheesecake', 'Dessert', 150, 480, 8, 40, 32, ARRAY['Dairy', 'Eggs', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('cheese_plate', 'cheese_plate', 'Cheese Plate', 'Cheese Plate', 'Appetizer', 180, 520, 26, 18, 38, ARRAY['Dairy', 'Tree Nuts', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('chicken_curry', 'chicken_curry', 'Chicken Curry', 'Chicken Curry', 'Main Course', 350, 520, 34, 36, 26, ARRAY['Dairy', 'Tree Nuts']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('chicken_quesadilla', 'chicken_quesadilla', 'Chicken Quesadilla', 'Chicken Quesadilla', 'Main Course', 240, 560, 32, 42, 28, ARRAY['Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('chicken_wings', 'chicken_wings', 'Chicken Wings', 'Chicken Wings', 'Main Course', 220, 540, 36, 14, 38, ARRAY['Soy', 'Dairy', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('chocolate_cake', 'chocolate_cake', 'Chocolate Cake', 'Chocolate Cake', 'Dessert', 140, 490, 6, 62, 24, ARRAY['Gluten', 'Dairy', 'Eggs', 'Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('chocolate_mousse', 'chocolate_mousse', 'Chocolate Mousse', 'Chocolate Mousse', 'Dessert', 130, 360, 5, 30, 25, ARRAY['Dairy', 'Eggs', 'Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('churros', 'churros', 'Churros', 'Churros', 'Dessert', 120, 420, 5, 50, 22, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('clam_chowder', 'clam_chowder', 'Clam Chowder', 'Clam Chowder', 'Soup', 320, 360, 14, 30, 20, ARRAY['Shellfish', 'Dairy', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('club_sandwich', 'club_sandwich', 'Club Sandwich', 'Club Sandwich', 'Main Course', 270, 550, 30, 44, 28, ARRAY['Gluten', 'Eggs', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('crab_cakes', 'crab_cakes', 'Crab Cakes', 'Crab Cakes', 'Seafood', 180, 380, 24, 22, 22, ARRAY['Shellfish', 'Eggs', 'Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('creme_brulee', 'creme_brulee', 'Creme Brulee', 'Creme Brulee', 'Dessert', 140, 390, 6, 34, 26, ARRAY['Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('croque_madame', 'croque_madame', 'Croque Madame', 'Croque Madame', 'Breakfast', 260, 590, 30, 38, 35, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('cup_cakes', 'cup_cakes', 'Cup Cakes', 'Cup Cakes', 'Dessert', 95, 350, 4, 48, 16, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('deviled_eggs', 'deviled_eggs', 'Deviled Eggs', 'Deviled Eggs', 'Appetizer', 120, 240, 12, 3, 20, ARRAY['Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('donuts', 'donuts', 'Donuts', 'Donuts', 'Dessert', 90, 340, 4, 42, 18, ARRAY['Gluten', 'Dairy', 'Eggs', 'Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('dumplings', 'dumplings', 'Dumplings', 'Dumplings', 'Appetizer', 200, 340, 14, 42, 12, ARRAY['Gluten', 'Soy', 'Sesame']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('edamame', 'edamame', 'Edamame', 'Edamame', 'Snack', 150, 180, 17, 13, 8, ARRAY['Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('eggs_benedict', 'eggs_benedict', 'Eggs Benedict', 'Eggs Benedict', 'Breakfast', 250, 560, 24, 32, 38, ARRAY['Eggs', 'Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('escargots', 'escargots', 'Escargots', 'Escargots', 'Appetizer', 140, 290, 16, 6, 22, ARRAY['Shellfish', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('falafel', 'falafel', 'Falafel', 'Falafel', 'Main Course', 180, 380, 14, 40, 18, ARRAY['Sesame', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('filet_mignon', 'filet_mignon', 'Filet Mignon', 'Filet Mignon', 'Main Course', 220, 520, 46, 2, 36, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('fish_and_chips', 'fish_and_chips', 'Fish And Chips', 'Fish And Chips', 'Seafood', 340, 690, 32, 64, 34, ARRAY['Fish', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('foie_gras', 'foie_gras', 'Foie Gras', 'Foie Gras', 'Appetizer', 100, 420, 12, 6, 38, ARRAY['Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('french_fries', 'french_fries', 'French Fries', 'French Fries', 'Snack', 170, 430, 5, 54, 21, ARRAY[]::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('french_onion_soup', 'french_onion_soup', 'French Onion Soup', 'French Onion Soup', 'Soup', 320, 340, 14, 28, 18, ARRAY['Dairy', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('french_toast', 'french_toast', 'French Toast', 'French Toast', 'Breakfast', 210, 440, 12, 54, 19, ARRAY['Gluten', 'Eggs', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('fried_calamari', 'fried_calamari', 'Fried Calamari', 'Fried Calamari', 'Appetizer', 180, 410, 20, 34, 22, ARRAY['Shellfish', 'Gluten', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('fried_rice', 'fried_rice', 'Fried Rice', 'Fried Rice', 'Main Course', 320, 520, 16, 68, 20, ARRAY['Eggs', 'Soy', 'Sesame']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('frozen_yogurt', 'frozen_yogurt', 'Frozen Yogurt', 'Frozen Yogurt', 'Dessert', 170, 220, 6, 40, 4, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('garlic_bread', 'garlic_bread', 'Garlic Bread', 'Garlic Bread', 'Appetizer', 120, 350, 8, 42, 16, ARRAY['Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('gnocchi', 'gnocchi', 'Gnocchi', 'Gnocchi', 'Main Course', 280, 440, 12, 68, 13, ARRAY['Gluten', 'Eggs', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('greek_salad', 'greek_salad', 'Greek Salad', 'Greek Salad', 'Salad', 250, 290, 10, 14, 22, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('grilled_cheese_sandwich', 'grilled_cheese_sandwich', 'Grilled Cheese Sandwich', 'Grilled Cheese Sandwich', 'Main Course', 180, 470, 18, 38, 27, ARRAY['Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('grilled_salmon', 'grilled_salmon', 'Grilled Salmon', 'Grilled Salmon', 'Seafood', 220, 410, 42, 2, 25, ARRAY['Fish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('guacamole', 'guacamole', 'Guacamole', 'Guacamole', 'Appetizer', 150, 240, 3, 13, 21, ARRAY[]::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('gyoza', 'gyoza', 'Gyoza', 'Gyoza', 'Appetizer', 180, 320, 13, 38, 12, ARRAY['Gluten', 'Soy', 'Sesame']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('hamburger', 'hamburger', 'Hamburger', 'Hamburger', 'Main Course', 230, 600, 32, 44, 32, ARRAY['Gluten', 'Dairy', 'Sesame', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('hot_and_sour_soup', 'hot_and_sour_soup', 'Hot And Sour Soup', 'Hot And Sour Soup', 'Soup', 300, 190, 10, 18, 8, ARRAY['Soy', 'Eggs', 'Sesame', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('hot_dog', 'hot_dog', 'Hot Dog', 'Hot Dog', 'Main Course', 160, 410, 14, 32, 24, ARRAY['Gluten', 'Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('huevos_rancheros', 'huevos_rancheros', 'Huevos Rancheros', 'Huevos Rancheros', 'Breakfast', 280, 460, 20, 38, 25, ARRAY['Eggs', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('hummus', 'hummus', 'Hummus', 'Hummus', 'Appetizer', 150, 260, 10, 22, 15, ARRAY['Sesame']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('ice_cream', 'ice_cream', 'Ice Cream', 'Ice Cream', 'Dessert', 140, 310, 5, 34, 17, ARRAY['Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('lasagna', 'lasagna', 'Lasagna', 'Lasagna', 'Main Course', 340, 580, 28, 48, 30, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('lobster_bisque', 'lobster_bisque', 'Lobster Bisque', 'Lobster Bisque', 'Soup', 300, 380, 16, 18, 28, ARRAY['Shellfish', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('lobster_roll_sandwich', 'lobster_roll_sandwich', 'Lobster Roll Sandwich', 'Lobster Roll Sandwich', 'Seafood', 220, 490, 26, 38, 26, ARRAY['Shellfish', 'Gluten', 'Eggs', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('macaroni_and_cheese', 'macaroni_and_cheese', 'Macaroni And Cheese', 'Macaroni And Cheese', 'Main Course', 280, 520, 20, 48, 27, ARRAY['Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('macarons', 'macarons', 'Macarons', 'Macarons', 'Dessert', 70, 280, 5, 42, 11, ARRAY['Tree Nuts', 'Eggs', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('miso_soup', 'miso_soup', 'Miso Soup', 'Miso Soup', 'Soup', 250, 90, 6, 10, 3, ARRAY['Soy', 'Fish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('mussels', 'mussels', 'Mussels', 'Mussels', 'Seafood', 260, 310, 30, 12, 14, ARRAY['Shellfish', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('nachos', 'nachos', 'Nachos', 'Nachos', 'Appetizer', 260, 590, 20, 54, 33, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('omelette', 'omelette', 'Omelette', 'Omelette', 'Breakfast', 200, 340, 22, 4, 26, ARRAY['Eggs', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('onion_rings', 'onion_rings', 'Onion Rings', 'Onion Rings', 'Appetizer', 160, 420, 6, 48, 22, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('oysters', 'oysters', 'Oysters', 'Oysters', 'Seafood', 180, 160, 18, 8, 5, ARRAY['Shellfish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('pad_thai', 'pad_thai', 'Pad Thai', 'Pad Thai', 'Main Course', 360, 580, 22, 66, 24, ARRAY['Peanuts', 'Shellfish', 'Eggs', 'Soy', 'Fish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('paella', 'paella', 'Paella', 'Paella', 'Main Course', 380, 590, 34, 66, 20, ARRAY['Shellfish', 'Fish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('pancakes', 'pancakes', 'Pancakes', 'Pancakes', 'Breakfast', 220, 460, 10, 72, 14, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('panna_cotta', 'panna_cotta', 'Panna Cotta', 'Panna Cotta', 'Dessert', 150, 350, 5, 28, 24, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('peking_duck', 'peking_duck', 'Peking Duck', 'Peking Duck', 'Main Course', 260, 560, 32, 34, 32, ARRAY['Gluten', 'Soy', 'Sesame']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('pho', 'pho', 'Pho', 'Pho', 'Soup', 450, 430, 28, 54, 10, ARRAY['Fish', 'Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('pizza', 'pizza', 'Pizza', 'Pizza', 'Main Course', 260, 660, 26, 76, 28, ARRAY['Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('pork_chop', 'pork_chop', 'Pork Chop', 'Pork Chop', 'Main Course', 230, 440, 38, 4, 30, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('poutine', 'poutine', 'Poutine', 'Poutine', 'Main Course', 320, 680, 20, 64, 38, ARRAY['Dairy', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('prime_rib', 'prime_rib', 'Prime Rib', 'Prime Rib', 'Main Course', 280, 690, 48, 2, 54, ARRAY[]::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('pulled_pork_sandwich', 'pulled_pork_sandwich', 'Pulled Pork Sandwich', 'Pulled Pork Sandwich', 'Main Course', 260, 560, 30, 52, 24, ARRAY['Gluten', 'Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('ramen', 'ramen', 'Ramen', 'Ramen', 'Soup', 480, 540, 24, 64, 20, ARRAY['Gluten', 'Eggs', 'Soy', 'Sesame', 'Fish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('ravioli', 'ravioli', 'Ravioli', 'Ravioli', 'Main Course', 280, 470, 18, 54, 20, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('red_velvet_cake', 'red_velvet_cake', 'Red Velvet Cake', 'Red Velvet Cake', 'Dessert', 150, 490, 6, 60, 25, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('risotto', 'risotto', 'Risotto', 'Risotto', 'Main Course', 300, 480, 14, 60, 20, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('samosa', 'samosa', 'Samosa', 'Samosa', 'Appetizer', 160, 380, 8, 44, 19, ARRAY['Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('sashimi', 'sashimi', 'Sashimi', 'Sashimi', 'Seafood', 160, 220, 36, 2, 7, ARRAY['Fish', 'Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('scallops', 'scallops', 'Scallops', 'Scallops', 'Seafood', 180, 270, 28, 8, 14, ARRAY['Shellfish', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('seaweed_salad', 'seaweed_salad', 'Seaweed Salad', 'Seaweed Salad', 'Salad', 150, 130, 3, 18, 5, ARRAY['Sesame', 'Soy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('shrimp_and_grits', 'shrimp_and_grits', 'Shrimp And Grits', 'Shrimp And Grits', 'Main Course', 340, 560, 28, 46, 28, ARRAY['Shellfish', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('spaghetti_bolognese', 'spaghetti_bolognese', 'Spaghetti Bolognese', 'Spaghetti Bolognese', 'Main Course', 340, 560, 26, 66, 20, ARRAY['Gluten', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('spaghetti_carbonara', 'spaghetti_carbonara', 'Spaghetti Carbonara', 'Spaghetti Carbonara', 'Main Course', 320, 620, 24, 60, 31, ARRAY['Gluten', 'Eggs', 'Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('spring_rolls', 'spring_rolls', 'Spring Rolls', 'Spring Rolls', 'Appetizer', 160, 280, 8, 34, 12, ARRAY['Gluten', 'Soy', 'Sesame', 'Shellfish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('steak', 'steak', 'Steak', 'Steak', 'Main Course', 240, 540, 48, 0, 38, ARRAY['Dairy']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('strawberry_shortcake', 'strawberry_shortcake', 'Strawberry Shortcake', 'Strawberry Shortcake', 'Dessert', 150, 380, 5, 52, 17, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('sushi', 'sushi', 'Sushi', 'Sushi', 'Seafood', 240, 360, 16, 56, 7, ARRAY['Fish', 'Shellfish', 'Soy', 'Sesame']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('tacos', 'tacos', 'Tacos', 'Tacos', 'Main Course', 220, 450, 22, 40, 22, ARRAY['Dairy', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('takoyaki', 'takoyaki', 'Takoyaki', 'Takoyaki', 'Appetizer', 180, 350, 14, 40, 14, ARRAY['Shellfish', 'Gluten', 'Eggs', 'Soy', 'Fish']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('tiramisu', 'tiramisu', 'Tiramisu', 'Tiramisu', 'Dessert', 150, 420, 7, 44, 24, ARRAY['Dairy', 'Eggs', 'Gluten']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('tuna_tartare', 'tuna_tartare', 'Tuna Tartare', 'Tuna Tartare', 'Seafood', 160, 240, 28, 6, 11, ARRAY['Fish', 'Soy', 'Sesame']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label'),
  ('waffles', 'waffles', 'Waffles', 'Waffles', 'Breakfast', 200, 470, 10, 62, 20, ARRAY['Gluten', 'Dairy', 'Eggs']::text[], true, 'estimated', 'Estimated typical serving values for AI Food-101 label')
ON CONFLICT (label) WHERE label IS NOT NULL DO UPDATE SET
  external_id = EXCLUDED.external_id,
  dish_name = EXCLUDED.dish_name,
  meal_name = EXCLUDED.meal_name,
  meal_type = EXCLUDED.meal_type,
  portion_grams = EXCLUDED.portion_grams,
  calories = EXCLUDED.calories,
  protein_g = EXCLUDED.protein_g,
  carbs_g = EXCLUDED.carbs_g,
  fats_g = EXCLUDED.fats_g,
  typical_allergens = EXCLUDED.typical_allergens,
  is_estimate = EXCLUDED.is_estimate,
  nutrition_status = EXCLUDED.nutrition_status,
  nutrition_source_note = EXCLUDED.nutrition_source_note;

-- Also sync typical_allergens into meal_ingredients/allergens? Left untouched so
-- curated ingredient-level links remain authoritative and non-destructive.

COMMIT;

-- Verification queries:
-- 1) Confirm all 101 AI labels exist:
--    SELECT count(*) AS ai_label_count FROM public.meals WHERE label IS NOT NULL;
-- 2) Verify cup_cakes:
--    SELECT label, dish_name, meal_type, portion_grams, calories, protein_g, carbs_g, fats_g, typical_allergens, is_estimate
--    FROM public.meals WHERE label = 'cup_cakes';
