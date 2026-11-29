-- ==============================================================================
-- Condemnation Slip Customer Acknowledgement & Inspector/Admin Bell Alert
-- Target System: Tabaco City "AA" Slaughterhouse Management System
-- Date: 2026-11-29
--
-- 1. Adds customer_acknowledged_at (TIMESTAMPTZ) to public.slaughter_inspection.
-- 2. Adds SECURITY DEFINER RPC public.acknowledge_condemnation_slip(p_request_id)
--    so authenticated mobile customers can safely acknowledge their condemnation
--    slip under strict RLS, concluding the operation and notifying Inspector & Admin.
-- ==============================================================================

ALTER TABLE public.slaughter_inspection
  ADD COLUMN IF NOT EXISTS customer_acknowledged_at TIMESTAMPTZ;

CREATE OR REPLACE FUNCTION public.acknowledge_condemnation_slip(p_request_id BIGINT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_req            RECORD;
  v_insp           RECORD;
  v_now            TIMESTAMPTZ := NOW();
  v_ref_no         TEXT;
  v_is_partial     BOOLEAN := FALSE;
  v_customer_label TEXT;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthorized: authentication required.';
  END IF;

  SELECT id, user_id, customer_name, livestock_type, animal_count, status
  INTO v_req
  FROM public.requests
  WHERE id = p_request_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Request % not found.', p_request_id;
  END IF;

  IF v_req.user_id IS DISTINCT FROM auth.uid() AND NOT public.is_staff() THEN
    RAISE EXCEPTION 'Forbidden: you cannot acknowledge another customer''s condemnation slip.';
  END IF;

  SELECT id, passed_count, customer_acknowledged_at
  INTO v_insp
  FROM public.slaughter_inspection
  WHERE request_id = p_request_id
  ORDER BY id DESC
  LIMIT 1;

  v_is_partial := COALESCE(v_insp.passed_count, 0) > 0;
  v_ref_no := 'MI-' || EXTRACT(YEAR FROM v_now)::INT::TEXT || '-' || LPAD(p_request_id::TEXT, 3, '0');
  v_customer_label := COALESCE(NULLIF(TRIM(v_req.customer_name), ''), 'Customer');

  IF v_insp.id IS NOT NULL THEN
    UPDATE public.slaughter_inspection
    SET
      customer_acknowledged_at = COALESCE(customer_acknowledged_at, v_now),
      process_stage = 'Operation Concluded'
    WHERE id = v_insp.id;
  END IF;

  -- For FULL condemnation only, ensure requests.status = 'condemned' (0 billing).
  -- For PARTIAL condemnation (passed_count > 0), keep active billing/releasing status for passed heads.
  IF NOT v_is_partial THEN
    UPDATE public.requests
    SET status = 'condemned'
    WHERE id = p_request_id
      AND LOWER(COALESCE(status, '')) NOT IN ('released', 'completed', 'paid');
  END IF;

  -- Notify Inspector & Admin bell (deduplicated per request & role)
  INSERT INTO public.staff_notifications (target_role, type, title, message, request_id, reference_no, dedup_key)
  SELECT
    role_name,
    'condemnation_acknowledged',
    'Condemnation Slip Acknowledged — ' || v_ref_no,
    v_customer_label || ' acknowledged the condemnation slip for ' ||
      COALESCE(v_req.animal_count, 1)::TEXT || ' head(s) ' ||
      COALESCE(v_req.livestock_type, 'Livestock') ||
      '. Operation concluded.',
    p_request_id,
    v_ref_no,
    'condemn_ack_' || p_request_id::TEXT || '_' || role_name
  FROM UNNEST(ARRAY['Inspector', 'Admin']) AS role_name
  WHERE NOT EXISTS (
    SELECT 1 FROM public.staff_notifications sn
    WHERE sn.dedup_key = 'condemn_ack_' || p_request_id::TEXT || '_' || role_name
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'request_id', p_request_id,
    'reference_no', v_ref_no,
    'customer_acknowledged_at', COALESCE(v_insp.customer_acknowledged_at, v_now),
    'is_partial', v_is_partial
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.acknowledge_condemnation_slip(BIGINT) TO authenticated;
