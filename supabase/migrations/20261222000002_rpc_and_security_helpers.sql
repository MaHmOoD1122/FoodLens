-- Migration: Secure RPC helpers for Food Lens workflows under existing RLS
-- Non-destructive: creates/replaces RPC functions only. Does not drop tables or weaken RLS.
-- Review before applying in Supabase Dashboard -> SQL Editor.

BEGIN;

-- 1. Safe clinic-code lookup for authenticated patients (does NOT expose email or license number).
CREATE OR REPLACE FUNCTION public.lookup_doctor_by_clinic_code(p_code text)
RETURNS TABLE (
  doctor_id uuid,
  full_name character varying,
  organization character varying,
  specialty character varying,
  professional_title character varying,
  clinic_code character varying
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    u.user_id AS doctor_id,
    u.full_name,
    d.organization,
    d.specialty,
    d.professional_title,
    d.clinic_code
  FROM public.doctor_profiles d
  JOIN public.users u ON u.user_id = d.user_id
  WHERE (SELECT auth.uid()) IS NOT NULL
    AND d.approval_status = 'approved'
    AND u.role = 'doctor'
    AND u.account_status = 'active'
    AND upper(trim(coalesce(d.clinic_code, ''))) = upper(trim(coalesce(p_code, '')))
  LIMIT 1;
$$;

REVOKE ALL ON FUNCTION public.lookup_doctor_by_clinic_code(text) FROM public;
GRANT EXECUTE ON FUNCTION public.lookup_doctor_by_clinic_code(text) TO authenticated;

-- 2. Patient-initiated connection to an approved doctor via clinic code.
-- NOTE: Inserts/updates status to 'active' to match the app's "Connect & Continue" flow.
-- Change 'active' to 'pending' if your team prefers explicit doctor approval before sharing PHI.
CREATE OR REPLACE FUNCTION public.connect_doctor_by_clinic_code(p_code text)
RETURNS TABLE (
  doctor_id uuid,
  full_name character varying,
  organization character varying,
  specialty character varying,
  professional_title character varying,
  clinic_code character varying,
  status character varying
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_patient_id uuid := (SELECT auth.uid());
  v_doctor_id uuid;
  v_full_name character varying;
  v_org character varying;
  v_specialty character varying;
  v_title character varying;
  v_clinic_code character varying;
BEGIN
  IF v_patient_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT u.user_id, u.full_name, d.organization, d.specialty, d.professional_title, d.clinic_code
    INTO v_doctor_id, v_full_name, v_org, v_specialty, v_title, v_clinic_code
  FROM public.doctor_profiles d
  JOIN public.users u ON u.user_id = d.user_id
  WHERE d.approval_status = 'approved'
    AND u.role = 'doctor'
    AND u.account_status = 'active'
    AND upper(trim(coalesce(d.clinic_code, ''))) = upper(trim(coalesce(p_code, '')))
  LIMIT 1;

  IF v_doctor_id IS NULL THEN
    RAISE EXCEPTION 'Clinic code not found or doctor is not active';
  END IF;

  IF v_doctor_id = v_patient_id THEN
    RAISE EXCEPTION 'Cannot connect to your own account as a doctor';
  END IF;

  INSERT INTO public.doctor_patients (doctor_id, patient_id, status, connected_at)
  VALUES (v_doctor_id, v_patient_id, 'active', now())
  ON CONFLICT (doctor_id, patient_id)
  DO UPDATE SET status = 'active', connected_at = now();

  RETURN QUERY
  SELECT v_doctor_id, v_full_name, v_org, v_specialty, v_title, v_clinic_code, 'active'::character varying;
END;
$$;

REVOKE ALL ON FUNCTION public.connect_doctor_by_clinic_code(text) FROM public;
GRANT EXECUTE ON FUNCTION public.connect_doctor_by_clinic_code(text) TO authenticated;

-- 3. Patient fetches their own currently active doctor link (safe fields only).
CREATE OR REPLACE FUNCTION public.get_my_active_doctor()
RETURNS TABLE (
  doctor_id uuid,
  full_name character varying,
  organization character varying,
  specialty character varying,
  professional_title character varying,
  clinic_code character varying,
  status character varying,
  connected_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    u.user_id AS doctor_id,
    u.full_name,
    d.organization,
    d.specialty,
    d.professional_title,
    d.clinic_code,
    dp.status,
    dp.connected_at
  FROM public.doctor_patients dp
  JOIN public.doctor_profiles d ON d.user_id = dp.doctor_id
  JOIN public.users u ON u.user_id = dp.doctor_id
  WHERE dp.patient_id = (SELECT auth.uid())
    AND dp.status = 'active'
  ORDER BY dp.connected_at DESC
  LIMIT 1;
$$;

REVOKE ALL ON FUNCTION public.get_my_active_doctor() FROM public;
GRANT EXECUTE ON FUNCTION public.get_my_active_doctor() TO authenticated;

-- 4. Admin atomically approves a doctor application (promotes role='doctor' + generates unique clinic_code).
-- Needed because private.handle_new_user() safely defaults all new signups to role='user'.
CREATE OR REPLACE FUNCTION public.admin_approve_doctor(p_doctor_id uuid)
RETURNS character varying
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
  v_existing_code character varying;
  v_new_code character varying;
  v_attempts integer := 0;
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  SELECT clinic_code INTO v_existing_code
  FROM public.doctor_profiles
  WHERE user_id = p_doctor_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Doctor application not found';
  END IF;

  v_new_code := v_existing_code;
  WHILE v_new_code IS NULL OR trim(v_new_code) = '' LOOP
    v_attempts := v_attempts + 1;
    v_new_code := 'DOC-' || lpad(((floor(random() * 9000) + 1000)::integer)::text, 4, '0');
    IF EXISTS (SELECT 1 FROM public.doctor_profiles WHERE clinic_code = v_new_code) THEN
      v_new_code := NULL;
    END IF;
    IF v_attempts > 30 THEN
      v_new_code := 'DOC-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    END IF;
  END LOOP;

  UPDATE public.doctor_profiles
  SET approval_status = 'approved',
      clinic_code = v_new_code,
      reviewed_by = v_admin_id,
      reviewed_at = now()
  WHERE user_id = p_doctor_id;

  UPDATE public.users
  SET role = 'doctor',
      account_status = 'active',
      updated_at = now()
  WHERE user_id = p_doctor_id;

  RETURN v_new_code;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_approve_doctor(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.admin_approve_doctor(uuid) TO authenticated;

-- 5. Admin rejects a doctor application.
CREATE OR REPLACE FUNCTION public.admin_reject_doctor(p_doctor_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  UPDATE public.doctor_profiles
  SET approval_status = 'rejected',
      reviewed_by = v_admin_id,
      reviewed_at = now()
  WHERE user_id = p_doctor_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Doctor application not found';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_reject_doctor(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.admin_reject_doctor(uuid) TO authenticated;

-- 6. Admin toggles a user's account_status ('active' <-> 'suspended'); prevents self-lockout.
CREATE OR REPLACE FUNCTION public.admin_toggle_user_status(p_user_id uuid)
RETURNS character varying
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
  v_current character varying;
  v_next character varying;
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  IF p_user_id = v_admin_id THEN
    RAISE EXCEPTION 'Cannot suspend your own admin account';
  END IF;

  SELECT account_status INTO v_current
  FROM public.users
  WHERE user_id = p_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'User not found';
  END IF;

  v_next := CASE WHEN v_current = 'suspended' THEN 'active' ELSE 'suspended' END;

  UPDATE public.users
  SET account_status = v_next,
      updated_at = now()
  WHERE user_id = p_user_id;

  RETURN v_next;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_toggle_user_status(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.admin_toggle_user_status(uuid) TO authenticated;

-- 7. Admin-only zero-PHI user-to-doctor link summary (for Platform Users & Directory counts).
CREATE OR REPLACE FUNCTION public.admin_get_user_doctor_links()
RETURNS TABLE (
  patient_id uuid,
  doctor_id uuid,
  doctor_name character varying,
  clinic_code character varying,
  status character varying
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    dp.patient_id,
    dp.doctor_id,
    du.full_name AS doctor_name,
    dprof.clinic_code,
    dp.status
  FROM public.doctor_patients dp
  JOIN public.users du ON du.user_id = dp.doctor_id
  LEFT JOIN public.doctor_profiles dprof ON dprof.user_id = dp.doctor_id
  WHERE private.is_admin()
    AND dp.status = 'active';
$$;

REVOKE ALL ON FUNCTION public.admin_get_user_doctor_links() FROM public;
GRANT EXECUTE ON FUNCTION public.admin_get_user_doctor_links() TO authenticated;

-- 8. Approved doctor updates assigned patient targets & clinical note.
-- Requires migration 20261222000001_profile_target_columns.sql to be applied first.
CREATE OR REPLACE FUNCTION public.doctor_update_patient_targets(
  p_patient_id uuid,
  p_target_calories integer,
  p_protein_target_g integer,
  p_carbs_target_g integer,
  p_fats_target_g integer,
  p_clinical_note text,
  p_scanner_meal_gate boolean
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_doctor_of(p_patient_id) THEN
    RAISE EXCEPTION 'Not authorized to update targets for this patient';
  END IF;

  INSERT INTO public.user_profiles (
    user_id,
    target_calories,
    protein_target_g,
    carbs_target_g,
    fats_target_g,
    clinical_note,
    scanner_meal_gate
  )
  VALUES (
    p_patient_id,
    p_target_calories,
    p_protein_target_g,
    p_carbs_target_g,
    p_fats_target_g,
    p_clinical_note,
    coalesce(p_scanner_meal_gate, false)
  )
  ON CONFLICT (user_id)
  DO UPDATE SET
    target_calories = EXCLUDED.target_calories,
    protein_target_g = EXCLUDED.protein_target_g,
    carbs_target_g = EXCLUDED.carbs_target_g,
    fats_target_g = EXCLUDED.fats_target_g,
    clinical_note = EXCLUDED.clinical_note,
    scanner_meal_gate = EXCLUDED.scanner_meal_gate;
END;
$$;

REVOKE ALL ON FUNCTION public.doctor_update_patient_targets(uuid, integer, integer, integer, integer, text, boolean) FROM public;
GRANT EXECUTE ON FUNCTION public.doctor_update_patient_targets(uuid, integer, integer, integer, integer, text, boolean) TO authenticated;

-- 9. Helper index on clinic_code lookup (case-insensitive) and meal_diary date filtering.
CREATE INDEX IF NOT EXISTS idx_doctor_profiles_clinic_code_upper
  ON public.doctor_profiles (upper(clinic_code))
  WHERE clinic_code IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_meal_diary_user_consumed_at
  ON public.meal_diary (user_id, consumed_at DESC);

CREATE INDEX IF NOT EXISTS idx_alerts_doctor_resolved
  ON public.alerts (doctor_id, resolved, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_doctor_patients_patient_status
  ON public.doctor_patients (patient_id, status);

CREATE INDEX IF NOT EXISTS idx_doctor_patients_doctor_status
  ON public.doctor_patients (doctor_id, status);

COMMIT;
