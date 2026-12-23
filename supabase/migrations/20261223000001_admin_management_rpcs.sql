-- Migration: Admin management RPCs (Manage Access, Link/Unlink Doctor, Register Doctor, Role Guard)
-- Non-destructive & idempotent. Does not drop tables or weaken RLS.
-- Also revokes EXECUTE from anon on admin RPCs (hardening).
-- Review and run in Supabase Dashboard -> SQL Editor.

BEGIN;

-- Harden existing admin RPCs so anon cannot invoke them
DO $$
BEGIN
  IF to_regprocedure('public.admin_approve_doctor(uuid)') IS NOT NULL THEN
    REVOKE ALL ON FUNCTION public.admin_approve_doctor(uuid) FROM public, anon;
    GRANT EXECUTE ON FUNCTION public.admin_approve_doctor(uuid) TO authenticated;
  END IF;
  IF to_regprocedure('public.admin_reject_doctor(uuid)') IS NOT NULL THEN
    REVOKE ALL ON FUNCTION public.admin_reject_doctor(uuid) FROM public, anon;
    GRANT EXECUTE ON FUNCTION public.admin_reject_doctor(uuid) TO authenticated;
  END IF;
  IF to_regprocedure('public.admin_toggle_user_status(uuid)') IS NOT NULL THEN
    REVOKE ALL ON FUNCTION public.admin_toggle_user_status(uuid) FROM public, anon;
    GRANT EXECUTE ON FUNCTION public.admin_toggle_user_status(uuid) TO authenticated;
  END IF;
  IF to_regprocedure('public.admin_get_user_doctor_links()') IS NOT NULL THEN
    REVOKE ALL ON FUNCTION public.admin_get_user_doctor_links() FROM public, anon;
    GRANT EXECUTE ON FUNCTION public.admin_get_user_doctor_links() TO authenticated;
  END IF;
END $$;

-- 1. Admin links (or reassigns) a patient to an approved, active doctor.
CREATE OR REPLACE FUNCTION public.admin_link_patient_doctor(
  p_patient_id uuid,
  p_doctor_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  IF p_patient_id = p_doctor_id THEN
    RAISE EXCEPTION 'Cannot link a user to themselves';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.users u
    WHERE u.user_id = p_patient_id
  ) THEN
    RAISE EXCEPTION 'Patient user not found';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.doctor_profiles d
    JOIN public.users u ON u.user_id = d.user_id
    WHERE d.user_id = p_doctor_id
      AND d.approval_status = 'approved'
      AND u.role = 'doctor'
      AND u.account_status = 'active'
  ) THEN
    RAISE EXCEPTION 'Selected doctor is not approved or active';
  END IF;

  -- End any previous active link so the user stays linked to one active doctor
  UPDATE public.doctor_patients
  SET status = 'ended'
  WHERE patient_id = p_patient_id
    AND status = 'active'
    AND doctor_id <> p_doctor_id;

  INSERT INTO public.doctor_patients (doctor_id, patient_id, status, connected_at)
  VALUES (p_doctor_id, p_patient_id, 'active', now())
  ON CONFLICT (doctor_id, patient_id)
  DO UPDATE SET status = 'active', connected_at = now();
END;
$$;

REVOKE ALL ON FUNCTION public.admin_link_patient_doctor(uuid, uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.admin_link_patient_doctor(uuid, uuid) TO authenticated;

-- 2. Admin unlinks a patient from their active doctor(s).
CREATE OR REPLACE FUNCTION public.admin_unlink_patient_doctor(
  p_patient_id uuid,
  p_doctor_id uuid DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  UPDATE public.doctor_patients
  SET status = 'ended'
  WHERE patient_id = p_patient_id
    AND status = 'active'
    AND (p_doctor_id IS NULL OR doctor_id = p_doctor_id);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_unlink_patient_doctor(uuid, uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.admin_unlink_patient_doctor(uuid, uuid) TO authenticated;

-- 3. Admin changes a user's role safely ('user' | 'doctor' | 'admin').
-- Prevents admin from accidentally demoting themselves.
CREATE OR REPLACE FUNCTION public.admin_set_user_role(
  p_user_id uuid,
  p_role character varying
)
RETURNS character varying
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
  v_role character varying := lower(trim(coalesce(p_role, '')));
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  IF v_role NOT IN ('user', 'doctor', 'admin') THEN
    RAISE EXCEPTION 'Invalid role. Must be user, doctor, or admin';
  END IF;

  IF p_user_id = v_admin_id AND v_role <> 'admin' THEN
    RAISE EXCEPTION 'Cannot remove admin role from your own account';
  END IF;

  UPDATE public.users
  SET role = v_role,
      updated_at = now()
  WHERE user_id = p_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'User not found';
  END IF;

  RETURN v_role;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_set_user_role(uuid, character varying) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_user_role(uuid, character varying) TO authenticated;

-- 4. Admin promotes an existing user account to an approved licensed doctor
-- (creates/updates doctor_profiles, assigns unique clinic_code, sets users.role='doctor').
CREATE OR REPLACE FUNCTION public.admin_register_doctor_by_email(
  p_email text,
  p_specialty character varying,
  p_organization character varying,
  p_license_number character varying
)
RETURNS TABLE (
  doctor_id uuid,
  clinic_code character varying
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
  v_target_id uuid;
  v_existing_code character varying;
  v_new_code character varying;
  v_attempts integer := 0;
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  SELECT u.user_id INTO v_target_id
  FROM public.users u
  WHERE lower(trim(coalesce(u.email, ''))) = lower(trim(coalesce(p_email, '')))
  LIMIT 1;

  IF v_target_id IS NULL THEN
    RAISE EXCEPTION 'No user account found with that email. Ask the doctor to sign up first.';
  END IF;

  SELECT d.clinic_code INTO v_existing_code
  FROM public.doctor_profiles d
  WHERE d.user_id = v_target_id;

  v_new_code := v_existing_code;
  WHILE v_new_code IS NULL OR trim(v_new_code) = '' LOOP
    v_attempts := v_attempts + 1;
    v_new_code := 'DOC-' || lpad(((floor(random() * 9000) + 1000)::integer)::text, 4, '0');
    IF EXISTS (SELECT 1 FROM public.doctor_profiles WHERE public.doctor_profiles.clinic_code = v_new_code) THEN
      v_new_code := NULL;
    END IF;
    IF v_attempts > 30 THEN
      v_new_code := 'DOC-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    END IF;
  END LOOP;

  INSERT INTO public.doctor_profiles (
    user_id,
    organization,
    specialty,
    license_number,
    clinic_code,
    approval_status,
    reviewed_by,
    reviewed_at
  )
  VALUES (
    v_target_id,
    trim(p_organization),
    trim(p_specialty),
    upper(trim(p_license_number)),
    v_new_code,
    'approved',
    v_admin_id,
    now()
  )
  ON CONFLICT (user_id)
  DO UPDATE SET
    organization = EXCLUDED.organization,
    specialty = EXCLUDED.specialty,
    license_number = EXCLUDED.license_number,
    clinic_code = COALESCE(NULLIF(trim(public.doctor_profiles.clinic_code), ''), EXCLUDED.clinic_code),
    approval_status = 'approved',
    reviewed_by = v_admin_id,
    reviewed_at = now();

  UPDATE public.users
  SET role = 'doctor',
      account_status = 'active',
      updated_at = now()
  WHERE user_id = v_target_id;

  RETURN QUERY
  SELECT v_target_id, v_new_code;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_register_doctor_by_email(text, character varying, character varying, character varying) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.admin_register_doctor_by_email(text, character varying, character varying, character varying) TO authenticated;

-- 5. Fix admin_approve_doctor to ensure it works even if an admin approves a previously rejected doctor.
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

  SELECT d.clinic_code INTO v_existing_code
  FROM public.doctor_profiles d
  WHERE d.user_id = p_doctor_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Doctor application not found in doctor_profiles';
  END IF;

  v_new_code := v_existing_code;
  WHILE v_new_code IS NULL OR trim(v_new_code) = '' LOOP
    v_attempts := v_attempts + 1;
    v_new_code := 'DOC-' || lpad(((floor(random() * 9000) + 1000)::integer)::text, 4, '0');
    IF EXISTS (SELECT 1 FROM public.doctor_profiles d2 WHERE d2.clinic_code = v_new_code) THEN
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

REVOKE ALL ON FUNCTION public.admin_approve_doctor(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.admin_approve_doctor(uuid) TO authenticated;

-- 6. Admin counts of active linked patients per doctor (zero-PHI).
CREATE OR REPLACE FUNCTION public.admin_get_doctor_patient_counts()
RETURNS TABLE (
  doctor_id uuid,
  patient_count bigint
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT dp.doctor_id, count(*)::bigint AS patient_count
  FROM public.doctor_patients dp
  WHERE private.is_admin()
    AND dp.status = 'active'
  GROUP BY dp.doctor_id;
$$;

REVOKE ALL ON FUNCTION public.admin_get_doctor_patient_counts() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_doctor_patient_counts() TO authenticated;

COMMIT;
