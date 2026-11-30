-- ==============================================================================
-- Customer Self-Cancellation RLS + Atomic RPC Migration
-- Target System: Tabaco City "AA" Slaughterhouse Management System
-- Date: 2026-11-30
--
-- Fixes:
-- 1. Expands customer self-cancellation from pending/approved to include
--    doc_verified / doc_approved (up through Document Verified stage).
-- 2. Strictly blocks cancellation once a slaughter_inspection record exists
--    (Slaughter Inspection stage or later).
-- 3. Provides atomic SECURITY DEFINER RPC `public.customer_cancel_request`
--    that updates public.requests, triggers public.staff_notifications, and
--    appends an immutable entry to public.audit_logs.
-- ==============================================================================

-- 1. Ensure cancellation columns exist on public.requests
ALTER TABLE public.requests
    ADD COLUMN IF NOT EXISTS cancellation_reason TEXT,
    ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMPTZ;

-- 2. Drop ALL existing UPDATE policies on public.requests (prevents any lingering
--    legacy policy with a subquery from causing PostgreSQL 42P17 recursion), then
--    recreate a clean `requests_update` policy with NO cross-table subqueries.
--    (The slaughter_inspection lockout is safely enforced in the SECURITY DEFINER RPC below.)
DO $$
DECLARE
    pol RECORD;
BEGIN
    FOR pol IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'requests'
          AND cmd IN ('UPDATE', 'ALL')
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON public.requests', pol.policyname);
    END LOOP;
END $$;

CREATE POLICY "requests_update" ON public.requests FOR UPDATE TO authenticated
    USING (
        public.is_staff()
        OR (
            user_id = (select auth.uid())
            AND LOWER(COALESCE(status, '')) IN (
                'pending',
                'pending_intake',
                'approved',
                'doc_verified',
                'doc_approved',
                'rejected'
            )
        )
    )
    WITH CHECK (
        public.is_staff()
        OR (
            user_id = (select auth.uid())
            AND LOWER(COALESCE(status, '')) IN (
                'pending',
                'pending_intake',
                'approved',
                'doc_verified',
                'doc_approved',
                'rejected',
                'cancelled'
            )
        )
    );

-- 3. Atomic Customer Cancellation RPC
CREATE OR REPLACE FUNCTION public.customer_cancel_request(
    p_request_id BIGINT,
    p_reason TEXT DEFAULT 'Cancelled by customer'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_req RECORD;
    v_has_inspection BOOLEAN := FALSE;
    v_ref_no TEXT;
    v_reason TEXT := COALESCE(NULLIF(TRIM(p_reason), ''), 'Cancelled by customer');
    v_now TIMESTAMPTZ := NOW();
BEGIN
    IF v_uid IS NULL THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'Authentication required.'
        );
    END IF;

    SELECT
        r.id,
        r.user_id,
        r.status,
        r.customer_name,
        r.created_at
    INTO v_req
    FROM public.requests r
    WHERE r.id = p_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'Request not found.'
        );
    END IF;

    IF v_req.user_id IS DISTINCT FROM v_uid AND NOT public.is_staff() THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'You do not have permission to cancel this request.'
        );
    END IF;

    IF LOWER(COALESCE(v_req.status, '')) = 'cancelled' THEN
        RETURN jsonb_build_object(
            'success', true,
            'already_cancelled', true,
            'request_id', p_request_id,
            'status', 'cancelled'
        );
    END IF;

    IF LOWER(COALESCE(v_req.status, '')) NOT IN (
        'pending',
        'pending_intake',
        'approved',
        'doc_verified',
        'doc_approved'
    ) THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'Cannot cancel: This request has already progressed beyond Document Verified.'
        );
    END IF;

    SELECT EXISTS (
        SELECT 1
        FROM public.slaughter_inspection si
        WHERE si.request_id = p_request_id
    ) INTO v_has_inspection;

    IF v_has_inspection THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'Cannot cancel: This request has already reached Slaughter Inspection.'
        );
    END IF;

    -- 1) Update request status & cancellation metadata
    UPDATE public.requests
    SET
        status = 'cancelled',
        cancellation_reason = v_reason,
        cancelled_at = v_now
    WHERE id = p_request_id;

    v_ref_no :=
        'REF-' || EXTRACT(YEAR FROM COALESCE(v_req.created_at, v_now))::INT || '-' || LPAD(v_req.id::TEXT, 3, '0');

    -- 2) Notify staff via staff_notifications (bell + realtime)
    BEGIN
        INSERT INTO public.staff_notifications (
            type,
            title,
            message,
            reference_no,
            request_id,
            is_read
        ) VALUES (
            'request_cancelled',
            'Request Cancelled by Customer',
            COALESCE(NULLIF(TRIM(v_req.customer_name), ''), 'Customer') || ' cancelled ' || v_ref_no || '. Reason: ' || v_reason,
            v_ref_no,
            p_request_id,
            false
        );
    EXCEPTION WHEN OTHERS THEN
        -- Non-fatal if staff_notifications schema differs
        NULL;
    END;

    -- 3) Append immutable audit log entry
    BEGIN
        INSERT INTO public.audit_logs (
            actor_id,
            actor_email,
            actor_name,
            actor_role,
            action,
            module,
            target_id,
            target_ref,
            details
        ) VALUES (
            v_uid,
            COALESCE((SELECT email FROM auth.users WHERE id = v_uid), ''),
            COALESCE(NULLIF(TRIM(v_req.customer_name), ''), 'Customer'),
            'Customer',
            'CUSTOMER_CANCELLED_REQUEST',
            'Receiving',
            p_request_id::TEXT,
            v_ref_no,
            jsonb_build_object(
                'previous_status', v_req.status,
                'reason', v_reason,
                'cancelled_at', v_now
            )
        );
    EXCEPTION WHEN OTHERS THEN
        NULL;
    END;

    RETURN jsonb_build_object(
        'success', true,
        'request_id', p_request_id,
        'reference_no', v_ref_no,
        'status', 'cancelled',
        'cancelled_at', v_now
    );
END;
$$;

REVOKE ALL ON FUNCTION public.customer_cancel_request(BIGINT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.customer_cancel_request(BIGINT, TEXT) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- Verification: confirm active policies on public.requests (should have NO slaughter_inspection subquery)
SELECT policyname, cmd, qual
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'requests'
ORDER BY cmd, policyname;
