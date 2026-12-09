-- ==============================================================================
-- Privacy-Safe Daily Slaughterhouse Capacity Usage RPC (SOP Q4)
-- Target System: Tabaco City "AA" Slaughterhouse Management System
-- Date: 2026-12-02
--
-- Returns ONLY anonymous aggregate booked head counts for a given date
-- (no customer PII exposed) so mobile booking can display live remaining slots
-- and enforce daily slaughter capacity quotas under strict RLS.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.get_daily_capacity_usage(p_date DATE)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
DECLARE
    v_total   INT := 0;
    v_hog     INT := 0;
    v_cattle  INT := 0;
    v_carabao INT := 0;
    v_goat    INT := 0;
BEGIN
    SELECT
        COALESCE(SUM(COALESCE(r.animal_count, 1)), 0)::INT,
        COALESCE(SUM(CASE
            WHEN LOWER(COALESCE(r.livestock_type, '')) LIKE '%hog%'
              OR LOWER(COALESCE(r.livestock_type, '')) LIKE '%pig%'
              OR LOWER(COALESCE(r.livestock_type, '')) LIKE '%swine%'
            THEN COALESCE(r.animal_count, 1) ELSE 0 END), 0)::INT,
        COALESCE(SUM(CASE
            WHEN LOWER(COALESCE(r.livestock_type, '')) LIKE '%cattle%'
              OR LOWER(COALESCE(r.livestock_type, '')) LIKE '%cow%'
              OR LOWER(COALESCE(r.livestock_type, '')) LIKE '%bovine%'
            THEN COALESCE(r.animal_count, 1) ELSE 0 END), 0)::INT,
        COALESCE(SUM(CASE
            WHEN LOWER(COALESCE(r.livestock_type, '')) LIKE '%carabao%'
              OR LOWER(COALESCE(r.livestock_type, '')) LIKE '%cara%'
              OR LOWER(COALESCE(r.livestock_type, '')) LIKE '%buffalo%'
            THEN COALESCE(r.animal_count, 1) ELSE 0 END), 0)::INT,
        COALESCE(SUM(CASE
            WHEN LOWER(COALESCE(r.livestock_type, '')) LIKE '%goat%'
              OR LOWER(COALESCE(r.livestock_type, '')) LIKE '%sheep%'
              OR LOWER(COALESCE(r.livestock_type, '')) LIKE '%caprine%'
            THEN COALESCE(r.animal_count, 1) ELSE 0 END), 0)::INT
    INTO v_total, v_hog, v_cattle, v_carabao, v_goat
    FROM public.requests r
    WHERE (
            CASE
                WHEN r.preferred_date IS NOT NULL AND TRIM(r.preferred_date::TEXT) <> ''
                    THEN LEFT(TRIM(r.preferred_date::TEXT), 10)
                ELSE TO_CHAR(r.created_at AT TIME ZONE 'Asia/Manila', 'YYYY-MM-DD')
            END
          ) = TO_CHAR(p_date, 'YYYY-MM-DD')
      AND LOWER(COALESCE(r.status, '')) NOT IN ('cancelled', 'rejected');

    RETURN jsonb_build_object(
        'date', TO_CHAR(p_date, 'YYYY-MM-DD'),
        'total_booked', v_total,
        'hog_booked', v_hog,
        'cattle_booked', v_cattle,
        'carabao_booked', v_carabao,
        'goat_booked', v_goat
    );
END;
$$;

REVOKE ALL ON FUNCTION public.get_daily_capacity_usage(DATE) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_daily_capacity_usage(DATE) TO authenticated, anon;

NOTIFY pgrst, 'reload schema';
