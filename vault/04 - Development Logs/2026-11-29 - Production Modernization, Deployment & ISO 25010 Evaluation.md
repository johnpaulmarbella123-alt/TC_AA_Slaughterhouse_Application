---
title: "2026-11-29 - Production Modernization, Deployment & ISO 25010 Evaluation"
category: "Development Log"
created: 2026-11-29
last_updated: 2026-11-29
tags:
  - dev-log
  - deployment
  - iso-25010
  - testing
  - capstone
---

# 2026-11-29 — Production Modernization, Deployment & ISO/IEC 25010:2023 Evaluation

## 1. Major System Upgrades & Fixes Completed (Nov 27–29, 2026)

### Backend, Security & Notifications (Supabase + Firebase)
- **Super Admin RBAC & Governance:** Deployed `is_super_admin()`, updated `is_admin()` (`public.profiles` + `auth.users` metadata), and added `super_admin_set_staff_password` RPC. Fixed RLS on `dealer_role_change_requests` and `deleted_customer_accounts`.
- **Database Normalization:** Added `first_name` / `last_name` columns to `public.profiles` with backfill, indexes, and auto-sync trigger preserving `display_name`.
- **Live Background Push Notifications (FCM v1):** Redeployed `send-push-notification` (`--no-verify-jwt`), added `register_user_push_token` RPC for multi-account Android devices, configured `FLUTTER_NOTIFICATION_CLICK` in `AndroidManifest.xml`, and verified live background push + Android launcher badge dot on physical devices.
- **1-Click NMIS Regulatory Email Dispatch:** Upgraded `send-nmic-report` Edge Function with Gmail SMTP (`nodemailer@6.9.16`) + Resend fallback to send legal-size NMIS PDF reports directly from Reports & Records.
- **Full Local Disaster Recovery Backup:** Built `scripts/backup_supabase.mjs` + `SUPABASE_BACKUP_AND_RESTORE_GUIDE.md`; completed snapshot `backups/supabase_backup_20261128_1600` (**430 rows across 16 tables, 38 migrations, 48/48 Storage files**).

### Admin Panel (`admin_panel` — Vercel Production)
- **Production URL:** `https://tcaa-slaughterhouse.vercel.app` (aliased at `https://web-ten-sooty-86.vercel.app`).
- **Rebrand & Persistent Branding:** Rebranded site title to **`TC "AA" Slaughterhouse`**, fixed `AppSettingsService` to load `appearance` from Supabase `system_settings` on startup, await cloud saves with loading/error feedback, and preserve admin-typed header subtitle capitalization.
- **Clickable Sidebar Logo & Title:** Clicking the logo or header title (expanded, collapsed, or mobile drawer) returns directly to the Dashboard.
- **Mobile-Responsive Admin UI:** Added responsive hero typography, compact login scaling, global mobile text scaling, and stacked mobile cards for Staff Accounts, Customer Accounts, and Illegal Slaughter Reports.
- **Operational & Integrity Fixes:**
  - **2-Calendar-Day Ante-Mortem Confinement:** Added `ConfinementScheduleHelper` (ending 8:00 AM) with countdown, clearance/condemnation gating, and Early Veterinary Override.
  - **Meat Releasing Guard:** Cleared stale representative fields and blocked submitting the direct customer as an Authorized Representative.
  - **Walk-In Foreign-Key & Clean Special Instructions:** Validated `matchedUserId` against `public.profiles` with safe fallback (eliminating `23503 requests_user_id_fkey`), saved empty `special_instruction` as `null`, and stripped legacy `[WALK_IN]`/`[PHONE:...]` tags from inspection/receiving UI.
  - **Inspection Outcomes Accuracy:** Tightened Dashboard **Passed Today** and **Condemned Today** to use actual inspection timestamps (`inspUpdatedAt ?? inspCreatedAt`) rather than payment/release dates.

### Mobile App (`mobile_app` — Android Release APK)
- **Release APK:** `mobile_app/build/app/outputs/flutter-apk/TC_AA_Slaughterhouse_App.apk` (`102.2 MB`, updated Nov 28, 2026).
- **UI & Workflow Refinements:**
  - Rounded animated dropdowns (`AnimatedSelectDropdown`) across booking and document selection.
  - Streamlined 2-option document upload bottom sheet (**Take Photo** and **Select from Gallery** only; removed `FilePicker` / Choose Files to block PDF/DOC uploads).
  - Real-time facility suspension booking block (`schedule_capacity.isOperational`) and instant Dealer Role Change live sync.
  - Clean outlined **Report Illegal Slaughter** button below **Our Service** on the Home tab (no dealer role required), with clickable PNP SMS (`2920`) and NMIS Call/Email actions.

---

## 2. Black-Box System Testing Summary

All **10 primary functional test cases (TC-01 through TC-10)** across the Mobile Customer Portal and Web Admin Panel achieved a **100% pass rate** against live Supabase PostgreSQL transactions prior to ISO/IEC 25010:2023 evaluation—covering RBAC authentication, suspended-facility booking blocks, ML Kit OCR document uploads, duplicate active marking prevention, 2-day ante-mortem confinement gating, post-mortem MIC generation, Xendit & cash billing reconciliation, authorized representative releasing guards, anonymous illegal slaughter escalation, and immutable audit logging.

---

## 3. ISO/IEC 25010:2023 Technical Evaluation (IT Professionals — *n* = 3 of 5 Target)

Source CSV: `ISO_IEC 25010_2023 Technical Evaluation - Tabaco City Slaughterhouse Management System.csv`
Evaluators so far (*n* = 3): 2 IT/CS Faculty Members & 1 Systems Analyst/Enterprise Architect (3–5+ years experience). All 3 (100%) selected *"Recommended with minor technical/operational refinements."*

| Quality Characteristic (ISO/IEC 25010:2023) | Items | Mean | Verbal Interpretation |
|---|:---:|:---:|:---:|
| **Compatibility (CO)** | CO1–CO2 | **4.50** | Strongly Agree / Highly Acceptable |
| **Flexibility (FL)** | FL1–FL2 | **4.50** | Strongly Agree / Highly Acceptable |
| **Interaction Capability (IC)** | IC1–IC3 | **4.44** | Strongly Agree / Highly Acceptable |
| **Security (SE)** | SE1–SE3 | **4.44** | Strongly Agree / Highly Acceptable |
| **Maintainability (MA)** | MA1–MA3 | **4.44** | Strongly Agree / Highly Acceptable |
| **Safety (SF)** | SF1–SF2 | **4.33** | Strongly Agree / Highly Acceptable |
| **Functional Suitability (FS)** | FS1–FS3 | **4.22** | Strongly Agree / Highly Acceptable |
| **Reliability (RE)** | RE1–RE3 | **4.11** | Agree / Acceptable |
| **Performance Efficiency (PE)** | PE1–PE3 | **4.00** | Agree / Acceptable |
| **Overall Composite Mean (24 Items)** | **All 9** | **4.32 / 5.00** | **Strongly Agree / Highly Acceptable** |

- **Top Items (5.00):** `IC2. Learnability & Operational Accessibility` (**5.00**), `SE1. Confidentiality & Access Governance (RBAC)` (**5.00**).
- **Lowest Item:** `PE1. Time Behaviour (Response Latency)` (**3.67**) — key optimization focus.
- **Next Step:** Re-run statistics once the remaining 2 IT professionals submit their evaluations (*n* = 5).
