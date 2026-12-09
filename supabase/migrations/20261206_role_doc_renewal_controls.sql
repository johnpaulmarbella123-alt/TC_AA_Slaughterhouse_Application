-- ============================================================================
-- Migration: 20261206_role_doc_renewal_controls.sql
-- Purpose:
--   1. Support permanent profile-level Role Documents (Barangay Certificate /
--      Business Permit) that customers do not re-submit on every booking.
--   2. Enable Admin-mandated per-customer or global document renewal controls.
-- ============================================================================

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS role_doc_renewal_required boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS role_doc_renewal_reason text,
  ADD COLUMN IF NOT EXISTS role_document_updated_at timestamptz;

UPDATE public.profiles
SET role_document_updated_at = COALESCE(role_document_updated_at, documents_verified_at, created_at, now())
WHERE role_document_url IS NOT NULL AND TRIM(role_document_url) <> '';
