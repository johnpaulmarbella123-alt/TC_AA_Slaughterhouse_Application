-- ==============================================================================
-- Super Admin Permanent Staff Account Deletion RPC & GoTrue NULL-Token Repair
-- Target System: Tabaco City "AA" Slaughterhouse Management System
-- Date: 2026-11-29
--
-- 1. Creates SECURITY DEFINER RPC public.super_admin_delete_staff_account(p_target_email)
--    so Super Admin deletions permanently remove the staff user from both
--    public.profiles and auth.users while preserving historical requests/payments.
-- 2. Repairs any NULL string token columns in auth.users (confirmation_token,
--    recovery_token, email_change, email_change_token_new) that cause GoTrue
--    "Database error querying schema" on sign-in.
-- ==============================================================================

-- 1. Repair NULL string token columns in auth.users (safe no-op if already non-null)
UPDATE auth.users
SET
  confirmation_token     = COALESCE(confirmation_token, ''),
  recovery_token         = COALESCE(recovery_token, ''),
  email_change           = COALESCE(email_change, ''),
  email_change_token_new = COALESCE(email_change_token_new, '')
WHERE
  confirmation_token IS NULL
  OR recovery_token IS NULL
  OR email_change IS NULL
  OR email_change_token_new IS NULL;

-- 2. Super Admin-only permanent staff deletion RPC
CREATE OR REPLACE FUNCTION public.super_admin_delete_staff_account(p_target_email TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_clean_email      TEXT;
  v_auth_uid         UUID;
  v_profile_uid      UUID;
  v_target_uid       UUID;
  v_deleted_auth     BOOLEAN := FALSE;
  v_deleted_profile  BOOLEAN := FALSE;
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Forbidden: Only Super Admin can permanently delete staff accounts.';
  END IF;

  v_clean_email := LOWER(TRIM(COALESCE(p_target_email, '')));
  IF v_clean_email = '' THEN
    RAISE EXCEPTION 'Target staff email is required.';
  END IF;

  -- Protect primary Super Admin account from accidental deletion
  IF v_clean_email = 'tcaaslaughterhouse@gmail.com' THEN
    RAISE EXCEPTION 'Forbidden: The primary Super Admin account cannot be deleted.';
  END IF;

  SELECT id INTO v_auth_uid
  FROM auth.users
  WHERE LOWER(email) = v_clean_email
  LIMIT 1;

  SELECT id INTO v_profile_uid
  FROM public.profiles
  WHERE LOWER(email) = v_clean_email
  LIMIT 1;

  v_target_uid := COALESCE(v_auth_uid, v_profile_uid);

  -- Prevent self-deletion
  IF v_target_uid IS NOT NULL AND v_target_uid = auth.uid() THEN
    RAISE EXCEPTION 'Forbidden: You cannot delete your own currently active account.';
  END IF;

  -- Safely detach historical operational records so slaughterhouse history is preserved
  IF v_target_uid IS NOT NULL THEN
    UPDATE public.requests
    SET user_id = NULL
    WHERE user_id = v_target_uid;

    UPDATE public.payments
    SET user_id = NULL
    WHERE user_id = v_target_uid;

    DELETE FROM public.user_push_tokens
    WHERE user_id = v_target_uid;

    DELETE FROM public.notifications
    WHERE user_id = v_target_uid;

    DELETE FROM public.dealer_role_change_requests
    WHERE user_id = v_target_uid;
  END IF;

  -- Delete from public.profiles
  DELETE FROM public.profiles
  WHERE LOWER(email) = v_clean_email
     OR (v_target_uid IS NOT NULL AND id = v_target_uid);
  IF FOUND THEN
    v_deleted_profile := TRUE;
  END IF;

  -- Delete from auth schema (sessions, refresh tokens, identities, user)
  IF v_auth_uid IS NOT NULL THEN
    DELETE FROM auth.refresh_tokens WHERE user_id = v_auth_uid::TEXT;
    DELETE FROM auth.sessions WHERE user_id = v_auth_uid;
    DELETE FROM auth.identities WHERE user_id = v_auth_uid;
    DELETE FROM auth.users WHERE id = v_auth_uid;
    IF FOUND THEN
      v_deleted_auth := TRUE;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'email', v_clean_email,
    'deleted_profile', v_deleted_profile,
    'deleted_auth_user', v_deleted_auth
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.super_admin_delete_staff_account(TEXT) TO authenticated;
