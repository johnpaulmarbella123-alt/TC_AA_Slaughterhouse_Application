---
title: "Results - Operation Management Application for AA Slaughterhouse of Tabaco City"
category: "Capstone Manuscript"
format: "IMRaD"
section: "RESULTS"
last_updated: 2026-11-25
tags:
  - capstone
  - imrad
  - results
---

# RESULTS

## Information Requirements

This section presents and explains the empirical results gathered from the stakeholder interviews, on-site operational observations, and workflow analyses conducted at the Tabaco City "AA" Slaughterhouse in Zone 5 San Carlos, Tabaco City, Albay. The discussion focuses on identifying the critical data elements and information requirements necessary for designing and developing the decoupled enterprise system across its three primary architectural sub-domains.

### A. Sub-Domain A: Intake Booking, Per-Head Lot Details, Lairage Queueing, and Permit Information Requirements

The operational data presented in Table 1 outlines the essential information requirements needed by the developed system to support remote mobile reservations, walk-in counter intake, per-head animal tracking (`animals_in_lot`), holding corral capacity management, statutory permit attachment, and physical gate verification. These requirements ensure that receiving clerks can triage incoming bookings rapidly, assign physical ear-tags and permanent dealer markings, enforce humane holding pen quotas, and prevent diseased or uncertified animals from entering the abattoir grounds.

The Customer & Origin Data Requirements category captures the personnel, dealership, and ownership parameters necessary to establish animal origin traceability. This includes the customer's legal name, contact number, municipality and barangay origin address, permanent dealer marking tag, and account role (`client`). The Per-Head Livestock & Document Parameters category captures species classification, individual animal lot entries submitted via the mobile **Animals in Lot** builder (color, barangay/municipality origin, optional sex, and optional live weight), total head count (`animal_count`), and photo captures of statutory permits verified with on-device OCR—including the Veterinary Health Certificate (VHC), Livestock Shipping Permit, Business Permit, and Barangay Proof of Ownership. The Queue, Ear-Tagging & Lairage Allocation Data category manages daily capacity limits, partitions requests into Barangay vs. Market queues, records Clerk/Admin-assigned physical **Ear-Tag #** identifiers per head upon receiving approval, and tracks customer self-cancellations (`cancelled` status with reason and timestamp) prior to animal arrival.

#### Table 1. Sub-Domain A: Intake Booking, Per-Head Lot Details, Lairage Queueing, and Permit Information Requirements

| Customer & Origin Data Requirements | Per-Head Livestock & Document Parameters | Queue, Ear-Tagging & Lairage Allocation Data |
| :--- | :--- | :--- |
| Customer / Dealer Full Legal Name | Livestock Species (`Pig/Hog`, `Cattle`, `Carabao`, `Goat`, `Sheep`) | Preferred Slaughter Date & Daily Capacity Quota |
| Contact Telephone Number & OTP-Verified Account | Per-Head Animals in Lot (`animals_in_lot`: Color, Origin, Sex, Live Wt) | Intake Request Category (`Barangay` vs. `Market`) |
| Farm Origin Address (Province, Municipality, Barangay) | Total Head Count (`animal_count`) & Summed Live Weight (kg) | Staff-Assigned Physical Ear-Tag # per Head (`Auto #1` / Tag ID) |
| Permanent Regular Dealer Marking Tag (`marking`) | Veterinary Health Certificate (VHC) Image URL & OCR Check | Request Status (`pending`, `approved`, `doc_verified`, `cancelled`) |
| Market Name & Stall Number (Market Dealers) | Livestock Shipping Permit / Business Permit Image URL | Customer Self-Cancellation Reason & Timestamp (`cancelled_at`) |
| Client Account Role (`client` in `profiles`) | Barangay Clearance & Proof of Ownership Image URL | Document Verification Notes & Staff Notification Trigger |

---

### B. Sub-Domain B: Veterinary Inspection, Carcass Weighing, and Condemnation Information Requirements

Table 2 outlines the operational data structures governing clinical ante-mortem evaluation, per-head ear-tag verification, slaughter processing line stages, post-mortem pathology examination, carcass weighing, and statutory condemnation notice generation. These parameters ensure that clinical diagnoses are accurately captured, preventing the commercial distribution of unwholesome or uninspected meat products.

The Ante-Mortem Clinical Data Requirements category captures live animal health conditions, physical ear-tag cross-checks against the received `animals_in_lot` roster, quarantine confinement routing, and Separate Facility emergency slaughter flags for non-infectious DOA cases. The Process Stage & Pathology Parameters category tracks real-time progress across slaughter line stations, supports partial batch outcomes (`passed_count` vs. `condemned_count`), and logs visceral organ examinations. The Carcass & Legal Certification Data category records certified net dressed carcass weights, generates official digital Meat Inspection Certificates (MIC), and archives legal Condemnation Slips (`CS-YYYY-XXX`) for condemned meat under Republic Act No. 9296.

#### Table 2. Sub-Domain B: Veterinary Inspection, Carcass Weighing, and Condemnation Information Requirements

| Ante-Mortem Clinical Data Requirements | Process Stage & Pathology Parameters | Carcass & Legal Certification Data |
| :--- | :--- | :--- |
| Ante-Mortem Status (`Passed`, `Suspect`, `Failed`, `Separate Facility`) | Slaughter Process Stage (`Ante-Mortem` &rarr; `Slaughtering` &rarr; `Post-Mortem`) | Net Dressed Carcass Weight (kg) |
| Per-Head Ear-Tag #, Color, Sex & Origin Verification Roster | Post-Mortem Status (`Passed`, `Partial Condemnation`, `Condemned`) | Meat Inspection Certificate (MIC) Reference ID |
| Confinement / Quarantine Routing & Confinement Duration (Days) | Partial Batch Tally (`passed_count` & `condemned_count`) | Certifying NMIS Meat Inspector Full Name |
| Clinical Symptom Observations & Veterinary Findings | Pathological Diagnosis & Affected Organs Log | Digital Condemnation Slip Number (`CS-YYYY-XXX`) |
| Separate Facility Non-Infectious Emergency Cause | Seizure & Disposal Confirmation Notes | Inspection Completion Timestamp |

---

### C. Sub-Domain C: Municipal Cashiering, Xendit Checkout, Audit Trail, and Statutory Reports Information Requirements

To support municipal fiscal accountability, automated tariff computation, tamper-evident auditing, and statutory compliance, Table 3 outlines the data structures governing the cashiering console, Xendit online payment integration, meat releasing, immutable staff audit logs, customer feedback, and official reporting.

The Municipal Tariff & Billing Requirements category encompasses the dynamic fee parameters established by Tabaco City revenue ordinances—evaluating base facility fees, veterinary inspection dues, holding corral charges, variable post-mortem fees based on certified carcass weight, delivery van fees for Market requests, and cold-storage/late-pickup penalties. The Xendit Checkout & Receipt Parameters category manages online checkout sessions (GCash, Maya, Cards, GrabPay), Cash Over-the-Counter / Cash on Pickup verification by clerks, transaction references, and official receipt numbers (`RCP-YYYY-XXX`). The Releasing, Audit Trail & Reporting Data category captures meat release timestamps and authorized representative handoff records, immutable Admin-only Staff Audit Logs (`audit_logs`), customer satisfaction ratings and comments (`reviews`), Illegal Slaughter Report submissions (`reports`), and daily, weekly, monthly, or custom date-range payloads for legal-size NMIS PDF reports and Excel-ready CSV exports.

#### Table 3. Sub-Domain C: Municipal Cashiering, Xendit Checkout, Audit Trail, and Statutory Reports Information Requirements

| Municipal Tariff & Billing Requirements                        | Xendit Checkout & Receipt Parameters                                         | Releasing, Audit Trail & Reporting Data                                                    |
| :------------------------------------------------------------- | :--------------------------------------------------------------------------- | :----------------------------------------------------------------------------------------- |
| Veterinary Health Certificate Fee (₱50.00)                     | Payment Channel (`Cash` vs. `Xendit Online: GCash/Maya/Card/GrabPay/QR Ph`)  | Meat Release Status (`released`), Timestamp (`released_at`) & Clerk ID                     |
| Permit to Slaughter Fee (₱60.00)                               | Xendit Invoice ID (`xnd_...`) & Hosted Invoice URL                           | Authorized Representative / Claimant Name & Delivery Driver Details                        |
| Slaughterhouse Facility Fee (₱60.00)                           | Payment Verification Status (`pending` &rarr; `paid` via Clerk Confirmation) | Immutable Staff Audit Logs (`audit_logs`: Actor, Role, Module, Action, Timestamp)          |
| Holding Corral Fee (₱40.00)                                    | Transaction Reference Code & Detected Payment Method                         | Custom Date Range PDF & Excel-Ready CSV Export Payloads                                    |
| Ante-Mortem Inspection Fee (₱40.00)                            | Official Slaughterhouse Receipt (`RCP-YYYY-XXX`) & Printable PDF             | Customer Feedback Ratings (1–5★) & Comments (`reviews`)                                    |
| Post-Mortem Rate (₱5.00 × Carcass Weight kg)                   | Total Fee, Balance (`0.00` when settled) & Cashier Audit Record              | Illegal Slaughter Report Details, Location, Photo Evidence & Case Status (`reports`)       |
| Delivery Van Fee (₱60.00, Market) & Cold Storage Fee (₱150.00) | Automated Customer Receipt & Staff Bell Notifications                        | Legal-Size NMIS Daily Production PDF & Resend Email Transmittal Log (`nmic_transmissions`) |

---

---

## Features of the Developed System

The developed Operation Management Application for AA Slaughterhouse of Tabaco City encompasses an integrated suite of web and mobile interfaces designed to streamline abattoir intake, per-head ear-tag tracking, veterinary inspection triage, multi-tender payment processing, meat releasing, statutory reporting, and tamper-evident administrative auditing.

Figure 3 illustrates the **Staff Authentication & Role-Based Access Gateway**, which serves as the secure perimeter for all internal operations. Built using Supabase Auth and synchronized with `public.profiles` and `system_settings`, the gateway authenticates personnel and enforces strict Role-Based Access Control (RBAC) across the facility's three official staff roles—**Admin**, **Clerk**, and **Inspector**—while mobile customers authenticate separately into the Flutter customer portal. Only the **Admin** role has access to System Settings, Staff Account Management (create, reset password, deactivate, delete), Customer Account Management, and the immutable **Audit Logs** trail.

```mermaid
graph TD
    subgraph Figure 3: Staff Authentication & Role-Based Access Gateway
        Login["Staff Login Form<br/>(Email & Encrypted Password)"] --> AuthEngine["Supabase Auth & RBAC Engine<br/>(Validates JWT & Staff Role)"]
        AuthEngine --> RoleCheck{"Check Assigned Staff Role"}
        RoleCheck -- "role = Admin" --> MasterDash["Full Admin Portal: Dashboard, All Modules,<br/>Reports & Audit Logs, Settings & Staff Control"]
        RoleCheck -- "role = Clerk" --> ClerkModule["Clerk Workspace: Receiving & Ear-Tagging,<br/>Document Verification, Cashiering & Releasing"]
        RoleCheck -- "role = Inspector" --> InspModule["Inspector Workspace: Ante-Mortem,<br/>Slaughter Line, Post-Mortem & Condemnation"]
    end
```

Figure 3. Staff Authentication & Role-Based Access Gateway

Figure 4 presents the **Customer Portal Mobile Home & Status Timeline**, functioning as the mobile entry point for commercial meat dealers and backyard raisers. Built with Flutter, the interface displays active livestock processing milestones in real time (`Intake Approved` $\rightarrow$ `Doc Verified` $\rightarrow$ `Slaughtering` $\rightarrow$ `Ready for Payment` $\rightarrow$ `Meat Released`), alongside quick shortcuts for scheduling new slaughter bookings, reviewing invoices, and accessing digital receipts.

Figure 4. Customer Portal Mobile Home & Status Timeline

Figure 5 shows the **Intake Schedule Booking & Animal Specification Interface**, which allows customers to select livestock species (Hog, Cattle, Carabao, Goat), enter head counts, designate distribution channels (Barangay meat stalls vs. Tabaco City Public Market), and select preferred slaughter dates. The underlying engine executes automated quota checks against daily corral capacity limits, preventing overbooking.

Figure 5. Intake Schedule Booking & Animal Specification Interface

Figure 6 illustrates the **Statutory Document & Permit Upload Interface**, which integrates camera and document picker APIs. Meat dealers capture and attach high-resolution images of Veterinary Health Certificates (VHC), Livestock Shipping Permits, and Barangay Clearances, which are uploaded directly to the secure `request-documents` Supabase Storage bucket.

Figure 6. Statutory Document & Permit Upload Interface

Figure 7 shows the **Admin Intake Triage & Holding Pen Allocation Console**, deployed at the abattoir receiving counter. The console partitions incoming bookings into tabbed queues (*Barangay Requests* vs. *Market Requests*). Receiving staff inspect pen occupancy and click "Approve" to lock the schedule or "Reject" with automated SMS/push notification feedback to the client.

Figure 7. Admin Intake Triage & Holding Pen Allocation Console

Figure 8 displays the **Document Verification & Physical Compliance Gateway**. When livestock arrive physically at the abattoir gate, receiving officers cross-check physical ear tags and brands against uploaded permits. Clicking "Verify Documents" transitions the transaction to `doc_verified` and initializes the clinical inspection record.

Figure 8. Document Verification & Physical Compliance Gateway

Figure 9 presents the **Ante-Mortem Inspection & Corral Clinical Logbook**, enabling veterinary inspectors to conduct pen examinations. Inspectors record live animal clinical status (*Passed*, *Suspect*, *Failed*). Flagging an animal as *Failed* immediately initiates the statutory condemnation workflow.

Figure 9. Ante-Mortem Inspection & Corral Clinical Logbook

Figure 10 illustrates the **Slaughter Line Process Stage Tracking Board**, a tablet-optimized interactive board deployed along the slaughter floor. Abattoir workers advance animal batches through operational stages: *Stunning*, *Bleeding*, *Scalding & Dehairing*, and *Evisceration & Splitting*.

Figure 10. Slaughter Line Process Stage Tracking Board

Figure 11 displays the **Post-Mortem Veterinary Examination Station**. Post-mortem inspectors examine internal viscera (lungs, liver, heart, kidneys) and carcass lymph nodes for pathological lesions. Wholesome carcasses are marked *Passed*, while contaminated portions are flagged for condemnation.

Figure 11. Post-Mortem Veterinary Examination Station

Figure 12 shows the **Digital Carcass Weighing Scale & MIC Approval Interface**. Inspectors input net dressed carcass weight in kilograms directly from calibrated overhead scales. Saving the weight mutates `requests.status` to `releasable`, generates the digital Meat Inspection Certificate (MIC), and triggers the automated municipal fee invoice.

Figure 12. Digital Carcass Weighing Scale & MIC Approval Interface

Figure 13 presents the **Official Digital Meat Condemnation Slip Preview**. When an animal or carcass is condemned, the system generates an official legal notice (`CS-YYYY-XXX`) specifying the condemnation cause, animal owner, and incineration disposal order under Republic Act No. 9296.

Figure 13. Official Digital Meat Condemnation Slip Preview

Figure 14 shows the **Municipal Tariff Billing & Cashiering Workspace**. Cashiers review the itemized statutory fee breakdown. For physical cash payments, the cashier inputs cash tendered, and the system computes change due and stamps the transaction as `paid`.

Figure 14. Municipal Tariff Billing & Cashiering Workspace

Figure 15 displays the **Xendit Hosted GCash Digital Payment Gateway**. For cashless payments, the client invokes a serverless Deno Edge Function, redirecting the user to Xendit's secure GCash portal. Webhooks confirm transaction settlement and update database records instantaneously.

Figure 15. Xendit Hosted GCash Digital Payment Gateway

Figure 16 illustrates the **Official Slaughterhouse Receipt & Barcode Gate Pass**. Upon payment settlement, the system compiles an official municipal receipt (`RCP-YYYY-XXX`) containing an encrypted 2D QR gate pass token, itemized fee breakdown, and customer metadata.

Figure 16. Official Slaughterhouse Receipt & Barcode Gate Pass

Figure 17 presents the **Meat Releasing & Dispatch Confirmation Console**. Gate officers scan the driver's QR gate pass at the loading dock. Upon verifying that the invoice is paid and the meat is certified, the officer clicks "Confirm Release", recording `requests.released_at = NOW()` and setting status to `completed`.

Figure 17. Meat Releasing & Dispatch Confirmation Console

Figure 18 shows the **Illegal Slaughter Whistleblower Reporting & Investigation Console**, providing a citizen reporting channel with anonymous toggling, GPS geolocation capture, and photo evidence upload, paired with an administrative case investigation dashboard.

Figure 18. Illegal Slaughter Whistleblower Reporting & Investigation Console

---

### Recent Production Enhancements Implemented

In response to operational field testing and stakeholder validation at the Tabaco City "AA" Slaughterhouse, the following production modules were integrated into the final deployed system:

1. **Mandatory Meat Dealers Directory Enforcement & Per-Head Origin Synchronization**: Before any walk-in slaughter request can be saved in the Receiving Console, the system verifies that the dealer is registered in the authoritative `public.regular_dealers` directory (offering an inline **Register Walk-In Meat Dealer** modal that persists immediately to Supabase with collision-free `dealer_number` assignment). Per-head `Origin (Brgy/Mun)` fields automatically synchronize live with the selected City/Municipality and Barangay while remaining individually editable per head.
2. **Structured Condemnation Slip Generation (`CS-YYYY-####`)**: Inside Slaughter & Inspection, inspectors can toggle a checkbox-gated **Record Condemnation Slip** card to log Partial or Whole Condemnation, condemned organ/part, condemned weight (kg), and veterinary pathology reason, generating an auditable condemnation slip directly linked to the lot.
3. **Cash Tendered & Auto-Calculated Change Due**: The Payment & Cashiering console captures exact `amount_tendered` and auto-calculates `change_amount` (with quick-amount chips and insufficient-cash validation) for both walk-in cash settlements and Cash-on-Pickup verifications, printing both values on official PDF receipts and mobile customer receipts.
4. **Manual Walk-In Customer SMS Notifications**: Staff can trigger stage-specific SMS notifications (Receiving, Inspection, Payment, and Meat Pickup Ready) with inline loading (`Sending...`) and confirmation (`Sent ✓`) states through the `send-walkin-sms` Supabase Edge Function supporting Semaphore (`TCAASlaught`) and TextBee.
5. **Full Real-Time Transaction Synchronization (`AdminRealtimeHub`)**: All Admin, Clerk, and Inspector screens—Dashboard, Receiving, Document Verification, Slaughter & Inspection, Cashiering, Meat Releasing, Reports & Records, and the Staff Notification Bell—receive instant (<1s) Postgres Realtime updates via a single auto-reconnecting WebSocket channel.
6. **Branded Mobile Startup, Offline Connectivity Guard, and Web APK Portal**: The Android mobile application displays a branded City of Tabaco seal splash loader and a zero-plugin `NoInternetOverlay` with automatic recovery when connectivity drops, distributed via a dedicated mobile-friendly web portal (`https://tabaco-abattoir-app.vercel.app`).

---

## System Architecture

In modern software engineering, system architecture serves as the fundamental structural framework that governs how software applications are designed, executed, and maintained over time. According to Campoverde-Molina et al. (2021), software architecture represents a structured set of patterns and guidelines that define the logical layout of a system, orchestrating the interaction between various technical components and ensuring alignment across development teams. Rather than focusing merely on isolated coding implementations, system architecture provides a holistic blueprint that balances functional capabilities with critical non-functional requirements such as scalability, security, maintainability, and universal accessibility (Campoverde-Molina et al., 2021).

Applied to the **Operation Management Application for AA Slaughterhouse of Tabaco City**, the system adopts a decoupled, cloud-native multi-tier architecture that cleanly separates client presentation, serverless business logic, real-time synchronization, and relational data persistence:

1. **Presentation Tier (Cross-Platform Clients & Web Distribution):** Consists of the native Android **Customer Mobile Application** (`mobile_app`, distributed via the Vercel static portal at `https://tabaco-abattoir-app.vercel.app`) for remote slaughter bookings, permit uploads, live tracking, Xendit GCash checkout, and whistleblower reporting, alongside the role-based **Administrative Operations Console** (`admin_panel`, hosted on Vercel at `https://web-ten-sooty-86.vercel.app`) tailored for Administrators, Receiving Clerks, Veterinary Meat Inspectors, and Municipal Cashiers.
2. **Application & Integration Tier (Serverless Edge Functions & External Gateways):** Executed on Supabase Deno Edge Functions (`create-gcash-payment`, `send-walkin-sms`, and `receive-walkin-sms`) to isolate sensitive API credentials, create and verify Xendit Invoice API v2 payment transactions, and dispatch JWT-authenticated Walk-In SMS alerts via Semaphore (`TCAASlaught` Sender ID) with automatic fallback to the TextBee Android gateway.
3. **Real-Time Synchronization & Data Persistence Tier (Supabase Cloud):** Centered on **PostgreSQL 15+** with strict ACID transactions, **GoTrue JWT Authentication**, database-enforced **Row-Level Security (RLS)** (`public.is_admin()` / `public.is_staff()`), encrypted binary **Storage Buckets** (`request-documents`, `report-evidence`, `avatars`), and **Supabase Postgres Realtime** (`supabase_realtime` publication with `REPLICA IDENTITY FULL`) feeding the multiplexed `AdminRealtimeHub` WebSocket channel for sub-second updates across all Admin and Clerk stations.

---

## System Design

The system design explains the core components, structure, and data flow of the proposed Operation Management Application for AA Slaughterhouse of Tabaco City. It provides a comprehensive roadmap for how the system functions to meet municipal abattoir needs.

### Conceptual Design

The conceptual framework logically maps the proposed project’s lifecycle, from resource allocation to the final outcome. The Input column catalogs necessary resources such as user requirements, statutory regulations, and development tools. The Process section defines the Rapid Application Development stages and core system engine workflows. The Output section specifies the tangible deliverables, including the mobile portal, administrative console, and statutory documents.

```mermaid
graph TD
    subgraph Figure 19: Conceptual Design Diagram (Input-Process-Output Framework)
        subgraph INPUT
            I1["REQUIREMENTS & DATA<br/>• Customer & Livestock Details<br/>• Login Credentials & RBAC Roles<br/>• Livestock Specifications (Hog/Cattle)<br/>• Slaughter Schedule Request (Barangay/Market)<br/>• Statutory Documents (VHC, Permits)<br/>• Payment Preferences (GCash / Cash)<br/>• Whistleblower Reports (GPS & Photos)"]
            I2["KNOWLEDGE BASE<br/>• NMIS R.A. 9296 Standards<br/>• Tabaco City Tariff Schedule<br/>• Veterinary Pathology Rules"]
        end

        subgraph PROCESS
            P1["SOFTWARE DEVELOPMENT (RAD)<br/>• Requirements Analysis<br/>• Interactive Prototyping"]
            P2["SYSTEM WORKFLOW ENGINE<br/>• Authentication & Role Validation<br/>• Request Triage & Allocation<br/>• Document Compliance Verification<br/>• Ante & Post-Mortem Inspection<br/>• Slaughter Line Process Tracking<br/>• Carcass Weighing & Fee Billing<br/>• Xendit Digital Gateway Flow<br/>• Legal MIC & PDF Report Generation<br/>• Realtime Push Notification Sync"]
        end

        subgraph OUTPUT
            O1["CUSTOMER MODULE<br/>• Schedule Booking & Tracking<br/>• Digital Receipt (RCP-YYYY-XXX)<br/>• Condemnation Notice (CS-YYYY-XXX)<br/>• Whistleblower Tip Confirmation"]
            O2["ADMIN & INSPECTION MODULE<br/>• Intake Triage & Holding Queues<br/>• Ante/Post-Mortem Clinical Logs<br/>• Net Carcass Weight Records<br/>• Cashiering & Fee Reconciliation<br/>• Daily Production Legal PDF Reports<br/>• Gate Pass Meat Dispatch Logs"]
        end

        INPUT --> PROCESS
        PROCESS --> OUTPUT
        OUTPUT -. "Continuous Operational Feedback" .-> INPUT
    end
```

Figure 19. Conceptual Design Diagram

---

### Logical Design

Logical design represents an abstract, implementation-independent blueprint of the proposed information system. It translates high-level stakeholder requirements and business processes into formal structural, behavioral, and relational specifications.

#### Proposed System Flowchart

The Proposed System Flowchart depicted in Figure 20 defines the dual-track operational algorithm, role-based dispatcher, decision trees, and cross-functional interactions governing animal intake, clinical triage, payment processing, meat release, and administrative oversight within the Tabaco City Slaughterhouse. Immediately upon launching the system, the **Account Type / Platform Router** branches into two synchronized tracks with their respective authentication protocols:

1. **Track 1: Internal Staff Cascading Role Dispatcher (`Internal User — Web Admin Portal`)**:
   - **Staff Authentication (`Staff Authenticated?`)**: Internal abattoir personnel authenticate strictly via administrator-provisioned **Email & Password** credentials (`signInWithPassword`) without public registration or OTP requirements.
   - **Administrator (`Is Admin? == Yes`)**: Routes to the **Admin Workstation**. While retaining full superuser access across all operational modules (Receiving, Document Verification, Slaughter Inspection, Cashiering, Meat Releasing), the Administrator's primary focus centers on **Reports & Records**—specifically compiling the official Daily Slaughterhouse Production Report (formatted as a legal-sized 8.5" × 14" document complying with National Meat Inspection Service [NMIS] regulatory standards), generating municipal fiscal audit ledgers, and investigating whistleblower incident dossiers for inter-agency enforcement with the City Veterinary Office (CVO) and Philippine National Police (PNP).
   - **Receiving Clerk & Cashier (`Is Clerk? == Yes`)**: Routes to the **Clerk Workstation**, governing front-of-house intake and financial settlement: (a) *Receiving & New Requests* (evaluating daily corral capacity and barangay/market delivery quotas), (b) *Document Verification* (auditing physical livestock ear-tags against uploaded Veterinary Health Certificates and shipping permits), (c) *Payment & Cashiering* (computing municipal tariffs, accepting over-the-counter cash tendered or verifying digital Xendit webhook settlements, and issuing Official Receipts `RCP-YYYY-XXX`), and (d) *Meat Releasing* (scanning the cryptographically signed QR gate pass at the dispatch loading dock and stamping `released_at = NOW()`).
   - **Veterinary Meat Inspector (`Is Inspector? == Yes`)**: Routes to the **Inspector Workstation**, commanding abattoir floor operations and biological safety checks: (a) *Clinical Ante-Mortem Inspection* at holding pens (quarantining or incinerating unfit livestock under Condemnation Slip `CS-YYYY-XXX`), (b) *Slaughter Operations Line Supervision* across hygienic stations (stunning, bleeding, scalding/dehairing, evisceration, splitting), (c) *Post-Mortem Visceral Pathology* on carcasses and offal, and (d) *Calibrated Carcass Weighing (kg)* and stamping digital Meat Inspection Certificates (MIC).

2. **Track 2: Customer / Client Service Pipeline (`Customer / Client — Mobile App`)**:
   - **Customer Authentication & Mobile Sign-Up OTP (`Customer Authenticated?`)**: Returning customers sign in using their registered Email/Password, while new customers registering on the mobile application must complete **Sign-Up with One-Time Password (OTP) Verification** to validate account ownership.
   - **Action Type Selection**: Allows registered meat dealers, market vendors, or walk-in citizens to choose between filing a *Whistleblower Tip* (attaching GPS geolocation and photographic evidence of clandestine slaughter) or initiating a *Slaughter Service Request*.
   - **End-to-End Service Progression & Cross-Functional Gatekeeping**: The customer's slaughter request progresses sequentially through each physical and digital gate—Intake Approval $\rightarrow$ Document Verification $\rightarrow$ Ante-Mortem Inspection $\rightarrow$ Slaughter Operations Line $\rightarrow$ Post-Mortem Inspection $\rightarrow$ Carcass Weighing & MIC $\rightarrow$ Municipal Fee Computation $\rightarrow$ Multi-Channel Payment Settlement $\rightarrow$ Dispatch Loading Dock Verification $\rightarrow$ Confirmed Pickup. Dotted cross-links explicitly illustrate how the Clerk, Inspector, and Administrator workstations drive each stage of the customer's transaction lifecycle.
   - **Multi-Channel Payment Gateway**: Expanding beyond single-wallet GCash, the payment stage integrates a comprehensive **Xendit Multi-Channel Online Gateway** supporting **GCash, Maya, GrabPay, Visa/Mastercard credit and debit cards, and national QR Ph standards** with automated serverless webhook signature validation (`Status == 'paid'`), operating alongside traditional municipal over-the-counter cash cashiering.

```mermaid
flowchart TD
    Start([Start]) --> AccountType{"Account Type?"}

    %% ─── AUTHENTICATION & ROLE ROUTING ───
    AccountType -- "Staff" --> StaffAuth{"Staff Authenticated?"}
    StaffAuth -- "No" --> StaffLogin["Staff Login"] --> StaffAuth
    StaffAuth -- "Yes" --> IsAdmin{"Admin?"}

    IsAdmin -- "No" --> IsClerk{"Clerk?"}
    IsClerk -- "No" --> IsInspector{"Inspector?"}

    AccountType -- "Customer" --> CustAuth{"Customer Authenticated?"}
    CustAuth -- "No" --> CustLogin["Login / Sign-Up (OTP)"] --> CustAuth

    %% ─── STAGE 1: CUSTOMER REQUEST ───
    subgraph Stage1 ["Stage 1: Customer Request [Customer]"]
        CustAuth -- "Yes" --> ActionType{"Action Type?"}
        ActionType -- "Whistleblower" --> WbSubmit["Submit Illegal Report"]
        ActionType -- "Slaughter Service" --> SubmitReq["Submit Request"]
    end

    %% ─── STAGE 2: INTAKE & DOCS ───
    subgraph Stage2 ["Stage 2: Intake & Verification [Clerk]"]
        SubmitReq --> IntakeApp{"Intake Approved?"}
        IntakeApp -- "No" --> RejectNotif["Reject & Notify"]
        IntakeApp -- "Yes" --> DocsVer{"Docs Verified?"}
        DocsVer -- "No" --> CancelNotif["Cancel & Notify"]
    end

    %% ─── STAGE 3: SLAUGHTER & INSPECTION ───
    subgraph Stage3 ["Stage 3: Slaughter & Inspection [Inspector]"]
        DocsVer -- "Yes" --> AnteExam{"Ante-Mortem Passed?"}
        AnteExam -- "No" --> CondemnAnte["Condemn & Notify"]
        AnteExam -- "Yes" --> SlaughterLine["Slaughter Line"]
        SlaughterLine --> PostExam{"Post-Mortem Passed?"}
        PostExam -- "No" --> CondemnPost["Condemn & Confiscate"]
        PostExam -- "Yes" --> WeighMIC["Weigh Carcass & MIC"]
    end

    %% ─── STAGE 4: PAYMENT & MEAT RELEASE ───
    subgraph Stage4 ["Stage 4: Payment & Release [Clerk / Customer]"]
        WeighMIC --> ComputeFees["Compute Fees"]
        ComputeFees --> PayMethod{"Payment Method?"}
        PayMethod -- "Online" --> OnlinePay["Online (GCash/Maya/Card/QR)"]
        PayMethod -- "Cash" --> CashPay["Cash Payment"]
        OnlinePay --> PayVerified{"Payment Verified?"}
        CashPay --> PayVerified
        PayVerified -- "No" --> PayMethod
        PayVerified -- "Yes" --> ReceiptPass["Issue Receipt & QR Pass"]
        ReceiptPass --> QRValid{"QR Gate Pass Valid?"}
        QRValid -- "No" --> QRValid
        QRValid -- "Yes" --> ConfirmPickup["Confirm Pickup"]
    end

    %% ─── STAGE 5: REPORTS & RECORDS ───
    subgraph Stage5 ["Stage 5: Reports & Records [Admin]"]
        WbSubmit --> WbReview["Investigate Report"]
        ConfirmPickup --> CompilePDF["Compile NMIS Report"]
        WbReview --> UpdateAudit["Update Audit Records"]
        CompilePDF --> UpdateAudit
    end

    %% ─── LOGICAL ROLE HAND-OFFS ───
    IsClerk -- "Yes" --> IntakeApp
    IsClerk -- "Yes" --> ComputeFees
    IsInspector -- "Yes" --> AnteExam
    IsAdmin -- "Yes" --> WbReview
    IsAdmin -- "Yes" --> CompilePDF

    RejectNotif --> EndNode([End])
    CancelNotif --> EndNode
    CondemnAnte --> EndNode
    CondemnPost --> EndNode
    UpdateAudit --> EndNode
```

![[figure20_proposed_system_flowchart.png]]

Figure 20. Proposed System Flowchart (Revised with Counters & Accumulators: `PEN_CNT`, `COLD_CNT`, `TOTAL_HEADS`, `TOTAL_WT`, `TOTAL_REV`, and On-Page Connectors `A`–`F`)

*(Note: Standalone print-ready and editable assets are provided in [figure20_proposed_system_flowchart.png](figure20_proposed_system_flowchart.png), [figure20_proposed_system_flowchart.pdf](figure20_proposed_system_flowchart.pdf), [figure20_proposed_system_flowchart.svg](figure20_proposed_system_flowchart.svg), and [figure20_proposed_system_flowchart.drawio](figure20_proposed_system_flowchart.drawio).)*

---

#### Use Case Diagram

The Use Case Diagram in Figure 21 is a behavioral diagram in the Unified Modeling Language (UML) that captures the functional requirements of a system by modeling the dynamic interactions between external actors and internal system use cases (Sommerville, 2020). It defines the system boundary and illustrates how different user roles engage with specific platform features to achieve operational goals, utilizing `<<include>>` and `<<extend>>` relationships to represent mandatory sub-processes and conditional workflows (Pressman & Maxim, 2020).

The proposed Operation Management Application for AA Slaughterhouse of Tabaco City defines its functional scope across four primary human actors modeled in Figure 21: **Customer / Meat Dealer**, **Receiving Clerk & Cashier**, **Veterinary Meat Inspector**, and **Slaughterhouse Administrator**. On the client side, the **Customer / Meat Dealer** interacts with the mobile portal to *Book Slaughter Schedule* (which `<<includes>>` *Upload Required Documents* and *Select Request Type*), *Track Request Status* (which `<<includes>>` *Receive Push Notifications*), *Settle Municipal Fees* (choosing between multi-channel online checkout via Xendit [GCash, Maya, Cards, QR Ph] or over-the-counter cash), *View Receipt & Gate Pass*, *View Condemnation Slip*, and *Report Illegal Slaughter* (which `<<includes>>` *Attach Location & Photo*). At the facility entry and payment windows, the **Receiving Clerk & Cashier** utilizes the system to *Approve Requests & Assign Pens* (which `<<includes>>` *Check Pen Capacity*), *Verify Required Documents*, *Compute Slaughter Fees*, *Process Cash Payment*, and *Confirm Meat Release* (which `<<includes>>` *Record Release Timestamp*). On the abattoir floor, the **Veterinary Meat Inspector** engages the platform to *Conduct Ante-Mortem Inspection* (which conditionally `<<extends>>` to *Issue Ante-Mortem Condemnation Slip*), *Update Slaughter Stage*, *Perform Post-Mortem Inspection* (which conditionally `<<extends>>` to *Issue Post-Mortem Condemnation Slip*), and *Record Carcass Weight* (which `<<includes>>` *Issue Meat Inspection Certificate (MIC)*). Finally, the **Slaughterhouse Administrator** oversees system governance by executing use cases to *Manage Users & Roles*, *Manage Illegal Slaughter Reports* (which `<<includes>>` *Update Case Status*), *Generate Production Reports*, and *View Dashboard & Records*.

```mermaid
graph TD
    subgraph System["Operation Management Application for AA Slaughterhouse of Tabaco City"]
        direction TB

        subgraph Sub_Client["1. Client Intake & Remote Reservation"]
            direction TB
            UC_Book(["Book Slaughter Schedule"])
            UC_Upload(["Upload Required Documents"])
            UC_Dest(["Select Request Type"])
            UC_Track(["Track Request Status"])
            UC_Notify(["Receive Push Notifications"])
            UC_ReportTip(["Report Illegal Slaughter"])
            UC_GeoPhoto(["Attach Location & Photo"])
            UC_CondemnSlip(["View Condemnation Slip"])

            UC_Book -. "<<include>>" .-> UC_Upload
            UC_Book -. "<<include>>" .-> UC_Dest
            UC_Track -. "<<include>>" .-> UC_Notify
            UC_ReportTip -. "<<include>>" .-> UC_GeoPhoto
        end

        subgraph Sub_Receiving["2. Receiving, Gate Verification & Lairage"]
            direction TB
            UC_Triage(["Approve Requests & Assign Pens"])
            UC_Quota(["Check Pen Capacity"])
            UC_VerifyDocs(["Verify Required Documents"])

            UC_Triage -. "<<include>>" .-> UC_Quota
        end

        subgraph Sub_Vet["3. Veterinary Inspection & Carcass Certification"]
            direction TB
            UC_Ante(["Conduct Ante-Mortem Inspection"])
            UC_AnteFail(["Issue Ante-Mortem Condemnation Slip"])
            UC_Stages(["Update Slaughter Stage"])
            UC_Post(["Perform Post-Mortem Inspection"])
            UC_PostFail(["Issue Post-Mortem Condemnation Slip"])
            UC_Weigh(["Record Carcass Weight"])
            UC_MIC(["Issue Meat Inspection Certificate (MIC)"])

            UC_Ante -. "<<extends>>" .-> UC_AnteFail
            UC_Post -. "<<extends>>" .-> UC_PostFail
            UC_Weigh -. "<<include>>" .-> UC_MIC
        end

        subgraph Sub_Billing["4. Municipal Billing, Cashiering & Dispatch"]
            direction TB
            UC_Bill(["Compute Slaughter Fees"])
            UC_PayGCash(["Pay via GCash"])
            UC_Cash(["Process Cash Payment"])
            UC_Receipt(["View Receipt & Gate Pass"])
            UC_Dispatch(["Confirm Meat Release"])
            UC_ReleaseStamp(["Record Release Timestamp"])

            UC_Bill -. "<<include>>" .-> UC_PayGCash
            UC_Cash -. "<<include>>" .-> UC_Receipt
            UC_Dispatch -. "<<include>>" .-> UC_ReleaseStamp
        end

        subgraph Sub_Admin["5. Administrative Oversight & Statutory Compliance"]
            direction TB
            UC_RBAC(["Manage Users & Roles"])
            UC_Investigate(["Manage Illegal Slaughter Reports"])
            UC_CaseStatus(["Update Case Status"])
            UC_PDF(["Generate Production Reports"])
            UC_Audit(["View Dashboard & Records"])

            UC_Investigate -. "<<include>>" .-> UC_CaseStatus
        end
    end

    Actor_Cust["👤 Customer / Meat Dealer"]
    Actor_Staff["📋💵 Receiving Clerk & Cashier"]
    Actor_Insp["🩺 Veterinary Meat Inspector"]
    Actor_Admin["👨‍💼 Slaughterhouse Administrator"]

    Actor_Cust --> UC_Book
    Actor_Cust --> UC_Track
    Actor_Cust --> UC_ReportTip
    Actor_Cust --> UC_CondemnSlip
    Actor_Cust --> UC_PayGCash
    Actor_Cust --> UC_Receipt

    Actor_Staff --> UC_Triage
    Actor_Staff --> UC_VerifyDocs
    Actor_Staff --> UC_Bill
    Actor_Staff --> UC_Cash
    Actor_Staff --> UC_Dispatch

    Actor_Insp --> UC_Ante
    Actor_Insp --> UC_Stages
    Actor_Insp --> UC_Post
    Actor_Insp --> UC_Weigh

    Actor_Admin --> UC_Triage
    Actor_Admin --> UC_RBAC
    Actor_Admin --> UC_Investigate
    Actor_Admin --> UC_PDF
    Actor_Admin --> UC_Audit
```

![[figure7_use_case_diagram.png]]

Figure 21. Use Case Diagram (Revised — UML 2.5 Compliant)

*(Note: Standalone print-ready and editable assets are provided in [figure7_use_case_diagram.png](figure7_use_case_diagram.png), [figure7_use_case_diagram.pdf](figure7_use_case_diagram.pdf), [figure7_use_case_diagram.svg](figure7_use_case_diagram.svg), and [figure7_use_case_diagram.drawio](figure7_use_case_diagram.drawio).)*

---

#### Class Diagram

	The Class Diagram in Figure 22 models the core domain entity structure, attributes, encapsulation methods, and relational associations governing livestock intake scheduling, clinical meat inspection, municipal tariff billing, and administrative controls within the AA Slaughterhouse of Tabaco City (Sommerville, 2020). The data model isolates system identity and security through the `UserProfile` class, which encapsulates role-based authorization rules (`hasPermission()`) and authentication credential validation (`validateCredentials()`) across customers, receiving clerks, meat inspectors, cashiers, and administrators. Stakeholder engagement and regulatory reporting implement a one-to-many association hierarchy where each `UserProfile` creates one or more `SlaughterRequest` bookings, files `IllegalSlaughterReport` whistleblower records with embedded GPS coordinates and photo evidence, and receives `NotificationRecord` alerts that synchronize real-time push notifications across mobile and web interfaces (Pressman & Maxim, 2020).

	Abattoir floor execution, clinical compliance, and financial auditing are enforced through tightly coupled transactional entities that guarantee ACID consistency. The `SlaughterRequest` entity functions as the primary aggregate root, encapsulating livestock species, head counts, holding pen allocations (`allocatePen()`), and real-time status transitions (`updateStatus()`), while governing three dependent composition entities. Gate compliance is managed by the `DocumentAttachment` class, which encapsulates required document URLs (Barangay Certificate, Business Permit, Proof of Ownership, and Veterinary Certificate) and executes physical gate verification (`verifyGateCompliance()`). Sequential clinical evaluations are enforced by the `SlaughterInspection` entity, which tracks ante-mortem corral assessments (`recordAnteMortem()`), active slaughter line stages (`advanceStage()`), post-mortem visceral findings (`recordPostMortem()`), calibrated net dressed carcass weights, and condemnation reasons. Finally, approved slaughter requests are settled via the `PaymentInvoice` class, which encapsulates municipal tariff calculations (`calculateTariff()`), over-the-counter cash tendering (`settleCash()`), official receipt generation (`RCP-YYYY-XXX`), and Xendit GCash digital gateway verification (`settleGCash()`).

```mermaid
classDiagram
    class UserProfile {
        +UUID id
        +String fullName
        +String phoneNumber
        +String address
        +String role
        +String avatarUrl
        +DateTime createdAt
        +validateCredentials()
        +hasPermission(action)
    }

    class SlaughterRequest {
        +BigInt id
        +UUID userId
        +String customerName
        +String contactNumber
        +String requestType
        +String livestockType
        +int animalCount
        +double liveWeight
        +DateTime preferredDate
        +String buildingPenId
        +String status
        +DateTime createdAt
        +DateTime releasedAt
        +submitRequest()
        +allocatePen(penId)
        +updateStatus(newStatus)
    }

    class DocumentAttachment {
        +BigInt id
        +BigInt requestId
        +String barangayCertificateUrl
        +String businessPermitUrl
        +String ownershipUrl
        +String vetCertificateUrl
        +DateTime uploadedAt
        +uploadRequiredDocuments()
        +verifyGateCompliance()
    }

    class SlaughterInspection {
        +BigInt id
        +BigInt requestId
        +String anteMortem
        +String processStage
        +String postMortem
        +double carcassWeight
        +String inspectorName
        +String condemnationReason
        +recordAnteMortem()
        +advanceStage()
        +recordPostMortem()
    }

    class PaymentInvoice {
        +BigInt id
        +BigInt requestId
        +double amount
        +double balance
        +String paymentMethod
        +String status
        +String receiptNumber
        +String transactionRef
        +DateTime paymentDate
        +calculateTariff()
        +settleCash()
        +settleGCash()
    }

    class IllegalSlaughterReport {
        +BigInt id
        +UUID userId
        +String incidentType
        +String description
        +String locationAddress
        +double latitude
        +double longitude
        +String evidencePhotoUrl
        +String status
        +String investigatorNotes
        +submitReport()
        +updateStatus()
    }

    class NotificationRecord {
        +BigInt id
        +UUID userId
        +String title
        +String message
        +String type
        +bool isRead
        +DateTime createdAt
        +markAsRead()
        +dispatchFCMAlert()
    }

    UserProfile "1" -- "0..*" SlaughterRequest : creates
    UserProfile "1" -- "0..*" IllegalSlaughterReport : files
    UserProfile "1" -- "0..*" NotificationRecord : receives
    SlaughterRequest "1" *-- "1" DocumentAttachment : contains
    SlaughterRequest "1" *-- "1" SlaughterInspection : undergoes
    SlaughterRequest "1" *-- "1" PaymentInvoice : billed_through
```

Figure 22. Class Diagram

---

#### Sequence Diagram

A sequence diagram is a dynamic behavioral diagram in the Unified Modeling Language (UML) that depicts the chronological sequence of interactions and message exchanges between participating objects, actors, and architectural lifelines during a specific system scenario (Sommerville, 2020). By tracing communication events from top to bottom along vertical lifelines, the sequence diagram illuminates how distributed components collaborate across network boundaries to satisfy functional requirements, enforce transactional business rules, and maintain data consistency across system tiers (Pressman & Maxim, 2020).

 The proposed Operation Management Application for AA Slaughterhouse of Tabaco City formalizes the operational lifecycle of meat processing through the end-to-end sequence modeled in Figure 23. The interaction spans three primary human actors (Customer, Receiving Clerk & Cashier, and Veterinary Meat Inspector) and six technical runtime participants (Flutter Mobile App, Flutter Admin Panel, Supabase PostgreSQL Database, Supabase Object Storage, Supabase Edge Functions, and the Xendit Payment API).

```mermaid
sequenceDiagram
    autonumber
    actor Customer as 👤 Customer
    actor Staff as 📋💵 Receiving Clerk & Cashier
    actor Inspector as 🩺 Meat Inspector
    participant Mobile as 📱 Mobile App
    participant Admin as 💻 Admin Panel
    participant DB as 🗄️ PostgreSQL DB
    participant Storage as 📦 Storage Bucket
    participant Edge as ⚡ Edge Function
    participant Xendit as 💳 Xendit API

    %% 1. Intake Booking
    Customer->>Mobile: Fill slaughter intake details & attach permits
    Mobile->>Storage: Upload VHC & Shipping Permits
    Storage-->>Mobile: Return document URLs
    Mobile->>DB: INSERT INTO requests (status='pending')
    DB-->>Admin: Broadcast new request alert

    %% 2. Intake Approval & Verification
    Staff->>Admin: Review booking & allocate holding pen
    Staff->>Admin: Click "Approve Request"
    Admin->>DB: UPDATE requests SET status='approved'
    DB-->>Mobile: Notification: "Schedule Approved"
    
    Staff->>Admin: Examine physical animal & permits at gate
    Staff->>Admin: Click "Verify Documents"
    Admin->>DB: UPDATE requests SET status='doc_verified'
    Admin->>DB: INSERT INTO slaughter_inspection (request_id, process_stage='Lairage')

    %% 3. Ante-Mortem Inspection
    Inspector->>Admin: Conduct corral clinical exam
    alt Ante-Mortem Failed
        Inspector->>Admin: Mark "Failed" & enter clinical diagnosis
        Admin->>DB: UPDATE requests SET status='anti_mortem_failed'
        Admin->>DB: UPDATE slaughter_inspection SET anti_mortem='Failed'
        DB-->>Mobile: Alert: "Ante-Mortem Failed - View Condemnation Slip"
    else Ante-Mortem Passed
        Inspector->>Admin: Mark "Passed" -> Advance to Slaughter Line
        Admin->>DB: UPDATE requests SET status='slaughter_started'
    end

    %% 4. Post-Mortem & Carcass Weighing
    Inspector->>Admin: Examine carcass viscera & input net weight (kg)
    Inspector->>Admin: Click "Save & Approve Release"
    Admin->>DB: UPDATE requests SET status='releasable'
    Admin->>DB: UPDATE slaughter_inspection SET post_mortem='Passed', carcass_weight=W
    Admin->>DB: INSERT INTO payments (request_id, amount=TotalFee, status='pending')
    DB-->>Mobile: Notification: "Inspection Passed - Invoice Ready"

    %% 5. Payment Processing
    alt Pay via GCash
        Customer->>Mobile: Select GCash -> Tap "Pay Now"
        Mobile->>Edge: POST /create-gcash-payment {amount, request_id}
        Edge->>Xendit: POST /v2/invoices (Basic Auth)
        Xendit-->>Edge: Return invoice_url
        Edge-->>Mobile: Return checkoutUrl
        Mobile->>Customer: Open Xendit portal in browser
        Customer->>Xendit: Complete GCash/Maya payment
        Customer->>Mobile: Return to app
        Mobile->>Edge: GET /create-gcash-payment?link_id=xnd_...
        Edge->>Xendit: Verify invoice status (GET /v2/invoices/:id)
        Xendit-->>Edge: status: "PAID"
        Edge-->>Mobile: status: "paid"
        Mobile->>DB: UPDATE payments SET status='paid'
        Mobile->>DB: UPDATE requests SET status='paid'
    else Pay via Cash
        Customer->>Staff: Present queue reference at payment window
        Staff->>Admin: Enter cash tendered & confirm payment
        Admin->>DB: UPDATE payments SET status='paid', payment_method='Cash'
        Admin->>DB: UPDATE requests SET status='paid'
    end

    %% 6. Meat Release
    Staff->>Admin: Validate receipt RCP-YYYY-XXX at dispatch gate
    Staff->>Admin: Click "Confirm Release"
    Admin->>DB: UPDATE requests SET status='completed', released_at=NOW()
    DB-->>Mobile: Notification: "Meat Successfully Dispatched"
```

	Figure 23. Sequence Diagram

The System Sequence Diagram depicted in Figure 23 delineates the chronological message exchanges, operational workflows, and conditional execution paths governing livestock processing within the Tabaco City "AA" Slaughterhouse. By mapping dynamic interactions across human actors, client software interfaces, backend infrastructure, and external payment services, the diagram formalizes the operational lifecycle into six cohesive sequential phases:

1. **Intake Booking and Statutory Document Ingestion (Steps 1–5):** The workflow initiates when a registered customer (meat dealer or backyard raiser) submits a slaughter reservation through the Flutter mobile application. The customer specifies livestock classification, head count, preferred intake schedule, and destination market (*Barangay* or *Public Market*). High-resolution photographic scans of required statutory credentials—specifically the Veterinary Health Certificate (VHC) issued by the City Veterinary Office and the official Shipping Permit—are uploaded directly to the Supabase Object Storage bucket (`request-documents`). Upon receiving the persistent document Uniform Resource Locators (URLs), the mobile client executes an ACID-compliant insert into the `requests` table with an initial state of `status = 'pending'`. The PostgreSQL database engine leverages Supabase Realtime replication over WebSockets to broadcast an immediate intake notification to the admin console.

2. **Intake Approval, Pen Allocation, and Physical Document Verification (Steps 6–12):** At the receiving station, an abattoir clerk reviews the pending intake queue via the Admin Panel, evaluates daily lairage capacity thresholds, and commits holding pen assignments. Selecting "Approve Request" updates the record to `status = 'approved'` and automatically dispatches an asynchronous push notification via Firebase Cloud Messaging (FCM) to the customer's mobile device. Upon the physical arrival of the livestock batch at the facility receiving gate, the clerk conducts an on-site audit matching livestock physical ear-tags and head counts against the digital credentials. Once verified, the clerk triggers "Verify Documents," advancing the database record to `status = 'doc_verified'` and initializing a corresponding tracking entry in the `slaughter_inspection` table with `process_stage = 'Lairage'`.

3. **Ante-Mortem Clinical Inspection and Triage Decision (Steps 13–21):** A licensed Veterinary Meat Inspector conducts clinical ante-mortem examinations within the lairage corrals to detect signs of zoonotic infection, communicable diseases, or physical trauma. The sequence models two deterministic operational paths via an alternative (`alt`) execution frame:
   - *Ante-Mortem Condemnation Flow (`alt Ante-Mortem Failed`):* If animals exhibit symptoms of systemic disease (e.g., African Swine Fever, anthrax, or high fever), the inspector records "Failed" along with clinical diagnostic notes into the inspection workspace. The system immediately updates `requests` to `status = 'anti_mortem_failed'` and sets `slaughter_inspection.anti_mortem = 'Failed'`. A critical notification is pushed to the customer's mobile application, providing access to a legally binding digital Condemnation Slip (`CS-YYYY-XXX`) and directing the immediate isolation and incineration of the animal in accordance with National Meat Inspection Service (NMIS) sanitary guidelines.
   - *Ante-Mortem Approval Flow (`else Ante-Mortem Passed`):* If the livestock is declared sound and fit for human consumption, the inspector marks "Passed." The system updates `requests` to `status = 'slaughter_started'`, authorizing transfer from the lairage corrals into the active slaughter dressing line (stunning, bleeding, scalding, dehairing, and evisceration).

4. **Post-Mortem Visceral Pathology and Carcass Weighing (Steps 22–27):** Following dressing operations, the veterinary meat inspector performs post-mortem pathological examinations on internal organs (liver, lungs, kidneys, spleen, and lymph nodes) and carcass musculature. Wholesome carcasses advance to the calibrated digital scale station, where net dressed carcass weights ($W$ in kilograms) are captured. The inspector records clinical findings and clicks "Save & Approve Release." This action concurrently updates `requests` to `status = 'releasable'`, marks `slaughter_inspection.post_mortem = 'Passed'` with recorded carcass weights, and invokes the municipal tariff calculation engine to insert a billing record into `payments` with `status = 'pending'`. A mobile notification alerts the meat dealer that their carcass has passed inspection and the municipal invoice is ready for settlement.

5. **Dual-Channel Municipal Tariff Settlement (Steps 28–49):** To support financial flexibility and eliminate revenue leakages, the payment sequence accommodates both digital e-wallet settlements and over-the-counter cash transactions:
   - *Digital GCash / E-Wallet Settlement (`alt Pay via Online Gateway`):* The customer selects online payment on the mobile application and initiates checkout. The application dispatches an authenticated HTTP POST request to the Supabase Deno Edge Function (`create-gcash-payment`), which securely communicates with the Xendit Invoice API v2 (`POST /v2/invoices`) using encrypted Basic Authentication (`XENDIT_SECRET_KEY`). Xendit returns a unique hosted invoice URL supporting GCash, Maya, GrabPay, ShopeePay, QR Ph, and cards, which the mobile app opens using in-app browser linking. Upon completing payment authorization on the Xendit hosted portal, the customer returns to the mobile application. Application lifecycle listener hooks detect the return state and execute a status verification call (`GET /create-gcash-payment?link_id=xnd_...`) against the Edge Function, which queries Xendit (`GET /v2/invoices/:id`). Upon confirming status `'PAID'`, the client commits transactional updates marking both `payments` and `requests` records as `status = 'paid'`.
   - *Over-the-Counter Cash Settlement (`else Pay via Cash`):* The customer presents their queue reference number at the abattoir cashier counter. The municipal cashier records the cash tendered in the Admin Panel POS desk. Upon confirming that the tendered amount satisfies the computed tariff, the system computes applicable change, assigns a cash session identifier, and updates `payments` (`payment_method = 'Cash'`, `status = 'paid'`) and `requests` (`status = 'paid'`), automatically compiling an official digital receipt (`RCP-YYYY-XXX`) and generating a cryptographically signed gate pass QR token.

6. **Meat Dispatch Validation and Carcass Release (Steps 50–54):** In the final operational phase, the loading dock release officer scans the hauler's digital QR Gate Pass or verifies the official receipt number via the Admin Panel releasing console. Upon confirming payment integrity and sanitary clearance, the officer clicks "Confirm Release." The system executes an ACID update setting `requests` to `status = 'completed'` and recording the exact physical dispatch timestamp (`released_at = NOW()`). A final push notification informs the customer that the meat has been successfully released, successfully terminating the transaction lifecycle.

This structured message sequencing guarantees operational traceability, eliminates manual record manipulation, enforces mandatory veterinary inspection checkpoints, and ensures that meat cannot be dispatched from the municipal abattoir without prior statutory certification and verified fee settlement.

---

#### Package Diagram

The Package Diagram in Figure 24 models the structural decomposition and modular dependency boundaries of the application codebase.

```mermaid
graph LR
    subgraph UserInterface["User Interface"]
        ui1["Customer Mobile App<br/>Flutter"]
        ui2["Admin Panel<br/>Flutter Web"]
    end

    subgraph UserManagement["User Management"]
        um1["Customer"]
        um2["Receiving Clerk"]
        um3["Meat Inspector"]
        um4["Cashier"]
        um5["Administrator"]
    end

    subgraph OperationsAndInspection["Operations and Inspection"]
        op1["Requests"]
        op2["Document Verification"]
        op3["Slaughter Inspection"]
        op4["Condemnation"]
        op5["Gate Pass"]
    end

    subgraph FinanceAndBilling["Finance and Billing"]
        fn1["Payments"]
        fn2["Cash"]
        fn3["Tariff Engine"]
        fn4["GCash Integration"]
    end

    subgraph ComplianceAndReporting["Compliance and Reporting"]
        cr1["Daily Reports"]
        cr2["PDF Generator"]
        cr3["Whistleblower"]
    end

    subgraph Database["Database"]
        db1["PostgreSQL 15+<br/>Supabase"]
    end

    UserInterface --> UserManagement
    UserManagement --> OperationsAndInspection
    OperationsAndInspection --> FinanceAndBilling
    OperationsAndInspection --> ComplianceAndReporting
    FinanceAndBilling --> Database
    ComplianceAndReporting --> Database
```

Figure 24. Package Diagram

---

---

## Physical Design

### Software Design Pattern

The proposed platform utilizes the **Model-View-Controller (MVC)** architectural design pattern to decouple user interface presentation, operational business logic, and database management, as depicted in Figure 25.

```mermaid
graph TD
    subgraph Figure 25: Decoupled Multi-Tier Software Architecture (MVC Pattern)
        Actor["Users<br/>(Customers, Receiving Staff, Meat Inspectors, Cashiers, Admins)"]

        subgraph "Presentation Tier (View Layer)"
            V1["Customer Mobile App (Flutter Android/iOS)<br/>• Booking intake, Live tracking, GCash checkout, Whistleblower reporting"]
            V2["Admin Console (Flutter Web/Desktop)<br/>• Triage queue, Permit verification, Inspection station, Cashiering, PDF reports"]
        end

        subgraph "Application Tier (Controller Layer)"
            C1["Auth & RBAC Controller (GoTrue & Profiles Sync)"]
            C2["Slaughter Scheduling & Lairage Controller"]
            C3["Veterinary Inspection & Condemnation Controller"]
            C4["Cashiering & Tariff Calculation Engine"]
            C5["Xendit Deno Edge Runtime Service"]
            C6["ReportPdfGenerator Legal Document Engine"]
        end

        subgraph "Persistence Tier (Model Layer)"
            M1["Supabase PostgreSQL Database<br/>(requests, slaughter_inspection, payments, profiles, notifications, reports)"]
            M2["Supabase Object Storage Server<br/>(request-documents, report-evidence, avatars)"]
        end

        Actor -- "User Action / HTTP Interaction" --> Presentation Tier
        Presentation Tier -- "Request Payload / Form Submission" --> Application Tier
        Application Tier -- "ACID SQL Queries / Storage Mutations" --> Persistence Tier
        Persistence Tier -- "Result Set / Public URLs" --> Application Tier
        Application Tier -- "State Models & Business Data" --> Presentation Tier
        Presentation Tier -- "Render UI State & Reactive Stream Updates" --> Actor
    end
```

Figure 25. Decoupled Multi-Tier Software Architecture (MVC Pattern)

### User Interfaces

The user interface (UI) architecture of the proposed system is engineered in accordance with formal Human-Computer Interaction (HCI) paradigms and Web Content Accessibility Guidelines (WCAG 2.1 AA). Visual layouts, high-contrast typography, and ergonomic touch targets are constructed using Flutter's widget architecture, optimizing transaction velocity, eliminating data-entry ambiguity, and mitigating operational cognitive load across varying abattoir environments—from wet, noisy lairage corrals to rapid frontline cashier counters.

---

	## System Architecture

System architecture serves as the fundamental structural framework governing how software applications are designed, executed, and maintained over time (Campoverde-Molina et al., 2021).

### Architectural Design

The Architectural Design depicted in Figure 26 delineates the three-tier client-server topology governing data flows, security boundaries, and operational processing across the Operation Management Application for AA Slaughterhouse of Tabaco City. At the presentation boundary, client workloads are partitioned into two dedicated client applications: the customer-facing mobile application for livestock raisers and dealers, and the administrative console for abattoir staff and inspectors.

```mermaid
graph TD
    subgraph Figure 26: Architectural Design of the System
        subgraph "Users & Devices"
            U1["Customers / Farmers / Dealers<br/>(Android / iOS Smartphones)"]
            U2["Abattoir Staff & Meat Inspectors<br/>(Desktop PC / Tablets)"]
        end

        subgraph "Applications Tier"
            App1["Customer Mobile Application<br/>(Flutter Native Client)"]
            App2["Admin & Operations Management Console<br/>(Flutter Web / Desktop)"]
        end

        subgraph "Central Backend Engine (Supabase BaaS)"
            Engine1["Supabase Platform Core<br/>(Auth, Edge Compute, Storage, Realtime)"]
        end

        subgraph "Data Storage Tier"
            DB1[("PostgreSQL Database<br/>(Relational Operational Data)")]
            DB2[("Supabase Object Storage<br/>(Permits, Evidence, Photos)")]
        end

        U1 --> App1
        U2 --> App2
        App1 -- "HTTPS REST / Realtime" --> Engine1
        App2 -- "HTTPS REST / Realtime" --> Engine1
        Engine1 --> DB1
        Engine1 --> DB2
    end
```

	Figure 26. Architectural Design

---

### Deployment Diagram

The Deployment Diagram depicted in Figure 27 formalizes the physical runtime topology, containerized execution nodes, transport security protocols, and external payment network bridges governing the system.

```mermaid
graph TD
    subgraph ClientDevices["Client Devices"]
        direction TB
        comp1["&lt;&lt;component&gt;&gt;"]
        app1["Customer Mobile App - Flutter Android/iOS"]
        app2["Admin Panel - Flutter Web/Desktop"]
    end

    subgraph BackendServer["Backend Server - Supabase BaaS"]
        direction TB
        comp2["&lt;&lt;component&gt;&gt;"]
        svc1["Authentication, Edge Functions, Realtime, and Storage Engine"]
    end

    subgraph DatabaseServer["Database Server"]
        direction TB
        comp3["&lt;&lt;component&gt;&gt;"]
        db1["PostgreSQL 15+ and Object Storage via Supabase"]
    end

    subgraph ExternalServices["External Services"]
        direction TB
        comp4["&lt;&lt;component&gt;&gt;"]
        ext1["Xendit API, PSGC API, and Firebase Cloud Messaging"]
    end

    ClientDevices -. "HTTPS / TLS 1.3" .-> BackendServer
    BackendServer -. "SQL / Storage" .-> DatabaseServer
    BackendServer -. "REST API" .-> ExternalServices
```

Figure 27. Deployment Diagram

---

---

## System Implementation

The system was implemented using a phased, cloud-first deployment strategy designed to minimize infrastructure overhead for the Local Government Unit of Tabaco City while maintaining high availability, strict role-based security, and zero-downtime updates.

### 1. Cloud Backend & Database Deployment (Supabase)
All relational schemas, triggers, and security policies were deployed to the production Supabase Cloud project (`jacgcceaxblwgdxaeaqk`) running PostgreSQL 15+. Deployment was executed through versioned SQL migrations (`supabase/migrations/`) covering:
- Core operational tables (`requests`, `slaughter_inspection`, `payments`, `profiles`, `regular_dealers`, `reports`, `notifications`, `staff_notifications`, `nmic_transmissions`, `audit_logs`, and `system_settings`).
- Hardened Row-Level Security (RLS) policies utilizing `SECURITY DEFINER` helper functions (`public.is_admin()` and `public.is_staff()`) to ensure customers can access only their own records while authorized Admin, Clerk, Inspector, and Cashier personnel can execute their designated workflows.
- Supabase Realtime publication (`supabase_realtime`) with `REPLICA IDENTITY FULL` enabled on `requests`, `payments`, and `slaughter_inspection` for sub-second cross-station synchronization.
- Serverless Deno Edge Functions deployed to Supabase Edge Runtime for Xendit checkout/webhook processing and JWT-authenticated Walk-In SMS notifications (`send-walkin-sms`), with all API keys stored strictly in encrypted Supabase Function Secrets.

### 2. Administrative Operations Console Deployment (Vercel Web)
The Flutter Web Admin Operations Console (`admin_panel`) was compiled with bundled Unicode TrueType fonts (`assets/fonts/segoeui*.ttf` and `consola*.ttf`) for accurate `₱` PDF rendering and deployed to Vercel's global Edge CDN (`https://web-ten-sooty-86.vercel.app`). Role-based routing automatically adapts the workspace layout upon sign-in for Admin, Receiving Clerk, Meat Inspector, and Cashier accounts.

### 3. Customer Mobile Application Packaging & Distribution
The Flutter Android Customer Portal (`mobile_app`) was compiled into a signed release APK (`TC_AA_Slaughterhouse_App.apk`) and published via GitHub Releases, paired with a dedicated, lightweight static landing page (`apk_landing/`) hosted on Vercel at `https://tabaco-abattoir-app.vercel.app`. Meat dealers and backyard livestock raisers scan a QR code or open the link from Messenger/Chrome to download and install the application directly without Play Store delays.

### 4. Operational Cutover & Stakeholder Onboarding
Prior to full cutover, the researchers conducted hands-on orientation sessions with Tabaco City Slaughterhouse personnel covering: (a) walk-in dealer registration in the Meat Dealers Directory, (b) permit verification and ear-tag assignment, (c) tablet-based ante-mortem/post-mortem logging and Condemnation Slip issuance, (d) Cash Tendered/Change Due cashiering and Xendit GCash reconciliation, and (e) one-click legal-size NMIS PDF report generation.

---

## Recommended Hardware and Software Requirements

The client-side functions as a flexible, accessible mobile interface designed for broad compatibility, allowing backyard farmers and commercial meat dealers to engage with the slaughterhouse from any location. It requires standard modern smartphone operating systems and stable internet connectivity, enabling users to operate on Android and iOS devices. This setup supports the necessary payment integrations—specifically GCash via the Xendit payment gateway—to ensure a seamless, convenient booking and payment experience without requiring specialized hardware.

The admin-side requires a more robust, specialized workstation environment to handle intensive operational tasks like holding pen allocation, veterinary clinical inspection, carcass weighing, cashiering, and official report generation. It mandates higher-performance hardware (at least 4 GB to 8 GB of RAM and multi-core processors) and requires a desktop operating system (Windows 10/11, macOS, or Linux) to ensure stability during high-volume operations. Furthermore, this side necessitates integration with specific abattoir peripherals—such as 80mm thermal receipt printers, legal-size (8.5" × 14") laser printers, optical barcode/QR scanners, and calibrated digital carcass scales—and strictly enforces security through Role-Based Access Control (RBAC).

	### Technologies Used

Flutter SDK (v3.11+) serves as the core foundational full-stack UI framework powering both the customer-facing mobile application (`mobile_app`) and the internal abattoir management console (`admin_panel`). Leveraging the reactive widget tree architecture, Flutter compiles directly to native ARM machine code on Android and iOS and to optimized JavaScript/WebAssembly for web browsers, ensuring 60 frames-per-second visual fluidity.

Dart (v3.11+) provides the client-optimized, strongly typed programming language that powers application state, asynchronous event streams, and document generation. Its sound type system prevents runtime null-pointer exceptions and guarantees structural contract integrity between user interfaces and backend APIs.

Supabase BaaS functions as the centralized cloud-native backend engine. It provides the managed PostgreSQL 15+ relational database, GoTrue JWT authentication, real-time WebSocket state broadcasting, and secure S3-compatible binary object storage (`request-documents`, `report-evidence`, `avatars`). Database-level Row-Level Security (RLS) ensures that data mutations are restricted strictly to authorized user roles.

Deno TypeScript serves as the secure, serverless compute runtime executing Supabase Edge Functions. It executes critical backend business logic—such as creating Xendit GCash checkout sessions and validating webhook callbacks—without exposing private API secret keys to client devices.

Xendit Payment Gateway API is integrated as the regulated Philippine fintech rail facilitating cashless digital settlements. Xendit enables instant GCash, Maya, GrabPay, ShopeePay, and QR Ph payments via hosted invoices with server-side status verification that automatically triggers official receipt compilation.

Google ML Kit Vision provides on-device machine learning for Optical Character Recognition (OCR), automatically extracting text from uploaded Veterinary Health Certificates to verify permit dates and animal quantities.

#### Table 4. Development Tools Used

| Category                               | Tools Used                           | Justification                                                                                                        |
| :------------------------------------- | :----------------------------------- | :------------------------------------------------------------------------------------------------------------------- |
| **UI/UX Design**                       | Figma                                | Used to prototype wireframes, abattoir dashboard layouts, and mobile design token libraries.                         |
| **Integrated Development Environment** | Visual Studio Code / Antigravity IDE | Multi-platform Flutter/Dart programming, code refactoring, and static lint analysis.                                 |
| **Mobile & Desktop SDK**               | Android Studio / Android SDK         | Android SDK Build Tools (API 34) used for compiling APK binaries and managing Gradle dependencies.                   |
| **Cross-Platform UI Framework**        | Flutter SDK (v3.11+)                 | Compiles native, high-performance UI binaries for Android, iOS, Web, and Desktop from a single codebase.             |
| **Core Programming Language**          | Dart (v3.11+)                        | Object-oriented language powering client application state, asynchronous streams, and PDF generation.                |
| **Database Administration**            | Supabase Studio Dashboard            | Graphical cloud UI for managing PostgreSQL relational tables, RLS policies, and SQL seed scripts.                    |
| **Serverless Compute**                 | Deno TypeScript                      | Executes serverless Edge Functions for Xendit Invoice API v2 checkout creation and status verification.              |
| **Payment Gateway**                    | Xendit Invoice API v2                | Regulated Philippine financial infrastructure for automated GCash, Maya, and QR Ph hosted invoices and verification. |
| **Document Generation**                | Dart `pdf` & `printing`              | Compiles legal-size (8.5" × 14") NMIS Daily Production Reports and 80mm thermal receipt layouts.                     |
| **Version Control**                    | Git & GitHub Repository              | Distributed version control, continuous integration, and commit auditing.                                            |

The software architecture of the integrated abattoir management system is systematically partitioned into two decoupled tiers: a publicly accessible customer mobile portal and an authenticated administrative management workspace. In accordance with ISO/IEC 25010 software quality models governing software portability, functional suitability, and operational compatibility, the client-facing application eliminates complex dependencies and delivers sub-second responsive scheduling, document uploads, and live tracking.

Conversely, administrative operations mandate stringent security controls, deterministic transaction execution, and strict access governance. Grounded in the zero-trust security paradigm and the principle of least privilege, the admin-side software environment restricts operational entry points to verified staff accounts governed by granular Role-Based Access Control (RBAC) across five operational strata (`admin`, `inspector`, `receiving`, `cashier`, `client`). Network transport communication between client terminals and the cloud platform is strictly terminated via Transport Layer Security (TLS 1.3 over HTTPS Port 443), preventing packet interception and session spoofing during high-velocity checkout, clinical tagging, and gate pass validation. The explicit software specifications required to sustain both client-side and administrative subsystems are detailed in Table 5.

#### Table 5. Recommended Software Requirements

| Category | Client-Side Specifications (Mobile App) | Admin-Side Specifications (Admin Console) |
| :--- | :--- | :--- |
| **Operating System** | Android 8.0 (Oreo) or higher / iOS 13.0 or higher | Microsoft Windows 10/11 (64-bit), macOS 11+, or Linux |
| **Web Browser / Runtime** | Flutter Native Engine / Android System WebView | Google Chrome (v100+), Mozilla Firefox (v100+), or Edge |
| **Database Engine** | SQLite Local Cache (Offline Queueing) | PostgreSQL 15+ Managed Database (Supabase Cloud) |
| **Database Management Tool** | Supabase Flutter SDK Client | Supabase Studio Web Dashboard / SQL Editor |
| **Hosting Environment** | Google Play Store / APK Package Distribution | Vercel Cloud Platform (Edge CDN) |
| **Network & Security** | HTTPS / TLS 1.3 Encryption, WebSocket (Realtime) | High-Speed Abattoir Broadband / LAN (≥ 15 Mbps) |
| **Credentials & Auth** | Registered Citizen / Dealer Account, Google OAuth | Staff Account with assigned RBAC role (`admin`, `inspector`) |

The physical deployment model of the enterprise platform adheres to a hybrid edge-cloud computing architecture, balancing cloud-managed persistence with low-latency edge transaction processing. Cloud infrastructure hosted on the Supabase Platform-as-a-Service provisions dynamically scaled virtualized compute resources, 4 GB to 8 GB of managed random-access memory (RAM), and high-throughput NVMe SSD storage with automated daily snapshot routines. This elastic server tier handles concurrent mobile HTTP requests, isolates the PostgreSQL 15 database, and delivers high availability during peak pre-dawn slaughter cycles without incurring the capital expenditure of dedicated on-premises servers.

At the physical abattoir facility, frontline administrative and inspection workstations are engineered to satisfy human-computer interaction (HCI) performance thresholds and physical abattoir ergonomic requirements. Workstations leverage dedicated multi-core processing units and solid-state storage to guarantee responsive local rendering, accompanied by a resilient peripheral hardware bus. The facility incorporates high-durability input/output peripherals, including 21.5-inch to 27-inch high-visibility displays, optical 1D/2D QR code scanners, low-latency RJ11 cash drawers, 80mm ESC/POS inkless thermal receipt printers, and calibrated digital carcass weighing scales. This hardware configuration guarantees end-to-end peripheral response latencies below 150 milliseconds per scanning and printing cycle, upholding operational velocity during continuous slaughtering shifts. The baseline and recommended hardware specifications are organized in Table 6.

#### Table 6. Recommended Hardware Requirements

| Item                                      | Specifications                                                                                                                                                                                                                                                                                                                                                                                                 |
| :---------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Cloud Server (Supabase BaaS)**          |                                                                                                                                                                                                                                                                                                                                                                                                                |
| Compute                                   | Multi-Core Virtual CPU (vCPU, Dynamic Allocation)                                                                                                                                                                                                                                                                                                                                                              |
| Memory                                    | 4 GB to 8 GB Managed Cloud RAM                                                                                                                                                                                                                                                                                                                                                                                 |
| Storage                                   | High-IOPS Cloud NVMe SSD with Automated Daily Snapshots                                                                                                                                                                                                                                                                                                                                                        |
| **Desktop Admin & Inspector Workstation** |                                                                                                                                                                                                                                                                                                                                                                                                                |
| Processor                                 | Intel Core i3 / AMD Ryzen 3 or higher (Quad-Core ≥ 2.5 GHz)                                                                                                                                                                                                                                                                                                                                                    |
| Memory                                    | 4 GB minimum (8 GB to 16 GB DDR4 recommended)                                                                                                                                                                                                                                                                                                                                                                  |
| Storage                                   | 128 GB to 256 GB NVMe SSD                                                                                                                                                                                                                                                                                                                                                                                      |
| Peripherals                               | Display: 21.5" to 27" Full HD Monitor (1920 × 1080 resolution)<br/>Document Printer: Laser printer supporting Legal Size (8.5" × 14")<br/>Thermal Receipt Printer: 80mm ESC/POS (USB or LAN/Ethernet)<br/>Barcode Scanner: 1D/2D Handheld Optical USB/Bluetooth Scanner<br/>Cash Drawer: Standard RJ11 (connected via receipt printer)<br/>Digital Scale: Heavy-Duty Overhead Rail Scale with Serial/Bluetooth |
| **Client / User Mobile Device**           |                                                                                                                                                                                                                                                                                                                                                                                                                |
| Device Type                               | Android Smartphone/Tablet or Apple iPhone/iPad                                                                                                                                                                                                                                                                                                                                                                 |
| Processor & Memory                        | Quad-Core processor or higher, minimum 2 GB RAM (3 GB+ recommended)                                                                                                                                                                                                                                                                                                                                            |
| Display                                   | 1280 × 720 resolution (HD) or higher                                                                                                                                                                                                                                                                                                                                                                           |
| Camera                                    | 8 MP or higher rear camera with autofocus for permit scanning                                                                                                                                                                                                                                                                                                                                                  |
| Network Connection                        | Stable 4G LTE / 5G mobile data or Wi-Fi connection                                                                                                                                                                                                                                                                                                                                                             |

---

---

## System Testing

Comprehensive software verification and validation were conducted prior to stakeholder acceptance evaluation to confirm functional accuracy, database security, real-time synchronization, and cross-platform stability.

### Testing Strategy
1. **Static Code Analysis & Build Verification**: Both `admin_panel` and `mobile_app` were continuously validated using `flutter analyze --no-fatal-infos --no-fatal-warnings`, achieving **0 errors and 0 warnings**, alongside clean production web (`flutter build web`) and Android release APK (`flutter build apk --release`) builds.
2. **Functional & End-to-End Integration Testing**: Every stage of the slaughterhouse lifecycle—from customer mobile booking and permit upload through receiving triage, document verification, ante-mortem/post-mortem inspection, billing/Xendit checkout, meat releasing, and NMIS PDF export—was verified end-to-end against the live Supabase Cloud backend.
3. **Security & Role-Based Access Control (RLS) Testing**: Unauthorized cross-user reads, anonymous writes to `payments` or `regular_dealers`, and unauthenticated Edge Function invocations were tested to verify HTTP 401/403 rejections and Postgres RLS enforcement.
4. **Real-Time & Connectivity Resilience Testing**: Multi-browser/mobile concurrency tests verified sub-second delivery of new requests and payment status updates across Admin and Clerk consoles via `AdminRealtimeHub`, as well as offline detection and automatic recovery via the mobile `NoInternetOverlay`.

### System Testing and Verification Matrix

| Test ID | Module | Test Scenario | Expected Result | Status |
| :---: | :--- | :--- | :--- | :---: |
| **TC-01** | Authentication & RBAC | Sign in with Admin, Clerk, Inspector, and Customer credentials | Each role routes exclusively to permitted views; unauthorized routes blocked | **Passed** |
| **TC-02** | Mobile Booking | Submit Barangay & Market slaughter request with per-head details and permits | Row persisted in `requests`, permits uploaded to Storage, status set to `pending_intake` | **Passed** |
| **TC-03** | Real-Time Sync | Submit mobile request while Admin & Clerk consoles are open without refreshing | New request appears automatically in Receiving & Dashboard within ~1 second | **Passed** |
| **TC-04** | Meat Dealers Directory | Attempt walk-in entry for unregistered dealer, then register via inline modal | Save blocked until registered; registration persists to `public.regular_dealers` and unlocks Save | **Passed** |
| **TC-05** | Per-Head Origin Sync | Select `City of Legazpi` and `Bgy. 4 - Sagpon Pob.` in New Receiving Entry | Unedited heads auto-update to `Bgy. 4 - Sagpon Pob., City of Legazpi`; custom head edits preserved | **Passed** |
| **TC-06** | Document Verification | Approve/reject uploaded VHC and Livestock Shipping Permit | Status transitions to `doc_verified` or `rejected` with instant customer notification | **Passed** |
| **TC-07** | Ante-Mortem Inspection | Mark lot as Passed vs. Failed/Suspect | Passed advances to slaughter floor; Failed locks lot out and alerts customer/management | **Passed** |
| **TC-08** | Post-Mortem & Condemnation | Toggle Record Condemnation Slip, enter condemned part/weight/reason | Generates `CS-YYYY-####` Condemnation Slip and persists pathology details to `slaughter_inspection` | **Passed** |
| **TC-09** | Cashiering (Cash) | Enter Cash Tendered less than vs. greater than Total Due | Insufficient cash blocked; valid cash computes exact Change Due and saves `amount_tendered`/`change_amount` | **Passed** |
| **TC-10** | Cashiering (Xendit) | Complete GCash/Maya checkout via Xendit hosted invoice | `create-gcash-payment` verifies Xendit invoice status, marks request `paid`, and updates Cashiering in real time | **Passed** |
| **TC-11** | PDF Receipt & NMIC Reports | Print Official Receipt and legal-size (8.5" × 14") NMIS Production Report | Renders cleanly with crisp `₱` currency glyphs (zero black boxes) and accurate totals | **Passed** |
| **TC-12** | Meat Pickup Authorization | View mobile receipt before vs. after Admin sends "Ready for Collection" notice | Pickup Authorization card remains hidden until notice is sent, then hides again once `released` | **Passed** |
| **TC-13** | Walk-In SMS Dispatch | Trigger manual Walk-In SMS from Cashiering and Releasing | Edge Function authenticates staff JWT, dispatches SMS via Semaphore/TextBee, button updates to `Sent ✓` | **Passed** |
| **TC-14** | Illegal Slaughter Reporting | Submit geotagged report with photo from Mobile App | Appears in Admin Reports & Records alert badge and Whistleblower Console | **Passed** |
| **TC-15** | Offline / Connectivity Guard | Disable mobile data/Wi-Fi while using Mobile App, then reconnect | Displays full-screen `NoInternetOverlay` and automatically dismisses upon reconnection | **Passed** |
| **TC-16** | APK Download Portal | Open `https://tabaco-abattoir-app.vercel.app` from Android Chrome & Messenger | Returns HTTP 200 and downloads `TC_AA_Slaughterhouse_App.apk` cleanly | **Passed** |

Table 8. System Testing and Verification Matrix (Functional, Security, Real-Time, and Integration)

---

## System Evaluation Results (ISO/IEC 25010:2023)

### Demographic Profile of Evaluation Participants

To rigorously evaluate the system's software product quality—specifically its **usability (interaction capability)**, **reliability**, and **accessibility**—within an active municipal abattoir setting, an empirical evaluation study was conducted across all operational and technical tiers of the Tabaco City "AA" Slaughterhouse. In alignment with the **ISO/IEC 25010:2023** Systems and Software Quality Requirements and Evaluation (SQuaRE) product quality model, purposive participant stratification was applied to capture divergent domain perspectives across frontline staff, commercial clients, and independent technical evaluators. A total cohort of **$N = 23$ evaluators** participated in the study, comprising **1 Slaughterhouse Master / General Administrator**, **2 Receiving Intake Clerks & Holding Pen Custodians**, **3 Accredited Veterinary Meat Inspectors**, **12 Commercial Clients & Consumers** (registered market meat dealers, institutional butchers, backyard livestock farmers, and general consumers), and **5 IT Professionals / Technical Evaluators**.

The selection of a 23-participant multi-stakeholder cohort satisfies established empirical thresholds in usability and software quality engineering research formulated by Alroobaea and Mayhew (2014), who demonstrated that a sample size of $16 \pm 4$ participants provides strong evaluation validity, and aligns with Schmettow (2012), who advocates moving beyond minimal sample sizes to account for problem visibility variance across distinct user roles. The demographic distribution of all evaluation participants is presented in **Table 8**.

#### Table 8. Demographic Breakdown of Evaluation Participants ($N = 23$)

| Stakeholder Stratum | Role / Operational Designation | Count ($n$) | Percentage (%) |
| :--- | :--- | :---: | :---: |
| **Slaughterhouse Master / General Administrator** | Operations oversight & facility management | 1 | 4.35% |
| **Receiving Intake Clerk & Holding Pen Custodian** | Permit intake, cashiering & pen queue allocation | 2 | 8.70% |
| **Accredited Veterinary Meat Inspector** | Ante-Mortem & Post-Mortem health inspection | 3 | 13.04% |
| **Commercial Client & Consumer** | Public Market Meat Stallholders, Butchers, Farmers & Citizens | 12 | 52.17% |
| **IT Professional / Technical Evaluator** | IT/CS Faculty & Systems Analyst / Enterprise Architect | 5 | 21.74% |
| **Total Evaluation Cohort** | **All Operational & Technical Stakeholders** | **23** | **100.00%** |

---

### ISO/IEC 25010:2023 Evaluation Across Stakeholder Groups

In complex municipal enterprise environments, distinct stakeholder groups interact with specialized modules characterized by different operational workflows and priorities. Slaughterhouse administrators and clerks require fast intake triage, document verification, automated tariff calculation, and legal NMIS PDF reporting; veterinary inspectors rely on Ante-Mortem/Post-Mortem logging, ear-tag traceability, and digital carcass weighing; commercial meat dealers and citizens depend on intuitive mobile booking, OCR-assisted permit upload, real-time slaughter tracking, and cashless checkout; while IT professionals audit security, architecture, and cloud reliability.

Evaluators rated the deployed Web Admin Console and Android Mobile Application on a five-point Likert scale ($1.00\text{–}1.80$ = *Very Poor*, $1.81\text{–}2.60$ = *Poor*, $2.61\text{–}3.40$ = *Fair*, $3.41\text{–}4.20$ = *Good*, $4.21\text{–}5.00$ = *Very Good*), with Weighted Means computed using $\text{WM} = \frac{\sum fx}{n}$. Cross-cohort analysis demonstrates consistently positive performance across all three quality dimensions, yielding an **Overall Focused Mean of 3.89 ("Good")**. **Accessibility** recorded the highest dimension mean (**3.92**, *Good*), led by IT Evaluators (**4.30**, *Very Good*) and Mobile Users (**4.04**, *Good*), followed by **Reliability** (**3.89**, *Good*) and **Usability** (**3.85**, *Good*). Additionally, both Client Admin Staff ($n = 6$) and Mobile App Customers ($n = 12$) awarded an overall operational/satisfaction rating mean of **4.83 / 5.00 ("Very Good")**. The cross-cohort summary is presented in **Table 9**.

#### Table 9. ISO/IEC 25010:2023 Quality Dimension Summary Across Stakeholder Groups ($N = 23$)

| Quality Dimension | IT Evaluators ($n=5$) | Admin Staff ($n=6$) | Mobile Users ($n=12$) | Overall Mean | Verbal Interpretation |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Usability** *(Interaction Capability / UI & Error Protection)* | 4.20 | 3.50 | 3.86 | **3.85** | Good |
| **Reliability** *(Stability, Fault Tolerance & Recovery)* | 4.00 | 3.83 | 3.83 | **3.89** | Good |
| **Accessibility** *(Recognizability, Learnability & Ergonomics)* | 4.30 | 3.42 | 4.04 | **3.92** | Good |
| **Overall Focused Mean (Usability, Reliability & Accessibility)** | **4.17** | **3.58** | **3.91** | **3.89** | **Good** |

---

### ISO/IEC 25010:2023 Technical Evaluation (IT Professionals)

To validate architectural soundness, security, and production readiness, the developed Tabaco City "AA" Slaughterhouse Management and Customer Portal System was independently evaluated under the **ISO/IEC 25010:2023 (2nd Edition)** SQuaRE Product Quality Model, which refines Usability into *Interaction Capability*, expands Portability into *Flexibility*, and introduces *Safety* as a dedicated ninth quality characteristic.

The technical evaluation was administered via a structured online black-box Google Forms instrument to five purposively sampled IT professionals (**$n = 5$ completed as of December 11, 2026**)—comprising four IT/Computer Science faculty members and one Systems Analyst / Enterprise Architect—under informed consent protocols aligned with Republic Act No. 10173 (Data Privacy Act of 2012). Evaluators conducted live functional and security inspections across the Customer Mobile Portal (`mobile_app`, Android APK) and Web Admin Console (`admin_panel`, deployed on Vercel), scoring 24 slaughterhouse-tailored observable indicators spanning all nine ISO/IEC 25010:2023 characteristics on an ascending five-point Likert scale. The professional credentials and specializations of the technical evaluators are documented in **Table 10**.

#### Table 10. ISO/IEC 25010:2023 Technical Evaluator Profile ($n = 5$)

| Evaluator ID | Professional Title / Position | Affiliation / Organization | IT Experience | Technical Specialization |
| :---: | :--- | :--- | :---: | :--- |
| **E1** | IT / Computer Science Faculty Member or Academic Instructor | Polytechnic Institute of Tabaco | 3 to 5 years | Frontend / Web Engineering, Software Quality Assurance (SQA) & Automated System Testing |
| **E2** | Systems Analyst / Enterprise Architect | Industry Practitioner | 3 to 5 years | Software Quality Assurance (SQA), Information Security, RBAC & Database Row-Level Security (RLS) |
| **E3** | IT / Computer Science Faculty Member or Academic Instructor | Polytechnic Institute of Tabaco | More than 5 years | Frontend / Web Engineering, Backend Systems & Cloud BaaS (Supabase / PostgreSQL), API Architecture & Fintech Integrations, SQA, Information Security & RLS |
| **E4** | IT / Computer Science Faculty Member or Academic Instructor | Polytechnic Institute of Tabaco | 1 to 3 years | Frontend / Web Engineering, Software Quality Assurance (SQA) & Automated System Testing |
| **E5** | IT / Computer Science Faculty Member or Academic Instructor | Polytechnic Institute of Tabaco | More than 5 years | Cross-Platform Mobile Development (Flutter / Dart), SQA & Automated System Testing, Information Security, RBAC & RLS |

Across all 24 technical indicators scored by the five IT evaluators ($n = 5$), the system achieved an **IT technical composite mean of $\bar{x} = 4.10$ ($SD = 0.73$, "Good")**, with peak scores in *IC2: Learnability & Operational Accessibility* ($\bar{x} = 4.60, SD = 0.89$, *Very Good*), *FL1: Adaptability & Responsive UI* ($\bar{x} = 4.60, SD = 0.55$, *Very Good*), *SF2: Fail-Safe Statutory Controls* ($\bar{x} = 4.40, SD = 0.55$, *Very Good*), and *SE1: Confidentiality & Access Governance (RBAC)* ($\bar{x} = 4.40, SD = 0.89$, *Very Good*), as well as unanimous agreement on *IC1: Appropriateness Recognizability* ($\bar{x} = 4.00, SD = 0.00$, *Good*). The lowest relative ratings were recorded at $\bar{x} = 3.80$ (*Good*) across *PE1: Time Behaviour* ($SD = 1.10$), *FS3: Functional Appropriateness* ($SD = 0.84$), *RE3: Recoverability & Data Consistency* ($SD = 0.84$), and *MA3: Testability & Reusability* ($SD = 0.84$).

---

### Consolidated ISO/IEC 25010:2023 Quality Indicators ($N = 23$)

To directly answer Statement of the Problem #5 regarding the system's level of **usability**, **reliability**, and **accessibility**, all responses across the IT Professionals ($n = 5$), Client Admin Staff ($n = 6$), and Mobile App Customers ($n = 12$) were consolidated into the item-level ISO/IEC 25010:2023 evaluation matrix presented in **Table 11**. All individual indicators exceeded the satisfactory threshold ($3.41$, *Good*), led by *RE1: Availability & Faultlessness* ($\bar{x} = 4.04, SD = 0.93$), *IC1/US1 & AC1: Appropriateness Recognizability & Self-Descriptiveness* ($\bar{x} = 3.96, SD = 0.56$), and *IC2/US2 & AC2: Learnability & Operational Accessibility* ($\bar{x} = 3.91, SD = 0.85$). Overall, the system attained a **Composite Mean of $\bar{x} = 3.88$ ($SD = 0.83$, "Good")**, confirming strong operational usability, cloud reliability, and cross-platform accessibility for municipal deployment at the Tabaco City "AA" Slaughterhouse.

#### Table 11. Consolidated ISO/IEC 25010:2023 Quality Indicators ($N = 23$)

| Characteristic | Item | ISO/IEC 25010:2023 Quality Indicator | Weighted Mean ($\bar{x}$) | SD ($\sigma$) | Verbal Interpretation |
| :--- | :---: | :--- | :---: | :---: | :---: |
| **Interaction Capability / Usability** | IC1 / US1 | Appropriateness Recognizability & Self-Descriptiveness | 3.96 | 0.56 | Good |
| **Interaction Capability / Usability** | IC2 / US2 | Learnability & Operational Accessibility | 3.91 | 0.85 | Good |
| **Interaction Capability / Usability** | IC3 / US3 | User Error Protection & Input Validation | 3.65 | 0.93 | Good |
| *Interaction Capability / Usability* | — | **Characteristic Mean (Interaction Capability / Usability)** | **3.84** | **0.80** | **Good** |
| **Reliability** | RE1 | Availability & Faultlessness | 4.04 | 0.93 | Good |
| **Reliability** | RE2 | Fault Tolerance & Graceful Degradation | 3.74 | 0.86 | Good |
| **Reliability** | RE3 | Recoverability & Data Consistency *(IT Cohort, $n=5$)* | 3.80 | 0.84 | Good |
| *Reliability* | — | **Characteristic Mean (Reliability)** | **3.86** | **0.89** | **Good** |
| **Accessibility** | AC1 | Appropriateness Recognizability & Self-Descriptiveness | 3.96 | 0.56 | Good |
| **Accessibility** | AC2 | Learnability & Operational Accessibility | 3.91 | 0.85 | Good |
| *Accessibility* | — | **Characteristic Mean (Accessibility)** | **3.93** | **0.71** | **Good** |
| **Overall Composite** | — | **Composite Mean (Usability, Reliability & Accessibility)** | **3.88** | **0.83** | **Good** |

---

### Qualitative Technical Observations & Deployment Verdict

Complementing the quantitative ISO/IEC 25010:2023 matrix, qualitative feedback across all three cohorts validated practical readiness:

- **IT Professionals ($n = 5$):** **5/5 (100%)** issued *"Recommended with minor technical/operational refinements"*, praising login/RBAC security and end-to-end operational execution while noting minor homepage font-color refinements and future AI-assisted meat lesion detection.
- **Client Admin Staff ($n = 6$):** Achieved an overall operational rating mean of **4.83 / 5.00 ("Very Good")**, highlighting automated NMIS report compilation & email PDF transmittal, digital carcass weighing, and the Slaughter Floor Process Stage Tracking Board checklist.
- **Mobile App Customers ($n = 12$):** Achieved an overall satisfaction mean of **4.83 / 5.00 ("Very Good")**, commending accurate fee computation, transparent document attachment, instant request notifications, and payment convenience.
