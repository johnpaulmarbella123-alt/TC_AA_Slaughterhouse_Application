-- ==============================================================================
-- Super Admin Staff Provisioning & Role Sync RPCs (auth.users + public.profiles)
-- Target System: Tabaco City "AA" Slaughterhouse Management System
-- Date: 2026-11-29
--
-- 1. public.super_admin_create_staff_account(p_email, p_password, p_full_name, p_role)
--    Creates (or updates) a staff account directly in auth.users, auth.identities,
--    and public.profiles with role = 'admin' | 'clerk' | 'inspector' and zero
--    GoTrue NULL-token or email rate-limit issues.
-- 2. public.super_admin_update_staff_role(p_target_email, p_new_role)
--    Keeps public.profiles.role and auth.users.raw_user_meta_data->>'role' synced
--    whenever the Super Admin changes a staff member's role dropdown.
-- ==============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE OR REPLACE FUNCTION public.super_admin_create_staff_account(
  p_email     TEXT,
  p_password  TEXT,
  p_full_name TEXT,
  p_role      TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_clean_email TEXT;
  v_clean_name  TEXT;
  v_role        TEXT;
  v_first_name  TEXT;
  v_last_name   TEXT;
  v_uid         UUID;
  v_now         TIMESTAMPTZ := NOW();
  v_instance_id UUID := '00000000-0000-0000-0000-000000000000'::uuid;
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Forbidden: Only Super Admin can provision staff accounts.';
  END IF;

  v_clean_email := LOWER(TRIM(COALESCE(p_email, '')));
  v_clean_name  := TRIM(COALESCE(p_full_name, ''));
  v_role        := LOWER(TRIM(COALESCE(p_role, '')));

  IF v_clean_email = '' THEN
    RAISE EXCEPTION 'Staff email is required.';
  END IF;
  IF LENGTH(COALESCE(p_password, '')) < 6 THEN
    RAISE EXCEPTION 'Staff password must be at least 6 characters.';
  END IF;
  IF v_role NOT IN ('admin', 'clerk', 'inspector') THEN
    RAISE EXCEPTION 'Invalid staff role "%". Allowed roles: admin, clerk, inspector.', v_role;
  END IF;

  IF v_clean_name = '' THEN
    v_clean_name := SPLIT_PART(v_clean_email, '@', 1);
  END IF;

  IF POSITION(' ' IN v_clean_name) > 0 THEN
    v_first_name := TRIM(SPLIT_PART(v_clean_name, ' ', 1));
    v_last_name  := TRIM(SUBSTRING(v_clean_name FROM POSITION(' ' IN v_clean_name) + 1));
  ELSE
    v_first_name := v_clean_name;
    v_last_name  := '';
  END IF;

  -- Check if auth.users row already exists
  SELECT id INTO v_uid
  FROM auth.users
  WHERE LOWER(email) = v_clean_email
  LIMIT 1;

  IF v_uid IS NULL THEN
    v_uid := gen_random_uuid();

    INSERT INTO auth.users (
      instance_id,
      id,
      aud,
      role,
      email,
      encrypted_password,
      email_confirmed_at,
      raw_app_meta_data,
      raw_user_meta_data,
      created_at,
      updated_at,
      confirmation_token,
      recovery_token,
      email_change,
      email_change_token_new
    ) VALUES (
      v_instance_id,
      v_uid,
      'authenticated',
      'authenticated',
      v_clean_email,
      extensions.crypt(p_password, extensions.gen_salt('bf')),
      v_now,
      jsonb_build_object('provider', 'email', 'providers', jsonb_build_array('email')),
      jsonb_build_object('full_name', v_clean_name, 'display_name', v_clean_name, 'role', v_role),
      v_now,
      v_now,
      '',
      '',
      '',
      ''
    );

    INSERT INTO auth.identities (
      id,
      user_id,
      provider_id,
      identity_data,
      provider,
      last_sign_in_at,
      created_at,
      updated_at
    ) VALUES (
      gen_random_uuid(),
      v_uid,
      v_uid::text,
      jsonb_build_object('sub', v_uid::text, 'email', v_clean_email, 'email_verified', TRUE),
      'email',
      v_now,
      v_now,
      v_now
    );
  ELSE
    UPDATE auth.users
    SET
      encrypted_password     = extensions.crypt(p_password, extensions.gen_salt('bf')),
      email_confirmed_at     = COALESCE(email_confirmed_at, v_now),
      raw_user_meta_data     = COALESCE(raw_user_meta_data, '{}'::jsonb) ||
                               jsonb_build_object('full_name', v_clean_name, 'display_name', v_clean_name, 'role', v_role),
      confirmation_token     = COALESCE(confirmation_token, ''),
      recovery_token         = COALESCE(recovery_token, ''),
      email_change           = COALESCE(email_change, ''),
      email_change_token_new = COALESCE(email_change_token_new, ''),
      updated_at             = v_now
    WHERE id = v_uid;
  END IF;

  -- Upsert into public.profiles with explicit role ('admin' | 'clerk' | 'inspector')
  INSERT INTO public.profiles (id, email, display_name, first_name, last_name, role, is_active, created_at)
  VALUES (v_uid, v_clean_email, v_clean_name, v_first_name, v_last_name, v_role, TRUE, v_now)
  ON CONFLICT (id) DO UPDATE
  SET
    email        = EXCLUDED.email,
    display_name = EXCLUDED.display_name,
    first_name   = EXCLUDED.first_name,
    last_name    = EXCLUDED.last_name,
    role         = EXCLUDED.role,
    is_active    = TRUE;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'id', v_uid,
    'email', v_clean_email,
    'display_name', v_clean_name,
    'role', v_role
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.super_admin_create_staff_account(TEXT, TEXT, TEXT, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.super_admin_update_staff_role(
  p_target_email TEXT,
  p_new_role     TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_clean_email TEXT;
  v_role        TEXT;
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Forbidden: Only Super Admin can update staff roles.';
  END IF;

  v_clean_email := LOWER(TRIM(COALESCE(p_target_email, '')));
  v_role        := LOWER(TRIM(COALESCE(p_new_role, '')));

  IF v_role NOT IN ('admin', 'clerk', 'inspector') THEN
    RAISE EXCEPTION 'Invalid staff role "%". Allowed roles: admin, clerk, inspector.', v_role;
  END IF;

  UPDATE public.profiles
  SET role = v_role
  WHERE LOWER(email) = v_clean_email;

  UPDATE auth.users
  SET raw_user_meta_data = COALESCE(raw_user_meta_data, '{}'::jsonb) || jsonb_build_object('role', v_role),
      updated_at = NOW()
  WHERE LOWER(email) = v_clean_email;

  RETURN TRUE;
END;
$$;

GRANT EXECUTE ON FUNCTION public.super_admin_update_staff_role(TEXT, TEXT) TO authenticated;
