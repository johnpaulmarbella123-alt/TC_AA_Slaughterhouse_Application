---
title: "High-Level System Architecture"
category: "Architecture"
created: 2026-09-26
last_updated: 2026-11-29
tags:
  - architecture
  - macro-system
  - flutter
  - supabase
  - xendit
  - fcm
  - vercel
---

# High-Level System Architecture

The **Tabaco City "AA" Slaughterhouse Management System** (`TC "AA" Slaughterhouse`) is a distributed, multi-client, cloud-synchronized municipal platform engineered to regulate, automate, and monitor livestock slaughtering operations within the jurisdiction of the City Government of Tabaco, Albay, Philippines.

The production architecture comprises four primary tiers:
1. **Client Applications (Flutter Multiplatform)**:
   - **Mobile Customer Portal** (`mobile_app`, signed Android APK `TC_AA_Slaughterhouse_App.apk`) for backyard farmers, regular meat dealers, and citizens.
   - **Web Admin Panel** (`admin_panel`, responsive Flutter Web SPA hosted on **Vercel** at `https://tcaa-slaughterhouse.vercel.app`) for Super Admin, Admin, Clerk, and Meat Inspector roles.
2. **Cloud Backend & Data Tier (Supabase BaaS)**: PostgreSQL database (16 core tables with strict Row-Level Security), GoTrue Auth, Storage buckets, and Realtime WebSocket broadcasting (`AdminRealtimeHub`).
3. **Serverless Edge Compute (Supabase Edge Functions — Deno)**: 5 Edge Functions handling online payment checkout, background push alerts, 1-click NMIS regulatory PDF dispatch, and walk-in SMS messaging.
4. **External Gateways & On-Device Intelligence**: **Xendit** payment gateway (GCash, Maya, GrabPay, Card), **Firebase Cloud Messaging (FCM v1)**, **Gmail SMTP / Resend**, **SMS Gateway**, and **Google ML Kit** on-device OCR pre-verification.

---

## Architectural Topology Diagram

```mermaid
flowchart TB
    subgraph ClientTier["Client Applications (Flutter)"]
        MA["Flutter Mobile App (Android APK)\nBackyard Farmers & Meat Dealers\n• Booking, Tracking & ML Kit OCR\n• Xendit Checkout & Illegal Slaughter Reports"]
        AP["Flutter Web Admin Panel (Vercel)\nSuper Admin • Admin • Clerk • Inspector\n• Receiving, Verification & Inspection\n• Cashiering, Releasing & NMIS Reports"]
    end

    subgraph SupabaseCloud["Supabase Cloud BaaS"]
        Auth["Supabase Auth\nEmail/Password & Google Sign-In"]
        Postgres[("PostgreSQL + RLS\n16 Core Tables & Security RPCs")]
        Storage["Supabase Storage\nCertificates, Permits & Evidence Photos"]
        Realtime["Supabase Realtime\nWebSocket Live Sync"]
    end

    subgraph EdgeRuntime["Supabase Edge Functions (Deno)"]
        EF_Pay["create-gcash-payment"]
        EF_Push["send-push-notification"]
        EF_NMIS["send-nmic-report"]
        EF_SMS["send-walkin-sms / receive-walkin-sms"]
    end

    subgraph ExternalServices["External Gateways"]
        Xendit["Xendit Payment Gateway\nGCash • Maya • GrabPay • Card"]
        FCM["Firebase Cloud Messaging (FCM v1)\nBackground Push & Launcher Badge"]
        SMTP["Gmail SMTP / Resend\nDirect NMIS PDF Reporting"]
        SMS["SMS Gateway\nWalk-In Customer Alerts"]
    end

    MA <-->|"REST / HTTPS"| Auth
    MA <-->|"REST / RLS"| Postgres
    MA <-->|"WebSocket"| Realtime
    MA <-->|"HTTPS Upload"| Storage

    AP <-->|"REST / HTTPS"| Auth
    AP <-->|"REST / RLS"| Postgres
    AP <-->|"WebSocket"| Realtime
    AP <-->|"HTTPS Read/Upload"| Storage

    MA --> EF_Pay
    AP --> EF_Push
    AP --> EF_NMIS
    AP --> EF_SMS

    EF_Pay <--> Xendit
    EF_Push --> FCM --> MA
    EF_NMIS --> SMTP
    EF_SMS <--> SMS
    EF_Pay --> Postgres
    EF_SMS --> Postgres
```

---

## Architectural Component Matrix

| Tier | Technology | Component Name | Primary Responsibility |
| :--- | :--- | :--- | :--- |
| **Mobile Client** | Flutter 3.11+ / Dart | `tc_aa_slaughterhouse` (`TC_AA_Slaughterhouse_App.apk`) | Customer booking, camera/gallery permit uploads with ML Kit OCR pre-check, live slaughter & 2-day confinement tracking, Xendit checkout, anonymous illegal slaughter reporting |
| **Admin Client** | Flutter Web / Vercel | `admin_panel` (`tcaa-slaughterhouse.vercel.app`) | Responsive management console with 4 staff roles (Super Admin, Admin, Clerk, Inspector), receiving & walk-in intake, document verification, ante-/post-mortem inspection & MIC, cashiering, releasing, NMIS reports, settings |
| **Database** | PostgreSQL (Supabase) | `TCAASlaughterhouse DB` | 16 core tables, relational integrity, `SECURITY DEFINER` RBAC helpers (`is_super_admin`, `is_admin`, `is_staff`), audit logging, normalized `first_name`/`last_name` profiles |
| **Authentication** | Supabase Auth | `GoTrue Auth` | Email/Password & Google Sign-In, JWT session management, Super Admin password reset RPC (`super_admin_set_staff_password`) |
| **File Storage** | Supabase Storage (S3 API) | `Storage Buckets` | Persistent storage for Barangay Certificates, Business Permits, Proof of Ownership, Vet Health Certificates, illegal slaughter evidence, and avatars |
| **Serverless Edge** | Deno TypeScript | 5 Supabase Edge Functions | `create-gcash-payment` (Xendit), `send-push-notification` (FCM v1), `send-nmic-report` (Gmail SMTP), `send-walkin-sms`, `receive-walkin-sms` |
| **Payment Gateway** | Xendit API | `Xendit Invoices` | Cashless online checkout (GCash, Maya, GrabPay, Card) reconciled alongside over-the-counter cash drawer payments |
| **Push Alerts** | Firebase (FCM v1) | `tc-aa-slaughterhouse` | Background push notifications, tap-to-open navigation, Android launcher badge dot, multi-account token registration RPC |
| **Reporting & Backup** | Dart `pdf` + Node.js | `ReportPdfGenerator` & `backup_supabase.mjs` | Legal-size NMIS Daily Production Report PDFs with 1-click email dispatch + full local DB/migration/storage disaster recovery snapshots |

---

## Cross-System Interaction Patterns

1. **Intake to Completion Data Pipeline**:
   - Requests originate from customers on `mobile_app` or walk-in entries on `admin_panel` (with validated `profiles` foreign-key fallback and `null` empty special instructions).
   - Staff advance records through Receiving, Document Verification, Ante-/Post-Mortem Inspection (including 2-calendar-day confinement ending at 8:00 AM and Separate Facility emergency slaughter), Payment, and Meat Releasing (Owner or Authorized Representative).
2. **Real-Time Synchronization & Push Notification Dispatch**:
   - `AdminRealtimeHub` and mobile Realtime listeners keep queues, facility operational status (`schedule_capacity.isOperational`), and dealer role switches synchronized live.
   - Key state transitions invoke `send-push-notification` (FCM v1) for background mobile delivery and launcher badges, or `send-walkin-sms` for walk-in customers.
3. **Decoupled Financial & Regulatory Execution**:
   - Online checkout invokes `create-gcash-payment` with server-side Xendit secrets.
   - One-click NMIS reporting invokes `send-nmic-report` via Gmail SMTP with the generated legal-size PDF report attached.

---

## Related Knowledge Links
- [[End-to-End Workflow State Machine]]
- [[Flutter Mobile App Architecture]]
- [[Flutter Admin Panel Architecture]]
- [[Supabase Backend & Edge Runtime]]
- [[Master Entity Relationship Diagram (ERD)]]
- [[2026-11-29 - Production Modernization, Deployment & ISO 25010 Evaluation]]
