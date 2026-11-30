-- ==============================================================================
-- Document Rejection & Customer Resubmission Flow Migration
-- Target System: Tabaco City "AA" Slaughterhouse Management System
-- Date: 2026-11-30
--
-- Features:
-- 1. Adds rejected_documents, doc_rejection_reason, and doc_rejected_at to requests.
-- 2. Updates requests_update RLS & customer_cancel_request RPC to allow 'doc_rejected'.
-- 3. Adds atomic SECURITY DEFINER RPC `public.customer_resubmit_documents`
--    so customers can replace only the rejected document(s) and return the
--    request to 'approved' (Document Verification queue) without re-booking.
-- ==============================================================================

-- 1. Add document rejection tracking columns on public.requests
ALTER TABLE public.requests
    ADD COLUMN IF NOT EXISTS rejected_documents JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS doc_rejection_reason TEXT,
    ADD COLUMN IF NOT EXISTS doc_rejected_at TIMESTAMPTZ;

-- 2. Update requests_update RLS to include 'doc_rejected' for customer cancellation
DROP POLICY IF EXISTS "requests_update" ON public.requests;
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
                'doc_rejected',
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
                'doc_rejected',
                'rejected',
                'cancelled'
            )
        )
    );

-- 3. Update customer_cancel_request RPC to also allow cancelling a 'doc_rejected' request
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
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT r.id, r.user_id, r.status, r.customer_name, r.created_at
    INTO v_req
    FROM public.requests r
    WHERE r.id = p_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Request not found.');
    END IF;

    IF v_req.user_id IS DISTINCT FROM v_uid AND NOT public.is_staff() THEN
        RETURN jsonb_build_object('success', false, 'error', 'You do not have permission to cancel this request.');
    END IF;

    IF LOWER(COALESCE(v_req.status, '')) = 'cancelled' THEN
        RETURN jsonb_build_object('success', true, 'already_cancelled', true, 'request_id', p_request_id, 'status', 'cancelled');
    END IF;

    IF LOWER(COALESCE(v_req.status, '')) NOT IN (
        'pending', 'pending_intake', 'approved', 'doc_verified', 'doc_approved', 'doc_rejected'
    ) THEN
        RETURN jsonb_build_object('success', false, 'error', 'Cannot cancel: This request has already progressed beyond Document Verified.');
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM public.slaughter_inspection si WHERE si.request_id = p_request_id
    ) INTO v_has_inspection;

    IF v_has_inspection THEN
        RETURN jsonb_build_object('success', false, 'error', 'Cannot cancel: This request has already reached Slaughter Inspection.');
    END IF;

    UPDATE public.requests
    SET status = 'cancelled',
        cancellation_reason = v_reason,
        cancelled_at = v_now
    WHERE id = p_request_id;

    v_ref_no := 'REF-' || EXTRACT(YEAR FROM COALESCE(v_req.created_at, v_now))::INT || '-' || LPAD(v_req.id::TEXT, 3, '0');

    BEGIN
        INSERT INTO public.staff_notifications (type, title, message, reference_no, request_id, is_read)
        VALUES (
            'request_cancelled',
            'Request Cancelled by Customer',
            COALESCE(NULLIF(TRIM(v_req.customer_name), ''), 'Customer') || ' cancelled ' || v_ref_no || '. Reason: ' || v_reason,
            v_ref_no,
            p_request_id,
            false
        );
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    BEGIN
        INSERT INTO public.audit_logs (
            actor_id, actor_email, actor_name, actor_role, action, module, target_id, target_ref, details
        ) VALUES (
            v_uid,
            COALESCE((SELECT email FROM auth.users WHERE id = v_uid), ''),
            COALESCE(NULLIF(TRIM(v_req.customer_name), ''), 'Customer'),
            'Customer',
            'CUSTOMER_CANCELLED_REQUEST',
            'Receiving',
            p_request_id::TEXT,
            v_ref_no,
            jsonb_build_object('previous_status', v_req.status, 'reason', v_reason, 'cancelled_at', v_now)
        );
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    RETURN jsonb_build_object('success', true, 'request_id', p_request_id, 'reference_no', v_ref_no, 'status', 'cancelled', 'cancelled_at', v_now);
END;
$$;

-- 4. Atomic Customer Document Resubmission RPC
CREATE OR REPLACE FUNCTION public.customer_resubmit_documents(
    p_request_id BIGINT,
    p_docs JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_req RECORD;
    v_ref_no TEXT;
    v_now TIMESTAMPTZ := NOW();
    v_brgy TEXT;
    v_biz TEXT;
    v_own TEXT;
    v_vet TEXT;
BEGIN
    IF v_uid IS NULL THEN
        RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
    END IF;

    SELECT r.id, r.user_id, r.status, r.customer_name, r.created_at,
           r.barangay_certificate, r.business_permit, r.proof_of_ownership, r.vet_certificate
    INTO v_req
    FROM public.requests r
    WHERE r.id = p_request_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Request not found.');
    END IF;

    IF v_req.user_id IS DISTINCT FROM v_uid AND NOT public.is_staff() THEN
        RETURN jsonb_build_object('success', false, 'error', 'You do not have permission to update this request.');
    END IF;

    IF LOWER(COALESCE(v_req.status, '')) NOT IN ('doc_rejected', 'approved') THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'Document resubmission is only allowed while the request is under Document Verification.'
        );
    END IF;

    v_brgy := COALESCE(NULLIF(TRIM(p_docs->>'barangay_certificate'), ''), v_req.barangay_certificate);
    v_biz  := COALESCE(NULLIF(TRIM(p_docs->>'business_permit'), ''), v_req.business_permit);
    v_own  := COALESCE(NULLIF(TRIM(p_docs->>'proof_of_ownership'), ''), v_req.proof_of_ownership);
    v_vet  := COALESCE(NULLIF(TRIM(p_docs->>'vet_certificate'), ''), v_req.vet_certificate);

    UPDATE public.requests
    SET
        barangay_certificate = v_brgy,
        business_permit      = v_biz,
        proof_of_ownership   = v_own,
        vet_certificate      = v_vet,
        status               = 'approved',
        rejected_documents   = '[]'::jsonb,
        doc_rejection_reason = NULL,
        doc_rejected_at      = NULL
    WHERE id = p_request_id;

    v_ref_no := 'MI-' || EXTRACT(YEAR FROM COALESCE(v_req.created_at, v_now))::INT || '-' || LPAD(v_req.id::TEXT, 3, '0');

    BEGIN
        INSERT INTO public.staff_notifications (type, title, message, reference_no, request_id, is_read)
        VALUES (
            'doc_resubmitted',
            'Documents Resubmitted',
            COALESCE(NULLIF(TRIM(v_req.customer_name), ''), 'Customer') || ' resubmitted documents for ' || v_ref_no || ' — ready for re-verification.',
            v_ref_no,
            p_request_id,
            false
        );
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    BEGIN
        INSERT INTO public.audit_logs (
            actor_id, actor_email, actor_name, actor_role, action, module, target_id, target_ref, details
        ) VALUES (
            v_uid,
            COALESCE((SELECT email FROM auth.users WHERE id = v_uid), ''),
            COALESCE(NULLIF(TRIM(v_req.customer_name), ''), 'Customer'),
            'Customer',
            'CUSTOMER_RESUBMITTED_DOCUMENTS',
            'Document Verification',
            p_request_id::TEXT,
            v_ref_no,
            jsonb_build_object('resubmitted_keys', COALESCE(p_docs, '{}'::jsonb), 'resubmitted_at', v_now)
        );
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    RETURN jsonb_build_object(
        'success', true,
        'request_id', p_request_id,
        'reference_no', v_ref_no,
        'status', 'approved'
    );
END;
$$;

REVOKE ALL ON FUNCTION public.customer_cancel_request(BIGINT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.customer_cancel_request(BIGINT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.customer_resubmit_documents(BIGINT, JSONB) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.customer_resubmit_documents(BIGINT, JSONB) TO authenticated;

NOTIFY pgrst, 'reload schema';
