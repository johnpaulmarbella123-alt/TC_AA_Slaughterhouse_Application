---
title: "Methods - Operation Management Application for AA Slaughterhouse of Tabaco City"
category: "Capstone Manuscript"
format: "IMRaD"
section: "METHODS"
last_updated: 2026-11-25
tags:
  - capstone
  - imrad
  - methods
---

# METHODS

This section outlines the methodology employed by the researchers to plan, design, develop, deploy, and evaluate the proposed system. It details the software development life cycle model, data gathering techniques, primary data sources, technologies and development tools used, and analytical instruments utilized throughout the study.

---

## Software Development Methodology

A Software Development Methodology (SDM) is consistently defined in contemporary academic and industry literature as a structured framework used to plan, structure, control, and manage the process of creating, designing, deploying, and maintaining software (Itransition, 2024; Quiroz-Vázquez, 2025; Simplilearn, 2025).

The researchers adopted the **Rapid Application Development (RAD)** methodology to architect, implement, test, and iterate the Operation Management Application for the AA Slaughterhouse of Tabaco City. Rapid Application Development is an agile-rooted, adaptive software engineering framework that prioritizes rapid prototyping, iterative user design workshops, and concurrent development over rigid, sequential planning phases (Martin, 1991; Sommerville, 2020). RAD was selected because of the complex, multi-stakeholder operational environment of the municipal abattoir, which necessitated continuous feedback loops with veterinary meat inspectors, receiving personnel, revenue cashiers, and commercial meat dealers to ensure that the digital platform adhered strictly to statutory regulations and real-world abattoir conditions.

```mermaid
graph TD
    subgraph Figure 2: Rapid Application Development Process Model
        Phase1["1. Requirements Planning<br/>• Stakeholder Consultations<br/>• On-Site Abattoir Auditing<br/>• NMIS Standards Review"] --> Phase2
        
        subgraph Phase2["2. User Design Phase (Iterative Workshop)"]
            Prototype["Interactive UI Prototypes<br/>(Figma & Flutter Mobile/Web)"] --> Test["Stakeholder Testing & JAD<br/>(Inspectors, Butchers, Dealers)"]
            Test --> Refine["Feedback Refinement &<br/>Operational Adjustments"]
            Refine --> Prototype
        end

        Phase2 --> Phase3["3. Construction Phase<br/>• Flutter Cross-Platform Coding<br/>• Supabase BaaS & RLS Security<br/>• Xendit Edge Webhook Functions<br/>• Legal PDF Production Report Engine"]
        
        Phase3 --> Phase4["4. Cutover Phase<br/>• Acceptance Testing (SUS N = 46)<br/>• Production Staging on Vercel/Cloud<br/>• Abattoir Staff Onboarding & Go-Live"]
    end
```

Figure 2. Rapid Application Development Process Model

Requirements Planning Stage. In this initial stage, the researchers engaged in structured fact-finding investigations, administrative consultations, and on-site operational observations at the Tabaco City Slaughterhouse. The objective was to define system boundaries, map physical animal receiving workflows, identify chronic record-keeping bottlenecks, and determine legal reporting mandates under Republic Act No. 9296. By engaging directly with the City Veterinarian, meat inspectors, and receiving clerks, the researchers established a verified Software Requirements Specification (SRS) covering customer bookings, pen allocations, ante/post-mortem triage, and cashiering.

User Design Stage. During this iterative phase, stakeholder requirements were translated into interactive visual prototypes. Using Figma and Flutter UI components, the researchers constructed rapid prototypes of the customer mobile scheduling interface, document verification gateway, clinical inspection logbook, and cashiering desk. These prototypes were evaluated through Joint Application Design (JAD) sessions with abattoir staff and meat dealers. Frontline feedback on button ergonomics for wet-floor environments, font contrast, and minimal-tap screen progression was continuously integrated, preventing costly architectural rework in later stages.

Construction Stage. This stage served as the primary development phase where finalized prototypes were converted into production-ready software. Development was organized around a decoupled, multi-platform architecture utilizing the Flutter SDK (Dart 3.11+) for the customer mobile client and the administrative management console. Backend persistence, authentication, and object storage were implemented using Supabase Cloud (PostgreSQL 15+), guarded by database-level Row-Level Security (RLS) policies. Secure cashless payment rails were engineered using serverless Deno TypeScript Edge Functions communicating with the Xendit API, while automated PDF generation modules were built to output legal-size (8.5" × 14") NMIS Daily Production Reports.

Cutover Stage. The final phase of the methodology encompassed system deployment, staff training, data validation, and empirical user acceptance evaluation. The web console was staged in the cloud, and the mobile application package (`tc_aa_slaughterhouse.apk`) was distributed to commercial meat dealers and livestock raisers. Comprehensive user onboarding workshops were conducted for abattoir personnel, followed by administering the standardized System Usability Scale (SUS) to evaluate operational learnability, usability, and task efficiency across all five stakeholder groups.

---

---

## Data Gathering Techniques

Techniques for the data gathering are the methods used by the researchers to collect information essential in answering the objective of the study. In these techniques, the researchers used survey questionnaires and interviews to collect information from the stakeholders and users of the system and conducted an interview. The researchers also conducted research using reliable online sources to collect additional information.

Interview. An interview is a data collection method where researchers ask questions directly to a participant to obtain in-depth and detailed information. Unlike a questionnaire, it is typically a live conversation that allows for follow-up questions and the exploration of complex topics, providing rich qualitative data (Creswell et al., 2022). The researchers conducted in-depth, semi-structured interviews with the City Veterinarian, slaughterhouse supervisor, veterinary meat inspectors, receiving clerks, and revenue cashiers at the Tabaco City Slaughterhouse. These interviews uncovered critical pain points regarding manual paper ledgers, unrecorded condemnation records, and pre-dawn counter congestion during peak market hours.

Questionnaire. A questionnaire is a research instrument that consists of a set of questions designed to collect standardized information from a group of people. It is a self-administered tool where respondents would read and answer the questions on their own whether it be paper or digitally. It is particularly effective for gathering quantitative data from a large sample size efficiently (Krosnick, 2023). Standardized questionnaires were distributed to commercial meat stallholders, backyard swine raisers, and institutional butchers to gather baseline data on smartphone ownership, digital payment familiarity, preferred booking lead times, and willingness to adopt automated abattoir portals.

Survey. A survey is a comprehensive research method that is used to systematically collect, analyze, and interpret data from a sample of a population. While it often uses a questionnaire as its primary tool, the survey itself encompasses the entire process, including the sampling strategy, and statistical analysis (Fowler, 2020). The researchers administered on-site surveys using printed forms and Google Forms via QR code links. Post-deployment, the standardized 10-item System Usability Scale (SUS) survey was deployed to quantitatively assess user acceptance, operational learnability, and perceived efficiency across 46 representative respondents.

Document Analysis. Document analysis involves reviewing existing physical records, inspection logs, and transaction reports to extract factual administrative data (Bowen, 2009). The researchers examined physical animal intake ledgers, official Meat Inspection Certificates (MIC), condemnation and confiscation logs, municipal fee assessment slips, and monthly production summaries to ensure the software’s data models strictly complied with National Meat Inspection Service (NMIS) and Tabaco City LGU reporting standards.

---

---

## Sources of Data

The data utilized in this study were divided into primary and secondary sources, gathered from the following key participants and references:

Tabaco City "AA" Slaughterhouse. Primary operational data were gathered directly from administrative and field personnel at the facility in Zone 5 San Carlos, Tabaco City. Slaughterhouse managers and receiving clerks provided detailed operational records regarding animal receiving capacities, holding pen quotas, ear-tagging procedures, and gate clearance routines. Accredited veterinary meat inspectors supplied clinical data regarding ante-mortem evaluation parameters, post-mortem visceral disease indicators, condemnation criteria, and carcass weighing protocols. Revenue cashiers provided the municipal slaughter fee tariff schedule and official receipting rules.

Commercial Meat Dealers & Backyard Livestock Raisers. Primary client-side data were collected from commercial stallholders operating in the Tabaco City Public Market and local livestock raisers across Albay barangays. These participants provided direct insights regarding livestock transport practices, digital booking preferences, experiences with payment channels (Cash vs. GCash), and requirements for meat release gate passes.

The Internet & Statutory Publications. The internet and government repositories served as essential secondary data sources. The researchers reviewed Republic Act No. 9296 (The Meat Inspection Code of the Philippines), Republic Act No. 10536, DA-NMIS administrative orders, Food and Agriculture Organization (FAO) biosecurity guidelines, World Health Organization (WHO) meat hygiene publications, and Bangko Sentral ng Pilipinas (BSP) digital payment reports to establish statutory compliance benchmarks for the proposed platform.

---

---

## Technologies and Development Used

The development of the **Operation Management Application for AA Slaughterhouse of Tabaco City** utilized a modern, cloud-native cross-platform technology stack selected for real-time reliability, strict relational data integrity, regulatory PDF accuracy, and zero-friction deployment across mobile and desktop environments.

### Core Frameworks, Cloud Services, and Integrations

| Category | Technology / Tool | Version / Tier | Operational Role in the System |
| :--- | :--- | :--- | :--- |
| **Mobile Client Framework** | Flutter SDK & Dart | Flutter 3.x / Dart 3.11+ | Compiles the native Android Customer Mobile Application (`TC_AA_Slaughterhouse_App.apk`) for remote bookings, permit uploads, live tracking, GCash checkout, and whistleblower reporting. |
| **Admin Console Framework** | Flutter Web | Flutter 3.x (HTML/CanvasKit) | Powers the role-based Operations Console (`admin_panel`) for Admin, Receiving Clerk, Meat Inspector, and Cashier workflows. |
| **Primary Database & BaaS** | Supabase Cloud (PostgreSQL) | PostgreSQL 15+ | Hosts all normalized relational tables (`requests`, `slaughter_inspection`, `payments`, `profiles`, `regular_dealers`, `staff_notifications`, `reports`, `audit_logs`, `nmic_transmissions`) with enforced Row-Level Security (RLS). |
| **Authentication & Security** | Supabase GoTrue Auth + JWT | OAuth / JWT | Provides email/password authentication, persistent session recovery, and role-based access enforcement (`public.is_admin()`, `public.is_staff()`). |
| **Real-Time Synchronization** | Supabase Realtime (WebSockets) | Postgres Changes (`supabase_realtime`) | Delivers sub-second live updates across Admin, Clerk, and Inspector consoles via the shared `AdminRealtimeHub` multiplexed channel. |
| **Serverless Backend Logic** | Supabase Edge Functions (Deno) | Deno TypeScript Runtime | Executes server-side Xendit invoice creation and status verification (`create-gcash-payment`), and staff-authenticated Walk-In SMS dispatch (`send-walkin-sms`). |
| **Digital Payment Gateway** | Xendit API | Invoice REST API v2 (GCash / Maya / QR Ph) | Processes cashless municipal slaughter tariff payments with automated server-to-server status verification and official receipt generation. |
| **Walk-In SMS Notification Gateway** | Semaphore SMS / TextBee Gateway | A2P REST API v4 / Android SIM | Dispatches manual walk-in SMS notifications for receiving, inspection, payment, and meat pickup using a registered Philippine Sender ID (`TCAASlaught`) with automatic fallback to the abattoir's TextBee Android gateway. |
| **Statutory PDF & Receipt Engine** | `pdf` & `printing` + Local Unicode TTFs | Dart PDF + `Segoe UI` / `Consolas` | Generates 80mm official receipts (including Cash Tendered & Change Due), Condemnation Slips (`CS-YYYY-####`), and legal-size (8.5" × 14") NMIS Daily Production Reports with full `₱` (`U+20B1`) glyph fidelity. |
| **Cloud Web Hosting & Distribution** | Vercel Cloud & GitHub Releases | Edge CDN | Hosts the Admin Operations Console (`web-ten-sooty-86.vercel.app`) and the dedicated Customer APK Download Portal (`tabaco-abattoir-app.vercel.app`). |
| **Address & Geo-Directory API** | PSGC Cloud API + Albay Bundled Cache | REST JSON | Provides authoritative Province, City/Municipality, and Barangay dropdowns across Albay with instant offline fallback for Tabaco City barangays. |
| **Development & Version Control** | Visual Studio Code, Android Studio, Git & GitHub | Latest Stable | Used for monorepo source control (`admin_panel/`, `mobile_app/`, `apk_landing/`, `supabase/`), static analysis (`flutter analyze`), and release builds. |
| **UI/UX Prototyping** | Figma | Web Workspace | Used during RAD User Design workshops to validate wet-floor ergonomics, role dashboards, and modal workflows with abattoir personnel. |

Table 2. Technologies and Development Tools Used

---

## Tools for Data Analysis

The data collected were analyzed, interpreted, and organized using the following tools and statistical treatments:

**Purposive Sampling** — Purposive sampling is a non-probability sampling technique in which researchers deliberately select participants based on specific roles and domain expertise relevant to the objectives of the study, rather than selecting randomly (Campbell et al., 2020; Etikan et al., 2016). The researchers stratified a purposive sample of **$N = 23$ evaluators** across all operational and technical stakeholder tiers: **IT Professionals / Technical Evaluators ($n = 5$)**, **Client Admin Staff ($n = 6$)**—comprising 1 Slaughterhouse Master / General Administrator, 2 Receiving Intake Clerks & Holding Pen Custodians, and 3 Accredited Veterinary Meat Inspectors—and **Mobile App Customers ($n = 12$)**, including registered market meat dealers, institutional butchers, backyard livestock farmers, and general consumers.

**Google Forms** — Google Forms is a web-based survey platform widely used in academic research for structured questionnaire distribution and real-time response collation (Widianingrum et al., 2023). It was utilized to administer the role-tailored **ISO/IEC 25010:2023** evaluation instruments across IT professionals, slaughterhouse personnel, and mobile app customers via direct URL links and QR codes.

**Google Sheets & Microsoft Excel** — Utilized as the primary cloud and spreadsheet computational tools for collating raw survey responses, performing data validation, generating frequency distributions ($f_5$ to $f_1$), and computing descriptive statistics (Weighted Mean, Composite Mean, and Sample Standard Deviation) across all evaluator cohorts.

**ISO/IEC 25010:2023 Software Product Quality Model & Statistical Formulation** — To quantitatively evaluate the system's **Usability (Interaction Capability)**, **Reliability**, and **Accessibility** (SOP #5), as well as full technical compliance across all nine product quality characteristics, the **ISO/IEC 25010:2023 (2nd Edition) SQuaRE** framework was applied using a **5-Point Likert Scale** ($5 = \text{Strongly Agree}$ to $1 = \text{Strongly Disagree}$). Each quality indicator was computed using the **Weighted Mean** formula:

$$\text{Weighted Mean (WM)} = \frac{\sum fx}{n} = \frac{(f_5 \times 5) + (f_4 \times 4) + (f_3 \times 3) + (f_2 \times 2) + (f_1 \times 1)}{n}$$

where $f_5, f_4, f_3, f_2, f_1$ denote the frequency of responses per Likert rating, $\sum fx$ is the sum of all weighted scores, and $n$ is the total number of respondents. Characteristic **Composite Means** were obtained by averaging the indicator Weighted Means within each quality dimension, while **Sample Standard Deviation ($SD$)** measured inter-rater dispersion. Resulting means were interpreted using the following 5-point verbal interpretation scale:

| Score Interval | Rating | Verbal Interpretation | Descriptive Criteria |
| :---: | :---: | :---: | :--- |
| **4.21 – 5.00** | 5 | **Very Good** | Exceeds ISO/IEC 25010:2023 expectations; ready for municipal deployment |
| **3.41 – 4.20** | 4 | **Good** | Meets ISO/IEC 25010:2023 standards with minor refinements recommended |
| **2.61 – 3.40** | 3 | **Fair** | Moderately meets standards; noticeable improvements required |
| **1.81 – 2.60** | 2 | **Poor** | Below acceptable standards; major revisions needed |
| **1.00 – 1.80** | 1 | **Very Poor** | Fails to meet ISO/IEC 25010:2023 criteria; requires redesign |
