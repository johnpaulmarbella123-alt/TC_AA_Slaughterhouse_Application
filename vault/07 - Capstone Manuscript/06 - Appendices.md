---
title: "Appendices and Curriculum Vitae - Operation Management Application for AA Slaughterhouse of Tabaco City"
category: "Capstone Manuscript"
format: "IMRaD"
section: "APPENDICES"
last_updated: 2026-11-25
tags:
  - capstone
  - imrad
  - appendices
---

# APPENDICES

## Appendix A: Communication Letter

```
POLYTECHNIC INSTITUTE OF TABACO
College of Computer Studies
100 Panal, Tabaco City, Albay, Philippines

September 15, 2025

DR. KIM RONAN ROMEO
City Veterinarian / Slaughterhouse Administrator
Tabaco City "AA" Slaughterhouse
Zone 5 San Carlos, Tabaco City, Albay

Dear Dr. Romeo:

Warm Christian Greetings!

The undersigned are fourth-year Bachelor of Science in Information Technology (BSIT) students at the Polytechnic Institute of Tabaco. In partial fulfillment of the requirements for the degree, we are conducting a capstone research project titled:

"OPERATION MANAGEMENT APPLICATION FOR AA SLAUGHTERHOUSE OF TABACO CITY"

In this regard, we respectfully request permission to conduct on-site interviews, observe livestock receiving and meat inspection workflows, review sample archival documents (inspection records, receipts, production forms), and evaluate the proposed mobile and web management application with your designated staff, meat inspectors, and meat dealer clients.

All data collected will be handled with the utmost confidentiality in accordance with Republic Act No. 10173 (Data Privacy Act of 2012) and will be used strictly for academic research and software enhancement purposes.

We anticipate your favorable response and support toward the digital modernization of the Tabaco City Slaughterhouse.

Respectfully yours,

MELCH JOHN PAUL B. MARBELLA
Lead Researcher / Systems Analyst

ANDRIE B. BARASONA
Fullstack Developer

JONATHAN M. BINO
QA & Documentation Specialist

RECOMMENDING APPROVAL:

TOM JUSTINE B. MILITANTE, MPM
Capstone Project Coordinator / Adviser

APPROVED:

DR. KIM RONAN ROMEO
City Veterinarian, Tabaco City Slaughterhouse
```

---

---

## Appendix B: Data Dictionary

### 1. Table: `requests` (Slaughter Intake Bookings)

| Field Name | Data Type | Key / Nullable | Description |
| :--- | :--- | :---: | :--- |
| `id` | `BIGINT` | `PK / Not Null` | Unique intake transaction identifier |
| `user_id` | `UUID` | `FK / Nullable` | References `profiles.id` (Client identity) |
| `customer_name` | `VARCHAR(255)` | `Not Null` | Full legal name of livestock owner / dealer |
| `contact_number` | `VARCHAR(50)` | `Nullable` | Mobile phone contact number |
| `address` | `TEXT` | `Nullable` | Origin farm / residential barangay address |
| `request_type` | `VARCHAR(50)` | `Not Null` | Intake category: `'barangay'` or `'market'` |
| `livestock_type` | `VARCHAR(50)` | `Not Null` | Species: `'hog'`, `'cattle'`, `'carabao'`, `'goat'` |
| `animal_count` | `INTEGER` | `Not Null` | Total head count of livestock batch |
| `live_weight` | `NUMERIC(8,2)` | `Nullable` | Live animal weight recorded upon arrival (kg) |
| `preferred_date` | `DATE` | `Not Null` | Scheduled date for slaughter processing |
| `status` | `VARCHAR(50)` | `Not Null` | Lifecycle state (`pending`, `approved`, `doc_verified`, `slaughter_started`, `releasable`, `payment_pending`, `paid`, `completed`, `cancelled`) |
| `health_cert_url` | `VARCHAR(1000)`| `Nullable` | Supabase storage link to Veterinary Health Cert |
| `shipping_permit_url`| `VARCHAR(1000)`| `Nullable` | Storage link to Livestock Shipping Permit |
| `barangay_clearance_url`| `VARCHAR(1000)`| `Nullable` | Storage link to Barangay Clearance |
| `created_at` | `TIMESTAMPTZ` | `Not Null` | Timestamp of booking creation |
| `released_at` | `TIMESTAMPTZ` | `Nullable` | Timestamp when dressed meat exited the abattoir |

---

	### 2. Table: `slaughter_inspection` (Veterinary Clinical Records)

| Field Name | Data Type | Key / Nullable | Description |
| :--- | :--- | :---: | :--- |
| `id` | `BIGINT` | `PK / Not Null` | Unique inspection record identifier |
| `request_id` | `BIGINT` | `FK / Unique / Not Null` | Unique 1-to-1 reference to `requests.id` |
| `anti_mortem` | `VARCHAR(50)` | `Nullable` | Ante-mortem clinical status: `'Passed'`, `'Suspect'`, `'Failed'` |
| `process_stage` | `VARCHAR(50)` | `Nullable` | Stage: `'Stunning'`, `'Bleeding'`, `'Scalding'`, `'Evisceration'`, `'Passed'`, `'Condemned'` |
| `post_mortem` | `VARCHAR(50)` | `Nullable` | Post-mortem status: `'Passed'`, `'Condemned'`, `'Retained'` |
| `carcass_weight` | `NUMERIC(8,2)` | `Nullable` | Net dressed weight in kg (used for fee calculation) |
| `inspector_name` | `VARCHAR(255)` | `Nullable` | Certifying NMIS Meat Inspector name & license |
| `process_notes` | `TEXT` | `Nullable` | General veterinary observations & remarks |
| `condemnation_reason`| `TEXT` | `Nullable` | Pathological diagnosis if condemned |
| `veterinary_findings`| `TEXT` | `Nullable` | Clinical notes for legal condemnation certificates |
| `created_at` | `TIMESTAMPTZ` | `Not Null` | Timestamp of inspection initiation |
| `updated_at` | `TIMESTAMPTZ` | `Nullable` | Timestamp of last inspection modification |

---

### 3. Table: `payments` (Billing Invoices & Receipts)

| Field Name | Data Type | Key / Nullable | Description |
| :--- | :--- | :---: | :--- |
| `id` | `BIGINT` | `PK / Not Null` | Unique invoice transaction identifier |
| `request_id` | `BIGINT` | `FK / Not Null` | References `requests.id` |
| `amount` | `NUMERIC(10,2)`| `Not Null` | Total assessed municipal fee (₱ PHP) |
| `balance` | `NUMERIC(10,2)`| `Not Null` | Remaining balance due (₱0.00 upon clearance) |
| `payment_method` | `VARCHAR(50)` | `Nullable` | Settlement channel: `'Cash'`, `'GCash'` |
| `status` | `VARCHAR(50)` | `Not Null` | Settlement status: `'pending'`, `'paid'`, `'cancelled'` |
| `receipt_number` | `VARCHAR(100)` | `Nullable` | Official Slaughterhouse Receipt (`RCP-YYYY-XXX`) |
| `transaction_ref`| `VARCHAR(255)` | `Nullable` | Xendit Invoice ID (`xnd_...`) or e-wallet transaction reference |
| `payment_date` | `TIMESTAMPTZ` | `Nullable` | Timestamp of confirmed payment |
| `created_at` | `TIMESTAMPTZ` | `Not Null` | Timestamp of fee assessment calculation |

---

### 4. Table: `profiles` (User Profiles & Roles)

| Field Name | Data Type | Key / Nullable | Description |
| :--- | :--- | :---: | :--- |
| `id` | `UUID` | `PK / Not Null` | Matches `auth.users.id` |
| `full_name` | `VARCHAR(255)` | `Nullable` | Full legal name of user |
| `phone_number` | `VARCHAR(50)` | `Nullable` | Contact phone number |
| `address` | `TEXT` | `Nullable` | Physical address / barangay |
| `role` | `VARCHAR(50)` | `Not Null` | User role: `'client'`, `'admin'`, `'inspector'`, `'cashier'` |
| `avatar_url` | `VARCHAR(1000)`| `Nullable` | URL to profile picture in `avatars` bucket |
| `created_at` | `TIMESTAMPTZ` | `Not Null` | Account registration timestamp |

---

		### 5. Table: `reports` (Illegal Slaughter Whistleblower Reports)

| Field Name | Data Type | Key / Nullable | Description |
| :--- | :--- | :---: | :--- |
| `id` | `BIGINT` | `PK / Not Null` | Unique whistleblower report identifier |
| `user_id` | `UUID` | `FK / Nullable` | Whistleblower identity (Null if anonymous) |
| `incident_type` | `VARCHAR(100)` | `Not Null` | Violation type (e.g. *Illegal Slaughter*, *Hot Meat*) |
| `description` | `TEXT` | `Not Null` | Narrative details of incident |
| `location_address` | `TEXT` | `Not Null` | Physical address or landmark in Tabaco City |
| `latitude` | `DOUBLE PRECISION`| `Nullable` | GPS latitude coordinate |
| `longitude` | `DOUBLE PRECISION`| `Nullable` | GPS longitude coordinate |
| `evidence_photo_url`| `VARCHAR(1000)`| `Nullable` | Storage URL to photo evidence in `report-evidence` |
| `status` | `VARCHAR(50)` | `Not Null` | Status (`Mobile Submissions`, `Under Investigation`, `Resolved`) |
| `investigator_notes`| `TEXT` | `Nullable` | Veterinary enforcement notes and actions |
| `created_at` | `TIMESTAMPTZ` | `Not Null` | Submission timestamp |

---

### 2. Table: `slaughter_inspection` (Ante-Mortem, Post-Mortem & Condemnation Records)

| Field Name | Data Type | Constraint | Description |
| :--- | :--- | :--- | :--- |
| `id` | `UUID` | `PRIMARY KEY` | Unique inspection record identifier. |
| `request_id` | `BIGINT` | `FOREIGN KEY -> requests.id` | Links clinical inspection findings to the parent slaughter lot. |
| `anti_mortem` | `TEXT` | `NOT NULL` | Live animal inspection status (`Passed`, `Suspect`, `Failed`). |
| `post_mortem` | `TEXT` | `NULLABLE` | Dressed carcass inspection status (`Passed`, `Partial Condemnation`, `Condemned`). |
| `carcass_weight` | `NUMERIC(10,2)` | `DEFAULT 0` | Certified dressed carcass weight in kilograms from calibrated scale. |
| `process_stage` | `TEXT` | `NULLABLE` | Live slaughter-line tracking stage (`Stunning`, `Scalding`, `Evisceration`, `Weighing`, `Completed`). |
| `condemnation_slip_no` | `TEXT` | `NULLABLE` | Formal condemnation slip reference (`CS-YYYY-####`) when parts or whole carcass are condemned. |
| `condemnation_type` | `TEXT` | `NULLABLE` | `Partial Condemnation` or `Whole Condemnation`. |
| `condemned_part` | `TEXT` | `NULLABLE` | Specific organ or carcass portion condemned (e.g., Liver, Lungs, Whole Carcass). |
| `condemned_weight` | `NUMERIC(10,2)` | `DEFAULT 0` | Weight (kg) of condemned meat/organs ordered for incineration. |
| `condemnation_reason` | `TEXT` | `NULLABLE` | Veterinary pathology diagnosis justifying condemnation. |
| `inspector_name` | `TEXT` | `NULLABLE` | Accredited NMIS meat inspector who certified the examination. |
| `created_at` | `TIMESTAMPTZ` | `DEFAULT NOW()` | Inspection timestamp. |

### 5. Additional Billing Columns on `payments`

| Field Name        | Data Type       | Constraint | Description                                                                         |
| :---------------- | :-------------- | :--------- | :---------------------------------------------------------------------------------- |
| `amount_tendered` | `NUMERIC(10,2)` | `NULLABLE` | Exact cash amount handed by the customer at the cashiering counter or on pickup.    |
| `change_amount`   | `NUMERIC(10,2)` | `NULLABLE` | Auto-calculated change returned to the customer (`amount_tendered - total_amount`). |

### 6. Table: `regular_dealers` (Official Meat Dealers Directory)

| Field Name      | Data Type     | Constraint                        | Description                                                              |
| :-------------- | :------------ | :-------------------------------- | :----------------------------------------------------------------------- |
| `id`            | `UUID`        | `PRIMARY KEY`                     | Unique dealer registry identifier.                                       |
| `dealer_number` | `INT`         | `UNIQUE(category, dealer_number)` | Sequential registry number per dealer category (`barangay` or `market`). |
| `name`          | `TEXT`        | `NOT NULL`                        | Official registered full name of the meat dealer.                        |
| `markings`      | `TEXT`        | `NOT NULL`                        | Permanent assigned carcass marking tag (e.g., `CHOR`, `JB24`).           |
| `category`      | `TEXT`        | `CHECK IN ('market','barangay')`  | Dealer classification.                                                   |
| `phone`         | `TEXT`        | `NULLABLE`                        | 11-digit mobile number used for Walk-In SMS notifications.               |
| `user_id`       | `UUID`        | `FOREIGN KEY -> auth.users.id`    | Optional link to a registered mobile app account.                        |
| `is_active`     | `BOOLEAN`     | `DEFAULT TRUE`                    | Active standing in the Tabaco City Meat Dealers Directory.               |
| `created_at`    | `TIMESTAMPTZ` | `DEFAULT NOW()`                   | Registration timestamp.                                                  |

### 7. Table: `staff_notifications` (Real-Time Role-Based Staff Bell Alerts)

| Field Name | Data Type | Constraint | Description |
| :--- | :--- | :--- | :--- |
| `id` | `BIGSERIAL` | `PRIMARY KEY` | Sequential notification identifier. |
| `target_role` | `TEXT` | `NOT NULL` | Recipient role (`Admin`, `Clerk`, `Inspector`, `Cashier`). |
| `type` | `TEXT` | `NOT NULL` | Event category (`new_request`, `doc_uploaded`, `payment_received`, `separate_facility`). |
| `title` | `TEXT` | `NOT NULL` | Short notification headline shown in the bell popover. |
| `message` | `TEXT` | `NOT NULL` | Actionable operational description with reference number. |
| `reference_no` | `TEXT` | `NULLABLE` | Associated slaughter request reference number. |
| `read_by` | `TEXT[]` | `DEFAULT '{}'` | List of staff emails who have acknowledged the alert. |
| `created_at` | `TIMESTAMPTZ` | `DEFAULT NOW()` | Event creation timestamp. |

### 8. Table: `nmic_transmissions` & `audit_logs` (Statutory Compliance & Security Trail)

| Table                | Key Fields                                                                                                        | Purpose                                                                                                                                 |
| :------------------- | :---------------------------------------------------------------------------------------------------------------- | :-------------------------------------------------------------------------------------------------------------------------------------- |
| `nmic_transmissions` | `id`, `report_type`, `period_label`, `recipient_email`, `transmittal_subject`, `sent_by`, `status`, `created_at`  | Immutable log of official NMIS Daily, Weekly, Monthly, and POSM-F034 reports transmitted to regulatory authorities.                     |
| `audit_logs`         | `id`, `action`, `module`, `actor_email`, `actor_role`, `target_id`, `target_ref`, `details (JSONB)`, `created_at` | Tamper-evident administrative audit trail recording every approval, inspection, payment verification, dealer update, and release event. |

---

## Appendix C: User's Manual

### 1. Title Page
**Project Title**: Operation Management Application for AA Slaughterhouse of Tabaco City  
**Developers**: Melch John Paul B. Marbella, Andrie B. Barasona, Jonathan M. Bino  
**Institution**: Polytechnic Institute of Tabaco, College of Computer Studies, Tabaco City, Albay  
**Date**: December 2025  

### 2. Table of Contents
1. Title Page
2. Table of Contents
3. Introduction
4. System Overview
5. Installation Guide
6. Getting Started & User Roles
7. Detailed User Instructions (Customer Mobile & Admin Console)
8. Error Handling & Troubleshooting
9. Frequently Asked Questions (FAQ)
10. Glossary of Terms
11. Contact & Technical Support Information

### 3. Introduction
The Operation Management Application for the AA Slaughterhouse of Tabaco City is a modern, decoupled cloud management platform designed to digitalize and automate livestock intake, document verification, veterinary ante/post-mortem inspections, municipal cashiering, and statutory reporting for the City Government of Tabaco.

### 4. System Overview
The system architecture utilizes a high-performance multi-platform topology:
1. **Customer Mobile App (Flutter Android/iOS)**: Native mobile interface for livestock raisers and meat dealers to submit bookings, upload statutory permits, track live inspection status, pay via GCash, and report illegal slaughter.
2. **Admin Operations Console (Flutter Web/Desktop)**: Management portal for receiving clerks, veterinary inspectors, cashiers, and supervisors to triage requests, record clinical inspection findings, calculate fees, and compile legal PDF production reports.
3. **Database & Cloud Backend (Supabase PostgreSQL)**: Relational database enforcing ACID compliance and Row-Level Security.
4. **Payment Gateway Integration (Xendit API)**: Direct API integration facilitating cashless GCash transactions.

### 5. Installation Guide
- **Mobile Client**: Download and install `tc_aa_slaughterhouse.apk` on Android 8.0+ or install via TestFlight on iOS. Grant camera and storage permissions when prompted.
- **Admin Console**: Access the web portal URL using Google Chrome or run the native desktop executable on Windows 10/11.

### 6. Getting Started & User Roles

| Role | Access Interface | Default Operational Scope |
| :--- | :--- | :--- |
| **Administrator** | Admin Console (`/dashboard`) | Full system governance, staff management, audit logs, and legal report generation. |
| **Receiving Clerk & Cashier** | Admin Console (`/receiving`, `/cashiering`) | Intake triage (Barangay vs. Market queues), holding pen allocation, document verification, municipal tariff assessment, cash receipting (`RCP-YYYY-XXX`), and dispatch release validation. |
| **Meat Inspector** | Admin Console (`/inspection`) | Ante-mortem examination, process stage tagging, post-mortem pathology logging, carcass weighing, and condemnation slip issuance. |
| **Customer / Dealer** | Mobile Application | Remote booking, statutory permit attachment, live status tracking, GCash checkout, and whistleblower reporting. |

### 7. Detailed User Instructions

#### 7.1 Customer Mobile App Walkthrough
1. **Browsing Dashboard & Active Orders**:
   - Launch app -> Complete login or OTP registration.
   - View active livestock queue timeline directly on the Home Dashboard.
2. **Submitting a Slaughter Booking**:
   - Tap **"Request Schedule"** from the home screen.
   - Select animal species (Hog, Cattle, Carabao, Goat) and enter head count.
   - Choose distribution channel: **Barangay** (local consumption) or **Market** (commercial market with delivery van).
   - Attach photos of Veterinary Health Certificate (VHC) and Shipping Permit.
   - Pick preferred date and tap **"Submit Request"**. Note the reference number (`MI-YYYY-XXX`).
3. **Executing Online Checkout with Xendit (GCash)**:
   - When the inspection status reaches **"Ready for Payment"**, tap **"Pay Now"**.
   - Select **"GCash"** -> Tap **"Proceed to Payment"**.
   - Complete authorization on Xendit's secure hosted portal.
   - Return to the app to automatically receive the digital **Official Receipt** (`RCP-YYYY-XXX`).

#### 7.2 Point of Sale Cashier & Inspector Operations
1. **Verifying Arriving Livestock**:
   - Navigate to **"Document Verification"** on the Admin Console.
   - Compare physical animals against uploaded permits. Click **"Verify Documents"** to admit animals to lairage.
2. **Recording Ante/Post-Mortem Inspections**:
   - Open **"Slaughter & Inspection"**.
   - Log ante-mortem status (*Passed*, *Failed*).
   - Following slaughter, enter net dressed carcass weight in kilograms from the overhead rail scale. Click **"Save & Approve Release"**.
3. **Cashiering & Cash Receipting**:
   - Open **"Payment & Cashiering"**. Review fee breakdown.
   - For cash settlements, input cash tendered -> Click **"Record Payment"** to generate receipt `RCP-YYYY-XXX`.
4. **Authorizing Meat Dispatch**:
   - Navigate to **"Meat Releasing"**. Scan or input the receipt number, verify gate pass, and click **"Confirm Release"**.

### 8. Error Handling & Troubleshooting
- **Network Disconnection During Inspection**: The system caches input locally and queues database writes until internet connectivity resumes.
- **Xendit Payment Timeout**: If payment authorization is interrupted, the customer can re-open the invoice from the mobile app without re-entering booking details.

### 9. Frequently Asked Questions (FAQ)
1. *Do farmers need to pay before bringing animals to the slaughterhouse?*  
   No. Municipal fees are calculated strictly based on the **post-mortem net dressed carcass weight** recorded after slaughter.
2. *How are condemned carcasses handled?*  
   Condemned animals automatically generate an official digital Condemnation Slip (`CS-YYYY-XXX`) and are immediately routed for quarantine or incineration.
3. *What is the difference between Barangay and Market requests?*  
   Market requests include a delivery van transport surcharge (₱60.00) for distribution to Tabaco Public Market.
4. *Can multiple animals be booked in a single request?*  
   Yes. The system supports batch bookings with head counts and species breakdowns.
5. *How are whistleblower reports protected?*  
   Whistleblower submissions support an anonymous toggle that excludes personal user IDs from the database payload.

### 10. Glossary of Terms
- **Lairage**: Holding pens where livestock rest and undergo ante-mortem inspection prior to slaughter.
- **MIC**: Meat Inspection Certificate issued by accredited meat inspectors.
- **Evisceration**: Removal of internal organs during the dressing process.

### 11. Contact & Technical Support
- **Office**: City Veterinary Office, Tabaco City Slaughterhouse, Zone 5 San Carlos, Tabaco City.
- **Technical Desk**: College of Computer Studies, Polytechnic Institute of Tabaco. Email: `support@tabacocity-slaughterhouse.gov.ph`.

---

---

## Appendix D: HIPO Chart

### 1. Visual Table of Contents (VTOC)

The Visual Table of Contents illustrates the top-down modular decomposition of the Operation Management Application for the AA Slaughterhouse of Tabaco City into functional clusters.

```mermaid
graph TD
    Root["0.0 Operation Management Application<br/>for AA Slaughterhouse"]
    
    %% Level 1 Subsystems
    Root --> M1["1.0 Customer Mobile Portal<br/>(Flutter Android/iOS)"]
    Root --> M2["2.0 Admin Operations Console<br/>(Flutter Web/Desktop)"]
    Root --> M3["3.0 Cloud Services & API Gateway<br/>(Supabase & Xendit)"]

    %% 1.0 Mobile Modules
    M1 --> M11["1.1 Client Authentication & Profile"]
    M1 --> M12["1.2 Intake Schedule Booking"]
    M1 --> M13["1.3 Statutory Permit Upload"]
    M1 --> M14["1.4 Real-Time Queue & Stage Tracking"]
    M1 --> M15["1.5 Digital Payment (Xendit GCash)"]
    M1 --> M16["1.6 Citizen Whistleblower Reporting"]

    %% 2.0 Admin Modules
    M2 --> M21["2.1 Staff Role Gateway (RBAC)"]
    M2 --> M22["2.2 Intake Triage & Lairage Management"]
    M2 --> M23["2.3 Document Compliance Verification"]
    M2 --> M24["2.4 Ante-Mortem Clinical Inspection"]
    M2 --> M25["2.5 Slaughter Stage Line Tracking"]
    M2 --> M26["2.6 Post-Mortem Exam & Carcass Weighing"]
    M2 --> M27["2.7 Municipal Billing & Cashiering"]
    M2 --> M28["2.8 Meat Releasing & Gate Pass Validation"]
    M2 --> M29["2.9 NMIS Legal PDF Report Engine"]

    %% 3.0 Backend Modules
    M3 --> M31["3.1 Relational DB (PostgreSQL 15)"]
    M3 --> M32["3.2 Row-Level Security (RLS)"]
    M3 --> M33["3.3 Cloud Storage Buckets"]
    M3 --> M34["3.4 Xendit Deno Edge Functions"]
```

---

### 2. Input-Process-Output (IPO) Specifications

#### Module 1.2: Intake Schedule Booking
| Input | Process | Output |
| :--- | :--- | :--- |
| • Livestock species (`Hog`, `Cattle`, etc.)<br/>• Live head count & estimated weight<br/>• Preferred slaughter date<br/>• Channel selection (`Barangay` vs `Market`)<br/>• Attached permit image captures | 1. Validate mandatory fields & corral capacity quota.<br/>2. Assign unique tracking ID (`MI-YYYY-XXX`).<br/>3. Upload permit files to secure cloud storage bucket.<br/>4. Persist booking tuple to `requests` table.<br/>5. Broadcast pending intake event via WebSockets. | • Stored booking record with status `pending`.<br/>• In-app booking confirmation receipt.<br/>• Real-time notification dispatched to receiving clerk queue. |

#### Module 2.4: Ante-Mortem & Post-Mortem Veterinary Inspection
| Input | Process | Output |
| :--- | :--- | :--- |
| • Assigned request reference ID<br/>• Clinical observations (temperature, gait, signs)<br/>• Ante-mortem status (`Passed`, `Suspect`, `Failed`)<br/>• Post-mortem visceral examination findings<br/>• Net dressed carcass weight from rail scale<br/>• Inspector credentials & electronic sign-off | 1. Verify animal ear-tag and lairage pen ID.<br/>2. If suspect/failed, generate quarantine lock and issue Condemnation Slip (`CS-YYYY-XXX`).<br/>3. If passed, record carcass weight (kg).<br/>4. Automatically calculate municipal tariff based on net weight.<br/>5. Transition intake state to `releasable` or `condemned`. | • Updated `slaughter_inspection` record.<br/>• Official Meat Inspection Certificate (MIC) record.<br/>• Digital Condemnation Slip (if condemned).<br/>• Real-time push update to customer tracking view. |

#### Module 2.7: Municipal Tariff Billing & Cashiering
| Input | Process | Output |
| :--- | :--- | :--- |
| • Verified dressed carcass weight (kg)<br/>• Intake channel (`Barangay` vs `Market`)<br/>• Payment channel (`Cash` or `GCash`)<br/>• Cash tendered (if physical cash settlement)<br/>• Xendit webhook payload (if GCash settlement) | 1. Compute Slaughter Fee (₱/kg) + Permit Fee + Transport Fee.<br/>2. Calculate change due for physical cash payments.<br/>3. Verify cryptographic webhook signature for GCash.<br/>4. Generate sequential Official Receipt number (`RCP-YYYY-XXX`).<br/>5. Set balance to ₱0.00 and mark payment state as `paid`. | • Immutable `payments` transaction ledger entry.<br/>• Printable Official Slaughterhouse Receipt.<br/>• Verified digital release gate pass token. |

#### Module 2.9: NMIS Statutory Legal PDF Production Report Generation
| Input | Process | Output |
| :--- | :--- | :--- |
| • Target calendar date range<br/>• Aggregated daily slaughter count<br/>• Species breakdown (heads & kg)<br/>• Condemnation tallies & organ disposition<br/>• Authorized meat inspector signature metadata | 1. Query verified inspection and payment records.<br/>2. Aggregate daily production metrics into statutory schema.<br/>3. Synthesize legal-size (8.5" × 14") tabular PDF layout.<br/>4. Render vector-grade official municipal header & seals.<br/>5. Stream binary stream for instant printing or archiving. | • Standardized NMIS Daily Production Report PDF.<br/>• Cryptographic SHA-256 document checksum.<br/>• Archival export file for municipal audit. |

---

---

## Appendix E: Gantt Chart

```mermaid
gantt
    title Capstone Project Implementation Schedule (RAD Lifecycle)
    dateFormat  YYYY-MM-DD
    section Requirements Planning
    Stakeholder Interviews & Abattoir Audit :done, req1, 2025-08-01, 2025-08-15
    NMIS Compliance & Fee Schedule Analysis :done, req2, 2025-08-10, 2025-08-20
    System Requirements Specification (SRS) :done, req3, 2025-08-18, 2025-08-28
    
    section User Design Loop
    Figma UI/UX Prototyping & Wireframing   :done, des1, 2025-08-25, 2025-09-10
    Joint Application Design (JAD) Sessions :done, des2, 2025-09-05, 2025-09-18
    Prototype Refinements & User Feedback   :done, des3, 2025-09-15, 2025-09-25
    
    section Construction
    Flutter Mobile Application Frontend     :done, dev1, 2025-09-20, 2025-10-25
    Flutter Admin Management Console        :done, dev2, 2025-09-25, 2025-11-05
    Supabase Database, Auth & Storage Setup :done, dev3, 2025-10-01, 2025-10-20
    Xendit Deno Edge Function Integration :done, dev4, 2025-10-20, 2025-11-05
    Legal PDF Production Report Engine      :done, dev5, 2025-11-01, 2025-11-15
    
    section Cutover & Evaluation
    End-to-End System Testing & Bug Fixing  :done, cut1, 2025-11-10, 2025-11-25
    On-Site Abattoir Trial Deployment       :done, cut2, 2025-11-20, 2025-12-05
    ISO/IEC 25010:2023 Evaluation :done, cut3, 2025-12-01, 2025-12-10
    Final Thesis Manuscript & Defense       :done, cut4, 2025-12-08, 2025-12-20
```

### Capstone 1 Implementation Matrix

| Activity | W1 | W2 | W3 | W4 | W5 | W6 | W7 | W8 | W9 | W10 | W11 | W12 | W13 | W14 | W15 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Topic Selection & Approval** | █ | █ | █ | █ | | | | | | | | | | | |
| **Stakeholder Consultation & Meetings** | | | █ | █ | █ | | | | | | | | | | |
| **On-Site Abattoir Interviews & Audit** | | | | | █ | █ | █ | | | | | | | | |
| **SRS Documentation & Requirements** | | | | | | █ | █ | █ | █ | █ | █ | | | | |
| **System Architecture & UI/UX Planning**| | | | | | | | █ | █ | █ | █ | █ | | | |
| **Manuscript Review & Revisions** | | | | | | | | | | | █ | █ | █ | █ | |
| **Proposal / Title Defense Preparation**| | | | | | | | | | | | | | █ | █ |

### Capstone 2 Implementation Matrix

| Activity | W1 | W2 | W3 | W4 | W5 | W6 | W7 | W8 | W9 | W10 | W11 | W12 | W13 | W14 | W15 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Primary Data Collation & Document Intake** | █ | █ | | | | | | | | | | | | | |
| **Manuscript Chapter 3 & 4 Drafting** | █ | █ | | | | | | | | | | | | | |
| **Fullstack Development (Flutter & Supabase)**| █ | █ | █ | █ | █ | █ | █ | | | | | | | | |
| **Automated Testing & Integration QA** | | | █ | █ | █ | █ | █ | | | | | | | | |
| **Live Abattoir Trial & ISO/IEC 25010:2023 Evaluation** | | | | | | | | █ | █ | █ | █ | | | | |
| **Manuscript Final Revisions & Proofreading**| | | | | | | | | | | █ | █ | █ | █ | |
| **Final Oral Examination & Defense** | | | | | | | | | | | | | | █ | █ |

---

---

## Appendix F: Interview Questionnaire

### I. Information Requirements Assessment Questionnaire
1. **Respondent Profile**:
   - Name (Optional): `________________________________________________`
   - Stakeholder Designation: `[ ] Management  [ ] Meat Inspector  [ ] Receiving Clerk  [ ] Cashier  [ ] Meat Dealer / Farmer`
   - Facility / Barangay Location: `________________________________________________`
2. **Current Workflow & Operational Challenges**:
   - What are the primary bottlenecks in the current manual livestock receiving and booking process?
   - How do you verify statutory permits (Veterinary Health Certificates, Livestock Shipping Permits)?
   - What causes disputes or delays during carcass weighing and municipal tariff calculation?
   - How are statutory Daily Production Reports compiled for the National Meat Inspection Service (NMIS)?
   - What documents or ledgers are currently maintained (Intake Ledger, Condemnation Log, MIC Books, Official Receipts)?

### II. Features of the Proposed System Questionnaire
1. What platform is preferred for operational execution?
   - `[ ] Cross-Platform Mobile Application (Android/iOS)  [ ] Desktop / Web Management Console`
2. Preferred system language and localization:
   - `[ ] English  [ ] Filipino / Bicolano`
3. Based on abattoir workflows, what innovative features should be prioritized?
   - `[ ] Real-time schedule booking and corral capacity quota tracking`
   - `[ ] Digital capture and cloud storage of veterinary permits`
   - `[ ] Mobile clinical logging for ante-mortem and post-mortem inspections`
   - `[ ] Automated municipal tariff calculation based on carcass net weight`
   - `[ ] Cashless payment integration via GCash (Xendit Gateway)`
   - `[ ] Automated legal-size (8.5" x 14") NMIS Daily Production PDF generation`
   - `[ ] Anonymous whistleblower channel for reporting illegal / backyard slaughter`
4. Suggested interface design and user experience priorities:
   - High-contrast visual cues, large tactile buttons for wet floor environments, and offline-tolerant local caching.

---

---

### III. ISO/IEC 25010:2023 Software Quality Evaluation Instrument

To evaluate the system's **Usability**, **Reliability**, and **Accessibility** (SOP #5) across all three stakeholder groups—**IT Professionals**, **Client Admin Staff**, and **Mobile App Customers**—the researchers utilized a structured **5-Point Likert Scale** instrument aligned with the **ISO/IEC 25010:2023** Software Product Quality Model.

### Evaluation Instructions
*Please rate each quality indicator based on your actual hands-on evaluation of the Operation Management Application for the "AA" Slaughterhouse of Tabaco City using the 5-point scale below:*

| Score Interval | Rating | Verbal Interpretation | Descriptive Criteria |
| :---: | :---: | :---: | :--- |
| **4.21 – 5.00** | **5** | **Very Good** | Exceeds ISO/IEC 25010:2023 expectations; ready for municipal deployment |
| **3.41 – 4.20** | **4** | **Good** | Meets ISO/IEC 25010:2023 standards with minor refinements recommended |
| **2.61 – 3.40** | **3** | **Fair** | Moderately meets standards; noticeable improvements required |
| **1.81 – 2.60** | **2** | **Poor** | Below acceptable standards; major revisions needed |
| **1.00 – 1.80** | **1** | **Very Poor** | Fails to meet ISO/IEC 25010:2023 criteria; requires redesign |

### Core Focused Quality Indicators Evaluated Across All Cohorts

| Quality Characteristic | Code | ISO/IEC 25010:2023 Quality Indicator | 1 | 2 | 3 | 4 | 5 |
| :--- | :---: | :--- | :-: | :-: | :-: | :-: | :-: |
| **Interaction Capability / Usability** | IC1 / US1 | Appropriateness Recognizability & Self-Descriptiveness | [ ] | [ ] | [ ] | [ ] | [ ] |
| **Interaction Capability / Usability** | IC2 / US2 | Learnability & Operational Accessibility | [ ] | [ ] | [ ] | [ ] | [ ] |
| **Interaction Capability / Usability** | IC3 / US3 | User Error Protection & Input Validation | [ ] | [ ] | [ ] | [ ] | [ ] |
| **Reliability** | RE1 | Availability & Faultlessness | [ ] | [ ] | [ ] | [ ] | [ ] |
| **Reliability** | RE2 | Fault Tolerance & Graceful Degradation | [ ] | [ ] | [ ] | [ ] | [ ] |
| **Reliability** | RE3 | Recoverability & Data Consistency | [ ] | [ ] | [ ] | [ ] | [ ] |
| **Accessibility** | AC1 | Appropriateness Recognizability & Self-Descriptiveness | [ ] | [ ] | [ ] | [ ] | [ ] |
| **Accessibility** | AC2 | Learnability & Operational Accessibility | [ ] | [ ] | [ ] | [ ] | [ ] |

---

---

## Appendix G: ISO/IEC 25010:2023 Evaluation Results

### Formula Used

$$\text{Weighted Mean (WM)} = \frac{\sum fx}{n}$$

Where:
- $\sum fx$ = sum of all weighted scores $= (f_5 \times 5) + (f_4 \times 4) + (f_3 \times 3) + (f_2 \times 2) + (f_1 \times 1)$
- $f_5, f_4, f_3, f_2, f_1$ = frequency of respondents answering Strongly Agree (5), Agree (4), Neutral (3), Disagree (2), and Strongly Disagree (1)
- $n$ = total number of respondents ($N = 23$: 5 IT Professionals, 6 Client Admin Staff, 12 Mobile App Customers)

	---

	### 1. Demographic Profile of Evaluators ($N = 23$)

| Evaluator Group                                       | Sample ($n$) | Percentage (%) | Respondent Roles / Breakdown                                                                                                                       | Primary Interface Evaluated                                |
| :---------------------------------------------------- | :----------: | :------------: | :------------------------------------------------------------------------------------------------------------------------------------------------- | :--------------------------------------------------------- |
| **IT Professionals / Evaluators**                     |      5       |     21.74%     | 4 IT/CS Faculty Members (Polytechnic Institute of Tabaco), 1 Systems Analyst / Enterprise Architect                                                | Full Multi-Platform Architecture, Security & Cloud Backend |
| **Client Admin Staff** *(Tabaco City Slaughterhouse)* |      6       |     26.09%     | 1 Slaughterhouse Master / General Admin, 2 Receiving Intake Clerks & Pen Custodians, 3 Accredited Veterinary Meat Inspectors                       | Web Admin Management Console & Inspection Modules          |
| **Mobile Users / Customers**                          |      12      |     52.17%     | 4 Institutional Butchers / Meat Shop Operators, 3 Backyard Livestock Farmers, 3 General Citizens / Consumers, 2 Registered Commercial Meat Dealers | Customer Android Mobile Application                        |
| **Total Evaluation Cohort**                           |    **23**    |  **100.00%**   | **All Stakeholder Groups**                                                                                                                         | **Full Multi-Platform Suite**                              |

---

### 2. Table G-1: Consolidated ISO/IEC 25010:2023 Frequency Distribution & Weighted Mean Matrix ($N = 23$)

| Quality Dimension / Indicator                                         | Strongly Agree (5) | Agree (4) | Neutral (3) | Disagree (2) | Strongly Disagree (1) |  $n$   | Weighted Mean | Verbal Interpretation |
| :-------------------------------------------------------------------- | :----------------: | :-------: | :---------: | :----------: | :-------------------: | :----: | :-----------: | :-------------------: |
| **A. Usability (Interaction Capability)**                             |                    |           |             |              |                       |        |               |                       |
| 1. Appropriateness Recognizability & Self-Descriptiveness (IC1 / US1) |         3          |    16     |      4      |      0       |           0           |   23   |   **3.96**    |         Good          |
| 2. Learnability & Operational Accessibility (IC2 / US2)               |         7          |     7     |      9      |      0       |           0           |   23   |   **3.91**    |         Good          |
| 3. User Error Protection & Input Validation (IC3 / US3)               |         5          |     7     |      9      |      2       |           0           |   23   |   **3.65**    |         Good          |
| *Composite Mean — Usability*                                          |         —          |     —     |      —      |      —       |           —           |   23   |   **3.84**    |       **Good**        |
| **B. Reliability**                                                    |                    |           |             |              |                       |        |               |                       |
| 1. Availability & Faultlessness (RE1)                                 |         8          |    10     |      3      |      2       |           0           |   23   |   **4.04**    |         Good          |
| 2. Fault Tolerance & Graceful Degradation (RE2)                       |         5          |     8     |      9      |      1       |           0           |   23   |   **3.74**    |         Good          |
| 3. Recoverability & Data Consistency (RE3 — IT Evaluators)            |         1          |     2     |      2      |      0       |           0           |   5    |   **3.80**    |         Good          |
| *Composite Mean — Reliability*                                        |         —          |     —     |      —      |      —       |           —           |   23   |   **3.86**    |       **Good**        |
| **C. Accessibility**                                                  |                    |           |             |              |                       |        |               |                       |
| 1. Appropriateness Recognizability & Self-Descriptiveness (AC1)       |         3          |    16     |      4      |      0       |           0           |   23   |   **3.96**    |         Good          |
| 2. Learnability & Operational Accessibility (AC2)                     |         7          |     7     |      9      |      0       |           0           |   23   |   **3.91**    |         Good          |
| *Composite Mean — Accessibility*                                      |         —          |     —     |      —      |      —       |           —           |   23   |   **3.93**    |       **Good**        |
| **Overall Composite Mean (Usability, Reliability & Accessibility)**   |         —          |     —     |      —      |      —       |           —           | **23** |   **3.88**    |       **Good**        |

#### Step-by-Step Weighted Mean Computations ($\text{WM} = \frac{\sum fx}{n}$):

**A. Usability:**
1. **IC1 / US1:** $\text{WM} = \frac{(3 \times 5) + (16 \times 4) + (4 \times 3) + (0 \times 2) + (0 \times 1)}{23} = \frac{15 + 64 + 12 + 0 + 0}{23} = \frac{91}{23} = \mathbf{3.96}$
2. **IC2 / US2:** $\text{WM} = \frac{(7 \times 5) + (7 \times 4) + (9 \times 3) + (0 \times 2) + (0 \times 1)}{23} = \frac{35 + 28 + 27 + 0 + 0}{23} = \frac{90}{23} = \mathbf{3.91}$
3. **IC3 / US3:** $\text{WM} = \frac{(5 \times 5) + (7 \times 4) + (9 \times 3) + (2 \times 2) + (0 \times 1)}{23} = \frac{25 + 28 + 27 + 4 + 0}{23} = \frac{84}{23} = \mathbf{3.65}$
- **Usability Composite Mean:** $\frac{3.96 + 3.91 + 3.65}{3} = \frac{11.52}{3} = \mathbf{3.84}$ (**Good**)

**B. Reliability:**
1. **RE1:** $\text{WM} = \frac{(8 \times 5) + (10 \times 4) + (3 \times 3) + (2 \times 2) + (0 \times 1)}{23} = \frac{40 + 40 + 9 + 4 + 0}{23} = \frac{93}{23} = \mathbf{4.04}$
2. **RE2:** $\text{WM} = \frac{(5 \times 5) + (8 \times 4) + (9 \times 3) + (1 \times 2) + (0 \times 1)}{23} = \frac{25 + 32 + 27 + 2 + 0}{23} = \frac{86}{23} = \mathbf{3.74}$
3. **RE3 *(IT Evaluators, $n = 5$)*:** $\text{WM} = \frac{(1 \times 5) + (2 \times 4) + (2 \times 3) + (0 \times 2) + (0 \times 1)}{5} = \frac{5 + 8 + 6 + 0 + 0}{5} = \frac{19}{5} = \mathbf{3.80}$
- **Reliability Composite Mean:** $\frac{4.04 + 3.74 + 3.80}{3} = \frac{11.58}{3} = \mathbf{3.86}$ (**Good**)

**C. Accessibility:**
1. **AC1:** $\text{WM} = \frac{(3 \times 5) + (16 \times 4) + (4 \times 3) + (0 \times 2) + (0 \times 1)}{23} = \frac{91}{23} = \mathbf{3.96}$
2. **AC2:** $\text{WM} = \frac{(7 \times 5) + (7 \times 4) + (9 \times 3) + (0 \times 2) + (0 \times 1)}{23} = \frac{90}{23} = \mathbf{3.91}$
- **Accessibility Composite Mean:** $\frac{3.96 + 3.91}{2} = \frac{7.87}{2} = \mathbf{3.93}$ (**Good**)

**Overall Composite Mean:**
$$\text{Overall Composite Mean} = \frac{3.84 + 3.86 + 3.93}{3} = \frac{11.63}{3} = \mathbf{3.88} \text{ (SD = 0.83, Good)}$$

---

### 3. Table G-2: Consolidated Summary Across Evaluator Cohorts ($N = 23$)

| Quality Dimension                                                 | IT Evaluators ($n=5$) | Admin Staff ($n=6$) | Mobile Users ($n=12$) | Overall Mean | Verbal Interpretation |
| :---------------------------------------------------------------- | :-------------------: | :-----------------: | :-------------------: | :----------: | :-------------------: |
| **Usability** *(Interaction Capability / UI & Error Protection)*  |         4.20          |        3.50         |         3.86          |   **3.85**   |       **Good**        |
| **Reliability** *(Stability, Fault Tolerance & Recovery)*         |         4.00          |        3.83         |         3.83          |   **3.89**   |       **Good**        |
| **Accessibility** *(Recognizability, Learnability & Ergonomics)*  |         4.30          |        3.42         |         4.04          |   **3.92**   |       **Good**        |
| **Overall Focused Mean (Usability, Reliability & Accessibility)** |       **4.17**        |      **3.58**       |       **3.91**        |   **3.89**   |       **Good**        |

- **Overall Composite Mean (Usability, Reliability & Accessibility):** $\frac{3.84 + 3.86 + 3.93}{3} = \mathbf{3.88}$ (SD = `0.83`, **Good**).

### 6. Stakeholder Verdicts & Qualitative Highlights
- **IT Professionals ($n = 5$):** **5/5 (100%)** issued *"Recommended with minor technical/operational refinements"*, praising login/RBAC security and end-to-end execution while noting minor homepage contrast refinements and future AI-assisted meat lesion detection.
- **Client Admin Staff ($n = 6$):** Achieved an overall operational rating mean of **4.83 / 5.00 (Very Good)**, highlighting automated NMIS report compilation & email PDF transmittal, digital carcass scaling, and the Slaughter Floor Process Stage Tracking Board checklist.
- **Mobile Users / Customers ($n = 12$):** Achieved an overall satisfaction mean of **4.83 / 5.00 (Very Good)**, commending transparent fee computation, document attachment, instant request notifications, and payment convenience.

---

---

## Appendix H: System Demonstration and Testing

### 1. Live System Demonstration Protocol (Final Defense & On-Site UAT)

During stakeholder User Acceptance Testing (UAT) and live panel demonstration at the Tabaco City "AA" Slaughterhouse, the complete end-to-end operational pipeline was executed across three live environments: (1) Android Mobile Customer App (`TC_AA_Slaughterhouse_App.apk`), (2) Flutter Web Administrative Operations Console (`https://web-ten-sooty-86.vercel.app`), and (3) Supabase Cloud Backend (`jacgcceaxblwgdxaeaqk`).

| Demo Phase | Actor / Role | Demonstrated Workflow Steps | Verified System Output |
| :---: | :--- | :--- | :--- |
| **1** | Meat Dealer (Mobile) | Download APK via `tabaco-abattoir-app.vercel.app`, sign in, book slaughter lot with per-head details, upload VHC & Shipping Permit | Booking created (`pending_intake`); appears in Admin/Clerk Receiving in **<1 second** via Realtime |
| **2** | Receiving Clerk (Web) | Review incoming request or create Walk-In entry (verifying Meat Dealers Directory registration & live Barangay/Municipality origin sync) | Permanent marking locked; request approved and routed to Document Verification |
| **3** | Document Verifier (Web) | Inspect uploaded VHC/Permit images and approve compliance | Status advances to `doc_verified`; customer notified in Mobile App |
| **4** | Meat Inspector (Web/Tablet) | Log Ante-Mortem status (`Passed`), advance slaughter stages, log Post-Mortem findings & carcass weight, test Condemnation Slip (`CS-YYYY-####`) | MIC certified (`releasable`); Condemnation Slip generated if pathology flagged |
| **5** | Cashier (Web) & Customer (Mobile) | Settle via Cash (recording Cash Tendered & auto-calculated Change Due) or Xendit GCash checkout; optionally send manual Walk-In SMS | Official Receipt (`RCP-YYYY-####`) generated with crisp `₱` formatting; status updated to `paid` |
| **6** | Releasing Officer (Web) | Notify customer ("Meat Ready for Collection"), verify Pickup Authorization / QR pass, mark batch `released` | Pickup card appears on customer phone only after notice, then closes upon final release |
| **7** | Admin Supervisor (Web) | Open Executive Dashboard & Reports & Records; export legal-size (8.5" × 14") NMIS Daily Production PDF | Accurate cumulative KPIs, satisfaction rate, revenue totals, and print-ready NMIS legal PDF |

### 2. User Acceptance Testing (UAT) Sign-Off Summary

| Evaluation Domain | Test Cases Executed | Passed | Failed | Pass Rate |
| :--- | :---: | :---: | :---: | :---: |
| Authentication, RBAC & RLS Security | 3 | 3 | 0 | **100%** |
| Mobile Booking, Permits & Offline Guard | 3 | 3 | 0 | **100%** |
| Receiving, Dealer Registry & Real-Time Sync | 3 | 3 | 0 | **100%** |
| Veterinary Inspection & Condemnation Slips | 2 | 2 | 0 | **100%** |
| Billing, Xendit GCash, SMS & PDF Export | 4 | 4 | 0 | **100%** |
| APK Distribution Portal (`tabaco-abattoir-app.vercel.app`) | 1 | 1 | 0 | **100%** |
| **Total** | **16** | **16** | **0** | **100%** |

### 3. System User Interfaces Demonstrated

### 1. Customer Mobile Application Suite (Flutter Android/iOS)
1. **User Authentication & OTP Login**:
   - Streamlined mobile screen allowing farmers and meat dealers to register using mobile phone numbers or Google Sign-In with instant OTP verification.
2. **Customer Home Dashboard**:
   - Modern cards displaying active livestock batches, current inspection statuses, quick booking triggers, and recent digital official receipts.
3. **Livestock Intake Reservation Interface**:
   - Form for specifying animal species (Hog, Cattle, Carabao, Goat), head counts, preferred date, and distribution channel (*Barangay* vs *Market*).
4. **Statutory Permit Image Upload**:
   - Direct camera/gallery capture module for uploading high-resolution photos of Veterinary Health Certificates (VHC) and Shipping Permits.
5. **Real-Time Slaughter Timeline**:
   - Five-stage visual step progress indicator (*Submitted* $\rightarrow$ *Approved* $\rightarrow$ *In Lairage* $\rightarrow$ *Inspected* $\rightarrow$ *Ready for Releasing*).
6. **Xendit GCash Payment Checkout**:
   - Integrated mobile checkout view redirecting to Xendit's secure GCash payment authorization screen with automatic callback validation.
7. **Whistleblower Incident Reporting**:
   - Form for submitting confidential reports on illegal slaughter with GPS auto-detection, photo evidence attachment, and an anonymous submission switch.

### 2. Admin Operations Console Suite (Flutter Web & Windows Desktop)
1. **Staff Role Authentication Gateway**:
   - High-contrast login interface with Role-Based Access Control directing personnel to their authorized workstations (*Receiving*, *Inspection*, *Cashiering*, *Supervision*).
2. **Intake Triage & Corral Allocation Workspace**:
   - Split-screen triage board sorting incoming reservations into *Barangay* and *Market* queues with real-time corral capacity meters.
3. **Statutory Document Verification Modal**:
   - Interactive modal displaying submitted permit scans alongside live livestock parameters, featuring one-click approval and biometric staff sign-off.
4. **Ante-Mortem Clinical Inspection Logbook**:
   - Tablet-optimized clinical sheet for tagging animal symptoms, body temperatures, and veterinary health dispositions (*Passed*, *Suspect*, *Condemned*).
5. **Slaughter Dressing Line Progress Board**:
   - Real-time station tracker monitoring movement through Stunning, Bleeding, Scalding, Dehairing, Evisceration, and Splitting bays.
6. **Post-Mortem Station & Carcass Weighing Interface**:
   - Dual-input station for logging visceral organ findings and net dressed carcass weights directly from calibrated overhead digital scales.
7. **Digital Condemnation Slip Generator (`CS-YYYY-XXX`)**:
   - Automated modal generating legally binding condemnation slips with diagnostic cause of condemnation and disposal incineration orders.
8. **Municipal Tariff Cashiering Desk**:
   - Real-time POS cashier interface calculating municipal tariffs, slaughter fees, corral fees, and transport surcharges with cash change computation.
9. **Meat Releasing & Barcode Gate Pass Console**:
   - Security gate interface for scanning digital QR gate passes to verify payment status and authorize dressed carcass dispatch.
10. **NMIS Legal-Size (8.5" × 14") Daily Production Report Preview**:
    - High-fidelity PDF previewer rendering standardized statutory tables ready for one-click printing and formal administrative archiving.

---

---

## Appendix I: Source Code

### 1. Monorepo Repository Structure
```
TCAASlaughter_App/
├── admin_panel/               # Flutter Web & Windows Operations Console
│   ├── lib/
│   │   ├── main.dart          # Entry point & theme configuration
│   │   ├── screens/           # Workstation screens (Triage, Inspection, Cashier)
│   │   ├── services/          # Supabase client & real-time streams
│   │   └── utils/
│   │       └── pdf_generator.dart # NMIS legal-size PDF report engine
├── mobile_app/                # Client-Facing Flutter Mobile Application
│   ├── lib/
│   │   ├── main.dart          # Mobile initialization & routing
│   │   ├── screens/           # Customer booking, tracking, and reports
│   │   └── services/          # Xendit API & Supabase BaaS connectors
├── supabase/                  # Backend as a Service configuration
│   ├── functions/
│   │   └── create-gcash-payment/  # Xendit Deno serverless edge function
│   └── migrations/            # PostgreSQL schemas, RLS policies & triggers
└── vault/                     # Research documentation, data maps & manuscript
```

### 2. Core Source Code Excerpts

#### A. Xendit Invoice Payment Edge Function (`supabase/functions/create-gcash-payment/index.ts`)
```typescript
import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const XENDIT_SECRET_KEY = Deno.env.get("XENDIT_SECRET_KEY") ?? "";

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: { "Access-Control-Allow-Origin": "*" } });
  }

  try {
    const { request_id, amount, description } = await req.json();

    const response = await fetch("https://api.xendit.co/v2/invoices", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Basic ${btoa(XENDIT_SECRET_KEY + ":")}`,
      },
      body: JSON.stringify({
        external_id: `tcaa-req-${request_id}-${Date.now()}`,
        amount: Math.round(Number(amount)),
        currency: "PHP",
        description: description || "Tabaco City Slaughterhouse Fee",
        payment_methods: ["GCASH", "PAYMAYA", "GRABPAY", "SHOPEEPAY", "QRPH", "CREDIT_CARD"],
      }),
    });

    const data = await response.json();
    return new Response(JSON.stringify(data), {
      headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" },
      status: 200,
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" },
      status: 500,
    });
  }
});
```

#### B. Database Schema & Row-Level Security (`supabase/migrations/schema.sql`)
```sql
-- Create requests table for livestock intake bookings
CREATE TABLE public.requests (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    customer_name VARCHAR(255) NOT NULL,
    contact_number VARCHAR(50),
    address TEXT,
    request_type VARCHAR(50) NOT NULL CHECK (request_type IN ('barangay', 'market')),
    livestock_type VARCHAR(50) NOT NULL,
    animal_count INTEGER NOT NULL DEFAULT 1,
    live_weight NUMERIC(8,2),
    preferred_date DATE NOT NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'pending',
    health_cert_url VARCHAR(1000),
    shipping_permit_url VARCHAR(1000),
    barangay_clearance_url VARCHAR(1000),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    released_at TIMESTAMPTZ
);

-- Enable Row-Level Security
ALTER TABLE public.requests ENABLE ROW LEVEL SECURITY;

-- Customers can view only their own bookings
CREATE POLICY "Clients can view own bookings"
ON public.requests FOR SELECT
USING (auth.uid() = user_id);

-- Slaughterhouse Staff & Inspectors have full operational access
CREATE POLICY "Staff have full access to bookings"
ON public.requests FOR ALL
USING (
    EXISTS (
        SELECT 1 FROM public.profiles
        WHERE profiles.id = auth.uid()
        AND profiles.role IN ('admin', 'inspector', 'cashier')
    )
);
```

---

---

# CURRICULUM VITAE

### MELCH JOHN PAUL B. MARBELLA
- **Address**: Purok 3, Buang, Tabaco City, Albay, Philippines
- **Contact Number**: 0907-006-0096
- **Email**: `johnpaulmarbella123@gmail.com`
- **Objective**: To secure an On-the-Job Training position in the field of software engineering and cybersecurity, applying skills in UI/UX prototyping, fullstack mobile architecture, and municipal data management systems.
- **Educational Background**:
  - *Tertiary*: Bachelor of Science in Information Technology, Polytechnic Institute of Tabaco (2021–Present)
  - *Secondary (SHS)*: TVL Track: Computer Systems Servicing, Tabaco National High School, Bangkilingan, Tabaco City (2023)
  - *Secondary (JHS)*: Tabaco National High School, Bangkilingan, Tabaco City (2021)
  - *Elementary*: Mayon Elementary School, Purok 3, Buang, Tabaco City (2016)
- **Technical Competencies**: Flutter & Dart, UI/UX Prototyping (Figma), Fullstack Web (HTML, CSS, JavaScript, React), Supabase & PostgreSQL, Network Administration.

### ANDRIE B. BARASONA
- **Address**: Zone 4, San Carlos, Tabaco City, Albay, Philippines
- **Contact Number**: 0912-345-6789
- **Email**: `andriebarasona@gmail.com`
- **Educational Background**: Bachelor of Science in Information Technology, Polytechnic Institute of Tabaco (2021–Present).
- **Technical Competencies**: Fullstack Mobile & Backend Development, Dart, Supabase BaaS, Deno Edge Functions, API Integration.

### JONATHAN M. BINO
- **Address**: Panal, Tabaco City, Albay, Philippines
- **Contact Number**: 0923-456-7890
- **Email**: `jonathanbino@gmail.com`
- **Educational Background**: Bachelor of Science in Information Technology, Polytechnic Institute of Tabaco (2021–Present).
- **Technical Competencies**: Quality Assurance, Automated Unit Testing, System Documentation, Statistical Psychometric Data Analysis (SPSS 28, Excel).
