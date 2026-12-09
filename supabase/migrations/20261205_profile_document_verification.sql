-- ============================================================================
-- Migration: 20261205_profile_document_verification.sql
-- Purpose:
--   1. Track profile-level document verification (`documents_verified`,
--      `documents_verified_at`) on `public.profiles` so customers whose role
--      documents (Barangay Certificate / Business Permit) were already verified
--      on their 1st transaction are fast-tracked directly from Receiving to
--      Slaughter & Inspection on 2nd+ bookings.
--   2. Backfill `documents_verified = true` for existing customers who already
--      have at least one verified / completed request.
-- ============================================================================

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS documents_verified boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS documents_verified_at timestamptz;

UPDATE public.profiles p
SET
  documents_verified = true,
  documents_verified_at = COALESCE(p.documents_verified_at, now())
WHERE EXISTS (
  SELECT 1
  FROM public.requests r
  WHERE r.user_id = p.id
    AND r.status IN (
      'doc_verified',
      'ante_mortem',
      'slaughtering',
      'post_mortem',
      'payment_pending',
      'paid',
      'out_for_delivery',
      'released',
      'completed'
    )
);
