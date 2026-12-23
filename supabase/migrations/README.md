# Food Lens — Supabase SQL Migrations

All migrations in this folder are **non-destructive** and **idempotent**. They have **not** been executed automatically against your Supabase database — review and run them in order in the Supabase Dashboard **SQL Editor**:

1. `20261222000001_profile_target_columns.sql`
   - Adds optional columns to `public.user_profiles` (`meal_reminders`, `protein_target_g`, `carbs_target_g`, `fats_target_g`, `clinical_note`, `scanner_meal_gate`) with non-negative CHECK constraints.
2. `20261222000002_rpc_and_security_helpers.sql`
   - Adds secure `SECURITY DEFINER` RPCs (`SET search_path = ''`, restricted to `authenticated`) needed by the app under existing RLS:
     - `lookup_doctor_by_clinic_code(p_code)`
     - `connect_doctor_by_clinic_code(p_code)` (sets `status = 'active'`; switch to `'pending'` if you prefer doctor-side approval)
     - `get_my_active_doctor()`
     - `admin_approve_doctor(p_doctor_id)` (atomically approves doctor profile, assigns unique `clinic_code`, and promotes `public.users.role = 'doctor'`)
     - `admin_reject_doctor(p_doctor_id)`
     - `admin_toggle_user_status(p_user_id)` (prevents self-suspension)
     - `admin_get_user_doctor_links()` (zero-PHI link summary for Admin views)
     - `doctor_update_patient_targets(...)` (guarded by `private.is_doctor_of`)
   - Adds non-destructive performance indexes for `clinic_code`, `meal_diary`, `alerts`, and `doctor_patients`.
3. `20261222000003_seed_allergens_idempotent.sql`
   - Verifies the 9 allergens from `lib/models.dart` exist without duplicating the 10 rows already in `public.allergens`.

## Existing RLS & Security Notes
- All 21 tables in `public` already have `rowsecurity = true`.
- `private.handle_new_user()` automatically creates `public.users` (with `role = 'user'`) and `public.user_profiles` on `auth.users` insert.
- `private.guard_users_update()` and `private.guard_doctor_profile_update()` prevent non-admins from escalating roles, changing account status, or altering approval fields.
- Never place a Supabase Service Role / Secret key in the Flutter client. Only pass `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` via `--dart-define`.
