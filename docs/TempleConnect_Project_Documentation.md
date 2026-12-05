# Temple Connect: Salesforce CRM Project Documentation

> **Submission Reminder:** Replace `[bracketed personal details]`, add your `[Unlisted Demo Video Link]`, and insert your captured Salesforce Setup / UI screenshots at each `[Insert Screenshot: ...]` placeholder before exporting to PDF. Never include org passwords in this document.

| Item | Details |
| :--- | :--- |
| **Project** | **Temple Connect — Peetham & Multi-Temple CRM** |
| **Learner name and ID** | `[Learner Name, ID]` |
| **Batch and trainer** | `[Batch, Trainer Name]` |
| **Submission date** | `[DD Month YYYY]` |
| **Developer Edition org** | `https://orgfarm-d22f66527b-dev-ed.develop.my.salesforce.com` *(Lightning App: `/lightning/app/c__Temple_Connect` — no passwords stored)* |
| **Git repository** | `https://github.com/Sairaviteja6/temple-connect-salesforce-` *(Branches: `main` & `feat/finalized-templeconnect-crm`)* |
| **Public directory page** | `https://orgfarm-d22f66527b-dev-ed.develop.my.salesforce-sites.com/directory` *(Visualforce `TempleConnectPublic` page; requires Salesforce Sites Terms activation in Setup)* |
| **Demo video (unlisted)** | `[Unlisted YouTube / Drive Demo Video Link]` |

**Declaration:** This work is my own and all sources are listed in the Appendix. `[Learner Name, Date]`

---

## 1. Project Overview

**Temple Connect** is a native Salesforce Lightning CRM designed for a parent spiritual organization (**Peetham** — demonstrated with *Sri Sringeri Sharada Peetham*, `ORG-SRINGERI`) and its network of regional **Temples and Branches** across India (*Bengaluru `SRN-BLR`, Kalady `SRN-KLD`, Hyderabad `SRN-HYD`, Srisailam `SRN-SRS`, Chennai `SRN-CHN`, Varanasi `SRN-VNS`*). The platform separates institutional executive governance from temple-level counter operations: **Peetham Administrators** onboard temples and review aggregate-only financial summaries without accessing individual devotee PII or individual receipts, while **Temple Administrators and Staff** manage local devotee check-ins, manual donations and sequential PDF receipts, Seva bookings, expenses with multi-stage approvals and itemized line-item roll-ups, and Prasadam/inventory movements within their own temple's security boundary—with controlled cross-temple discovery of basic devotee identity details when devotees visit another branch.

**Key Capabilities:**
1. **Single-Peetham Multi-Temple Governance (`Account` Hierarchy)** with Peetham aggregate KPIs and Income & Expenditure statements (`peethamDashboard`, `reportDashboard`).
2. **Mobile Search-First Temple Devotee CRM (`Contact`)** with database-enforced per-temple uniqueness (`Temple_Mobile_Key__c`), Guided Counter Screen Flow (`TC_Devotee_Counter_Registration_Screen`), and cross-temple basic identity discovery without exposing other temples' financial or Seva history (`devoteeManagement`, `DevoteeService`).
3. **Manual Donations, Concurrency-Safe Official Receipts & Expense Approvals** (`Cash`, `UPI`, `Card`, `Bank Transfer`), printable Visualforce PDF receipts (`DonationReceiptPDF`), void audit trail, itemized `Expense_Line_Item__c` Roll-Up Summaries on `Expense__c`, and `TC_Expense_Approval` Approval Process with record locking.
4. **Seva Booking Lifecycle, Prasadam Counter Sales & Inventory Control** (`Seva_Booking_Record_Page` Dynamic Forms + Status Path, 1-day-prior Scheduled Reminder Flow, atomic stock tracking, negative-stock prevention, automated low-stock task alerts/resets, and scheduled `LowStockMonitorBatch`).

---

## 2. Objectives

Temple Connect replaces fragmented spreadsheets and paper receipt books with a unified, audit-ready Salesforce platform that preserves devotee privacy and strict inter-temple financial isolation.

- **Temple-Scoped Devotee Privacy & Seamless Pilgrimage Experience:** Enforces `Private` OWD across custom objects and `Contact`, with `<Temple_Code>-<Mobile>` composite keys so temples only transact on their own devotee records while still discovering basic identity across the Peetham network when a devotee travels between temples.
- **Aggregate-Only Peetham Financial Oversight:** Gives Peetham leadership real-time visibility into Donations, Paid Seva Fees, Prasadam Counter Sales, Approved Expenses, and Net Operating Surplus per temple via guarded `AnalyticsController.SummaryAggregator`—without exposing individual `Contact`, `Donation__c`, `Donation_Receipt__c`, or `Expense__c` rows.
- **Declarative + Programmatic Automation at Scale:** Combines Custom Metadata-driven thresholds (`Temple_Governance_Setting__mdt`), Validation Bypass (`$Permission.TC_Bypass_Validation`), Fault-handled Flows, OOP notification channels (`ITempleNotifier` hierarchy), modular Trigger Handlers (`TriggerHandlerBase`), and Scheduled Batch Apex (`LowStockMonitorBatch`).

---

## 3. Requirement Analysis, User Stories & Scope

### Business Requirements & User Story Traceability
- **US-01 (Epic A):** As a Peetham Admin, I want one parent Peetham Account to manage multiple regional Temple Accounts via `Account.ParentId` with itemized Expense tracking (`Expense_Line_Item__c`) rolled up to `Expense__c`.
- **US-02 (Epic A):** As a Temple Staff member, I want lookup filters (`Seva_Booking__c.Seva__c`) and inline help text on key fields so counter data entry only picks active Sevas and guides staff cleanly.
- **US-03 (Epic B):** As a Counter Volunteer, I want a Utility Bar (`Temple_Connect_UtilityBar`), Seva Booking Status Path (`Seva_Booking_Status_Path`), and Dynamic Forms (`Seva_Booking_Record_Page`) for rapid counter check-ins and status progression.
- **US-04 (Epic B):** As an Operations Lead, I want deduplicated CSV devotee imports (`DevoteeService.importDevoteesCsv`) keyed on `<TempleCode>-<NormalizedMobile>` so repeat batches load cleanly without duplicates.
- **US-05 (Epic C):** As a Peetham Admin, I want `Minimum Access - Salesforce` + `TC_Peetham_Admin` to grant aggregate analytics and Temple management with zero access to individual devotee PII or receipts.
- **US-06 (Epic C):** As a Temple Admin, I want to provision employees exclusively inside my assigned Temple's Public Group (`TC_Temple_<Code>`) and Permission Set Group (`TC_Temple_Operations_PSG`), with Field History enabled on `Donation__c`, `Expense__c`, `Seva_Booking__c`, and `Inventory_Item__c`.
- **US-07 (Epic D):** As a Finance Reviewer, I want `Expense__c` records to lock under `TC_Expense_Approval` while high-value donations (`>= INR 25,000` from Custom Metadata) trigger Finance Audit Tasks.
- **US-08 (Epic D):** As a Seva Coordinator, I want a Screen Flow (`TC_Devotee_Counter_Registration_Screen`) with mobile/email validation and a Scheduled-Path Flow (`TC_Seva_Booking_Daily_Reminder`) reminding priests 1 day before Confirmed Sevas, with all Flows protected by Fault Paths (`Log_Flow_Fault`).
- **US-09 (Epic D):** As an Integration/Migration Admin, I want a Custom Permission (`TC_Bypass_Validation`) across all 9 validation rules so controlled data loads can bypass UI-facing rules cleanly.
- **US-10 (Epic E):** As a Platform Architect, I want an OOP notification hierarchy (`ITempleNotifier` -> `BaseTempleNotifier` -> `TaskTempleNotifier` / `EmailTempleNotifier`), modular Trigger Handlers (`TriggerHandlerBase`) with re-entrancy recursion guard and Custom Metadata on/off switch (`TempleTriggerConfig`), and scheduled `LowStockMonitorBatch`.
- **US-11 (Epic F):** As a QA Engineer, I want a centralized `TempleTestDataFactory` and 200-record bulk governor tests achieving `>= 85%` org-wide Apex coverage with `100%` passing tests.
- **US-12 (Epic G):** As a Counter User, I want SLDS LWCs built cleanly with `@wire`, `@api`, `refreshApex`, `ShowToastEvent`, loading spinners, empty states, and error alert banners.
- **US-13 (Epic H):** As a Trustee, I want Custom Report Types (`Temples_with_Donations`, `Temples_with_Expenses`), Matrix, Joined, Cross-Filter reports with buckets & summary formulas, and a Dynamic Logged-In-User Dashboard.
- **US-14 (Epic I):** As an Evaluator, I want complete documentation with ERD, UML, Order-of-Execution root-cause analysis, test/UAT tables, and reproducible CLI deployment instructions.

### Scope
- **In Scope:** `Account` (`Peetham` / `Temple`) hierarchy, `Contact` (`Devotee`) Search-First CRM & CSV import, Donations & PDF Receipts, Expenses (`Expense_Line_Item__c` Master-Detail + Roll-Ups + Approval Process), Sevas & Slot Bookings (`Dynamic Forms` + `Path` + Scheduled Reminder Flow), Inventory & Prasadam counter sales (`LowStockMonitorBatch`), Multi-tier Role/Permission Set/PSG/Public Group security, Custom Report Types, Matrix/Joined/Cross-Filter Reports & Dynamic Dashboard, and `TempleConnectPublic` directory page.
- **Covered Services Retained Safely:** Passive/background services (`EventService`, `VisitorStatService`, `DevoteePortalController`) remain deployed, tested (91%–100% coverage in `BulkAndPlatformTests`), and ready for Experience Cloud / Phase-2 activation without cluttering active counter navigation.

### Personas and Licence Plan

| Persona | Role (`UserRole`) | Licence & Profile | Permission Set(s) / PSG | Scope of Access |
| :--- | :--- | :--- | :--- | :--- |
| **System Administrator** | *Org Admin* | `Salesforce` (`System Administrator`) | Full org setup & `TC_Validation_Bypass` | Full deployment, data setup, approval admin, and test execution |
| **Peetham Admin** *(Test User A)* | `Peetham_Administrator` | `Salesforce` (`Minimum Access - Salesforce`) | `TC_Peetham_Admin` | Creates/edits Temples, views aggregate dashboards & statements; **0 access** to individual Contacts/Donations/Expenses |
| **Peetham Finance Admin** | `Peetham_Finance_Administrator` | `Salesforce` (`Minimum Access - Salesforce`) | `TC_Peetham_Finance_Admin` | Read-only consolidated financial analytics (`TC_View_Consolidated_Reports`) |
| **Temple A Admin (Bengaluru)** *(Test User B)* | `Temple_Administrator` | `Salesforce Platform` (`Standard Platform User`) | `TC_Temple_Admin` + `TC_Temple_SRN_BLR` group | Full counter operations & employee provisioning strictly for `SRN-BLR` |
| **Temple B Admin (Kalady)** *(Test User C)* | `Temple_Administrator` | `Salesforce Platform` (`Standard Platform User`) | `TC_Temple_Admin` + `TC_Temple_SRN_KLD` group | Full counter operations & employee provisioning strictly for `SRN-KLD` |
| **Temple Operations Staff** | `Temple_Operations_Staff` | `Salesforce Platform` (`Standard Platform User`) | `TC_Temple_Operations_PSG` (`TC_Seva_Coordinator`, `TC_Inventory_Manager`, `TC_Event_Coordinator`, `TC_Temple_Staff_Volunteer`) | Scoped day-to-day Seva, Inventory, Event, and Devotee operations per Temple |

- `[Insert Screenshot Figure 3-1: Schema Builder ERD showing Account, Contact, Expense_Line_Item__c, and core custom objects]`
- `[Insert Screenshot Figure 3-2: Setup -> Company Information showing Salesforce and Salesforce Platform User Licences]`

---

## 4. Implementation by Epic

### Epic A: Data Modelling and Relational Database Design *(US-01, US-02)*

#### A.1 Objects, Sharing Defaults & Field History Tracking
- **Standard Objects Extended:** `Account` (`Peetham`, `Temple` Record Types), `Contact` (`Devotee` Record Type, `<sharingModel>Private</sharingModel>`).
- **Custom Objects (`Private` OWD unless noted):** `Donation__c` (`Private`), `Donation_Receipt__c` (`Private`), `Receipt_Counter__c` (`Private`), `Expense__c` (`Private`), `Expense_Line_Item__c` (`ControlledByParent` under `Expense__c`), `Seva__c` (`Private`), `Seva_Slot__c` (`Private`), `Seva_Booking__c` (`Private`), `Inventory_Item__c` (`Private`), `Stock_Transaction__c` (`Private`), `Announcement__c` (`Private`), `Organization_Temple_Relationship__c` (`Private`), `Temple_Membership__c` (`Private`), `Payment_Transaction__c` (`Private`), `Temple_Event__c` (`Private`), `Event_Registration__c` (`Private`), `Volunteer_Assignment__c` (`Private`), `Daily_Darshan_Stat__c` (`Private`).
- **Custom Metadata Type:** `Temple_Governance_Setting__mdt` (`High_Value_Donation_Threshold__c`, `Low_Stock_Batch_Size__c`, `Triggers_Enabled__c`, default record `Temple_Governance_Setting.Default`).
- **Field History Tracking Enabled (`<enableHistory>true</enableHistory>`):** Active on `Donation__c` (`Amount__c`, `Status__c`, `Payment_Mode__c`), `Expense__c` (`Amount__c`, `Approval_Status__c`, `Expense_Category__c`, `Temple__c`), `Seva_Booking__c` (`Status__c`, `Seva__c`, `Slot_Time__c`), `Inventory_Item__c`, `Stock_Transaction__c` (`Adjustment_Direction__c`, `Sale_Amount__c`), and `Donation_Receipt__c`.

#### A.2 Master-Detail, Roll-Up Summary, Lookup Filter & Inline Help Text
- **Master-Detail Relationship & Roll-Up Summaries:** `Expense_Line_Item__c.Expense__c` (`MasterDetail` to `Expense__c`, `ControlledByParent`) rolls up via:
  - `Expense__c.Line_Item_Total__c` (`Summary` `SUM` of `Expense_Line_Item__c.Line_Amount__c`)
  - `Expense__c.Line_Item_Count__c` (`Summary` `COUNT` of `Expense_Line_Item__c`)
- **Lookup Filter:** `Seva_Booking__c.Seva__c` restricts selection (`isOptional=false`) to `Seva__c.Is_Active__c = True`, preventing staff from booking retired Sevas.
- **Inline Help Text (`<inlineHelpText>`):** Configured on key operational fields including `Contact.Temple_Mobile_Key__c`, `Contact.Normalized_Mobile__c`, `Donation__c.Amount__c`, `Inventory_Item__c.Minimum_Stock_Level__c`, `Stock_Transaction__c.Sale_Amount__c`, `Expense__c.Line_Item_Total__c`, `Expense__c.Line_Item_Count__c`, `Seva_Booking__c.Seva__c`, and `Expense_Line_Item__c` fields.

#### A.3 Formula Fields
1. **`Inventory_Item__c.Is_Low_Stock__c` (`Checkbox` Formula):** `Current_Stock__c <= Minimum_Stock_Level__c` (`BlankAsZero`) — triggers Low Stock alerts even at exact threshold equality (`<=`).
2. **`Seva_Slot__c.Available_Quantity__c` (`Number` Formula):** `MAX(0, Capacity__c - BLANKVALUE(Booked_Quantity__c, 0))` — prevents negative slot availability display.

#### A.4 Data Model Diagram
```mermaid
erDiagram
    ACCOUNT_PEETHAM ||--o{ ACCOUNT_TEMPLE : "ParentId"
    ACCOUNT_TEMPLE ||--o{ CONTACT_DEVOTEE : "AccountId"
    ACCOUNT_TEMPLE ||--o{ DONATION : "Temple__c"
    CONTACT_DEVOTEE ||--o{ DONATION : "Devotee__c"
    DONATION ||--o| DONATION_RECEIPT : "Donation__c"
    ACCOUNT_TEMPLE ||--o{ SEVA : "Temple__c"
    SEVA ||--o{ SEVA_SLOT : "Seva__c"
    SEVA_SLOT ||--o{ SEVA_BOOKING : "Seva_Slot__c"
    CONTACT_DEVOTEE ||--o{ SEVA_BOOKING : "Devotee__c"
    ACCOUNT_TEMPLE ||--o{ EXPENSE : "Temple__c"
    EXPENSE ||--|{ EXPENSE_LINE_ITEM : "Master-Detail"
    ACCOUNT_TEMPLE ||--o{ INVENTORY_ITEM : "Temple__c"
    INVENTORY_ITEM ||--o{ STOCK_TRANSACTION : "Inventory_Item__c"
    EXPENSE ||--o| STOCK_TRANSACTION : "Related_Expense__c"
```
- *(Complete Object & Field Dictionary is provided in **Appendix A**.)*
- `[Insert Screenshot Figure A-1: Object Manager & Expense__c Roll-Up Summary fields]`
- `[Insert Screenshot Figure A-2: Inline Help Text & Seva_Booking__c.Seva__c Lookup Filter]`
- `[Insert Screenshot Figure A-3: Schema Builder ERD export]`

---

### Epic B: Solution Configuration and Data Management *(US-03, US-04)*

- **B.1 Lightning App & Utility Bar (`Temple_Connect` + `Temple_Connect_UtilityBar`):** `force-app/main/default/applications/Temple_Connect.app-meta.xml` configures Lightning navigation across Executive (`TC_Peetham_Dashboard`, `TC_Temple_Management`, `TC_Analytics_Dashboard`), Temple Operations (`TC_Temple_Dashboard`, `TC_Devotee_CRM`, `TC_Seva_Management`), Finance & Inventory (`TC_Donation_Management`, `TC_Expense_Management`, `TC_Inventory_Management`), and Standard Objects/Reports/Dashboards, plus a persistent **Utility Bar** (`Temple_Connect_UtilityBar.flexipage-meta.xml`) embedding `flexipage:recentItems` (`Seva_Booking__c`, `Donation__c`, `Expense__c`) and `flowruntime:interview` (`TC_Devotee_Counter_Registration_Screen`) for instant counter devotee intake from any tab.
- **B.2 Record Types, Path & Dynamic Forms (`Seva_Booking_Record_Page` + `Seva_Booking_Status_Path`):**
  - `Account`: `Peetham` (`Account-Peetham Layout`) and `Temple` (`Account-Temple Layout`).
  - `Contact`: `Devotee` (`Contact-Devotee Layout`).
  - `Seva_Booking__c`: Interactive **Path** (`Seva_Booking_Status_Path.pathAssistant-meta.xml` across `Requested -> Confirmed -> Completed`) and **Dynamic Forms FlexiPage** (`Seva_Booking_Record_Page.flexipage-meta.xml`) wired via app `<actionOverrides>`, featuring grouped `flexipage:fieldSection` regions and field-level `<visibilityRule>` hiding `Assigned_Priest_Name__c` when `Status__c == 'Cancelled'`.
- **B.3 Data Loading, Upsert Key & Duplicate-Run Proof:**
  - **Upsert / Deduplication Key:** `Contact.Temple_Mobile_Key__c` (`External ID`, `unique=true`, format `<TEMPLE_CODE>-<10DigitMobile>`) and `Contact.Normalized_Mobile__c` (`External ID`) allow idempotent upserts per temple without cross-temple collisions.
  - **Seed Dataset Loaded:** `1` Peetham (`Sri Sringeri Sharada Peetham`), `6` Indian Temples (`SRN-BLR`, `SRN-KLD`, `SRN-HYD`, `SRN-SRS`, `SRN-CHN`, `SRN-VNS`), `16` Devotees, `14` Sevas, `9` Donations & sequential Receipts, `6` Expenses, and `5` Inventory Items.
  - **Duplicate-Run Verification (`DevoteeService.importDevoteesCsv` / `DevoteeServiceTest.testBulkCsvImportAndGuards`):** Re-submitting existing mobile rows alongside invalid/blank-mobile rows in the CSV importer updates/deduplicates existing temple contacts by `Normalized_Mobile__c`, loads only net-new valid rows, and cleanly reports failed/skipped rows in `ImportResult` (`rowsLoaded`, `rowsFailed`, row-level error details) with zero duplicate `Contact` records created.
- **B.4 Duplicate Rules & Matching Rules:** `Contact.matchingRule-meta.xml` (`AccountId + Email`) and `Contact.Devotee_Duplicate_Rule.duplicateRule-meta.xml` (`Allow + Alert`), paired with `Database.DMLOptions.DuplicateRuleHeader.allowSave = true` in `DevoteeService` so valid cross-temple devotee registrations save cleanly while `Temple_Mobile_Key__c` blocks same-temple duplicates.
- `[Insert Screenshot Figure B-1: Utility Bar Counter Flow & Seva Booking Dynamic Forms + Path]`
- `[Insert Screenshot Figure B-2: Setup -> Storage Usage & Duplicate/Matching Rule Configuration]`

---

### Epic C: Multi-Tier Security Model *(US-05, US-06)*

- **C.1 User Management & Licences:** Configured isolated Demo Personas (`peetham.admin@templeconnect.can98.demo`, `temple.blr@templeconnect.can98.demo`, `temple.kld@templeconnect.can98.demo`) under `Salesforce` (`Minimum Access - Salesforce`) and `Salesforce Platform` (`Standard Platform User`) licences, plus `System Administrator`.
- **C.2 Profiles, Permission Sets & Permission Set Group (`TC_Temple_Operations_PSG`):**

| Security Artifact | Assignment / Members | Key Access | Explicitly Restricted / Hidden |
| :--- | :--- | :--- | :--- |
| `TC_Peetham_Admin` | Peetham Admin (`Minimum Access - Salesforce`) | `Account` (R/C/E/ViewAll), `Announcement__c`, `AnalyticsController`, `TempleService`, `TC_Manage_Temples` | **Hidden:** Zero CRUD/FLS on `Contact`, `Donation__c`, `Donation_Receipt__c`, `Expense__c`, `Seva_Booking__c`; blocked from `assignEmployeeToTemple` |
| `TC_Peetham_Finance_Admin` | Peetham Finance Admin | `Account` (Read/ViewAll), `AnalyticsController`, `TC_View_Consolidated_Reports` | Zero individual devotee or transaction PII access |
| `TC_Temple_Admin` | Temple A & Temple B Admins (`Standard Platform User`) | Scoped R/C/E (`ViewAll=false`, `ModifyAll=false`) across Temple objects; employee provisioning (`assignEmployeeToTemple`) | **Hidden:** No `TC_Manage_Temples`; cannot create Temples or access sibling Temples |
| `TC_Temple_Operations_PSG` *(Permission Set Group)* | Temple Operations Staff | Bundles `TC_Seva_Coordinator`, `TC_Inventory_Manager`, `TC_Event_Coordinator`, `TC_Temple_Staff_Volunteer` | Cannot manage Temples, override Accounting approvals, or view cross-temple data |
| `TC_Temple_Accountant` | Temple Accountant | Donations, Receipts, PDF receipts, Expenses (`TC_Manage_Financials`) | Seva admin, Temple creation |
| `TC_Validation_Bypass` | Migration / Admin Maintenance User | Grants Custom Permission `TC_Bypass_Validation` | Never assigned to standard counter or operational staff |
| `TC_Public_Directory_Guest` | Public Guest Site Profile | Read-only Visualforce `TempleConnectPublic` | Zero CRM object CRUD |

- **C.3 Detached Role Hierarchy, OWD & Manual Sharing:** `Contact` and all custom operational objects use `<sharingModel>Private</sharingModel>` (`Expense_Line_Item__c` uses `ControlledByParent`). `Temple_Administrator` (`roles/Temple_Administrator.role-meta.xml`) has no `<parentRole>`, severing Role Hierarchy rollup into `Peetham_Administrator`. `TempleSharingService.cls` provisions `TC_Temple_<Code>` Public Groups, `AccountShare` (`ContactAccessLevel = 'None'`), `ContactShare` (`Edit`), and custom object `__Share` rows synchronously/non-setup split, verified via `UserRecordAccess` (`TempleSharingTest`).
- `[Insert Screenshot Figure C-1: Role Hierarchy, Permission Set Group TC_Temple_Operations_PSG & Hidden FLS on Peetham Admin]`
- `[Insert Screenshot Figure C-2: Login As Proof — Peetham Admin vs Bengaluru Temple Admin vs Kalady Temple Admin]`

---

### Epic D: Business Logic Automation (Declarative) *(US-07, US-08, US-09)*

#### D.1 Validation Rules (9 Active Rules with `$Permission.TC_Bypass_Validation`)
Every validation rule includes the prefix guard `NOT($Permission.TC_Bypass_Validation) && (...)` backed by Custom Permission `TC_Bypass_Validation` (`TC_Validation_Bypass` Permission Set) so authorized bulk migrations or system repairs can bypass UI rules safely:

| Object | Rule Name | Formula Summary (guarded by `NOT($Permission.TC_Bypass_Validation)`) | Error Message |
| :--- | :--- | :--- | :--- |
| `Account` | `Temple_Requires_Code` | `RecordType.DeveloperName = 'Temple' && ISBLANK(Temple_Code__c)` | `Temple Code is required for Temple records.` |
| `Account` | `Temple_Requires_Parent_Peetham` | `RecordType.DeveloperName = 'Temple' && ISBLANK(ParentId) && TEXT(Relationship_Type__c) != 'Independent'` | `An Institution must be associated with a Managing Organization unless marked Independent.` |
| `Contact` | `Opt_In_Requires_Master_Consent` | `(Email_Opt_In__c \|\| SMS_WhatsApp_Opt_In__c) && NOT(Communication_Consent__c)` | `Master Communication Consent must be checked before enabling Email or SMS/WhatsApp opt-in.` |
| `Donation__c` | `Donation_Positive_Amount` | `Amount__c <= 0` | `Donation Amount must be greater than zero.` |
| `Donation__c` | `Donor_Required_Unless_Anonymous` | `NOT(Is_Anonymous__c) && ISBLANK(Devotee__c)` | `Select a Devotee or mark the donation as Anonymous / Hundi.` |
| `Donation_Receipt__c` | `Void_Requires_Reason` | `ISPICKVAL(Status__c, 'Voided') && ISBLANK(Void_Reason__c)` | `Provide a Void Reason when voiding a donation receipt.` |
| `Expense__c` | `Expense_Positive_Amount` | `Amount__c <= 0` | `Expense Amount must be greater than zero.` |
| `Stock_Transaction__c` | `Positive_Quantity` | `Quantity__c <= 0` | `Transaction Quantity must be greater than zero.` |
| `Temple_Event__c` | `End_After_Start` | `End_DateTime__c < Start_DateTime__c` | `Event End Date & Time must be on or after Start Date & Time.` |

#### D.2 Expense Approval Process (`Expense__c.TC_Expense_Approval`)
- **Entry Criteria:** `Expense__c.Amount__c >= 1` (`enableMobile=true`, `allowRecall=true`, `finalApprovalRecordLock=true`).
- **Initial Submission Actions:** Sets `Approval_Status__c = 'Submitted'` via Workflow Field Update `Set_Expense_Submitted` and locks record from unauthorized edits (`Pending` queue).
- **Approval Step & Final Actions:** Ad-hoc assigned approver (`Finance / Temple Admin`) approves (`Set_Expense_Approved` -> `'Approved'`, keeps final lock) or rejects (`Set_Expense_Rejected` -> `'Rejected'`, unlocks record). Recall resets to `'Draft'` (`Set_Expense_Draft`).

#### D.3 Active Flows (6 Flows — Screen, Scheduled Path, After-Save Triggers & Fault Paths)
All **5 automated record-triggered Flows** intentionally run **`RecordAfterSave` (After-Save)** rather than `BeforeSave` because creating related `Task` records, updating child/sibling `Task` statuses, or executing scheduled reminder paths requires the committed `$Record.Id` (`WhatId`) and cross-object DML support. Every DML node in all 6 Flows connects via `<faultConnector>` to a structured error handler (`Log_Flow_Fault` Task or `Friendly_Error_Screen`):

| Flow API Name | Type & Trigger | Entry Conditions | Actions & Fault Handling |
| :--- | :--- | :--- | :--- |
| **`TC_Devotee_Counter_Registration_Screen`** | Screen Flow (`Flow`) embedded in `Temple_Connect_UtilityBar` | Staff invokes from Utility Bar | Dynamic `Temple_Choices` dropdown, Regex mobile/email validation, conditional Email/SMS checkboxes when Master Consent = true, creates `Contact` (`Walk-In`); `<faultConnector>` routes to `Friendly_Error_Screen` showing `{!$Flow.FaultMessage}` |
| **`TC_Seva_Booking_Daily_Reminder`** | Record-Triggered (`RecordAfterSave`, `CreateAndUpdate`) | `Status__c = 'Confirmed'` AND `Booking_Date__c != null` (`doesRequireRecordChangedToMeetCriteria=true`) | **Scheduled Path (`Send_One_Day_Prior_Reminder`):** `-1` Day before `Booking_Date__c`, creates preparation reminder `Task` (`Upcoming Seva Reminder (Tomorrow)`); `<faultConnector>` -> `Log_Seva_Reminder_Fault` |
| **`TC_High_Value_Donation_Audit_Task`** | Record-Triggered (`RecordAfterSave`, `CreateAndUpdate`) | `Amount__c > 0`, `Status__c = 'Recorded'`, `High_Value_Audit_Task_Created__c = false` + Decision comparing `$Record.Amount__c >= $CustomMetadata.Temple_Governance_Setting__mdt.Default.High_Value_Donation_Threshold__c` *(₹25,000 default)* | Creates High-Priority Audit `Task`, marks `High_Value_Audit_Task_Created__c = true`; `<faultConnector>` on both DML nodes -> `Log_Flow_Fault` |
| **`TC_Expense_Approval_Review_Task`** | Record-Triggered (`RecordAfterSave`, `CreateAndUpdate`) | `Approval_Status__c = 'Submitted'` (`doesRequireRecordChangedToMeetCriteria=true`) | Creates Finance Review `Task`; `<faultConnector>` -> `Log_Flow_Fault` |
| **`TC_Inventory_Low_Stock_Task_Alert`** | Record-Triggered (`RecordAfterSave`, `Update`) | `Is_Low_Stock__c = true`, `Is_Active__c = true`, `Low_Stock_Alert_Open__c = false` | Creates replenishment `Task` and sets `Low_Stock_Alert_Open__c = true`; `<faultConnector>` -> `Log_Flow_Fault` |
| **`TC_Inventory_Low_Stock_Reset`** | Record-Triggered (`RecordAfterSave`, `Update`) | `Is_Low_Stock__c = false`, `Low_Stock_Alert_Open__c = true` | Marks open replenishment `Task`s `Completed` and clears `Low_Stock_Alert_Open__c`; `<faultConnector>` -> `Log_Flow_Fault` |

- `[Insert Screenshot Figure D-1: TC_Expense_Approval Process & Locked Submitted Expense]`
- `[Insert Screenshot Figure D-2: Screen Flow TC_Devotee_Counter_Registration_Screen & Fault Screen]`
- `[Insert Screenshot Figure D-3: Scheduled Flow TC_Seva_Booking_Daily_Reminder & After-Save Fault Connectors]`

---

### Epic E: Apex Programming, OOP, Batch & Trigger Framework *(US-10)*

#### E.1 OOP Notification Hierarchy (`ITempleNotifier` -> `BaseTempleNotifier` -> Subclasses)
- **`ITempleNotifier.cls`:** Interface declaring `getChannelName()`, `sendSingle(...)`, and `sendBatch(...)`.
- **`BaseTempleNotifier.cls`:** Abstract base class encapsulating payload validation, `[Channel]` message formatting (`formatMessage`), single-to-batch delegation, and `protected abstract Integer dispatch(List<NotificationEntry> entries)`.
- **`TaskTempleNotifier.cls` & `EmailTempleNotifier.cls`:** Concrete subclasses implementing channel-specific Task creation (`Database.insert(..., false)`) and guarded SingleEmailMessage dispatch (`Messaging.sendEmail(..., false)`).

#### E.2 UML Class Diagram
```mermaid
classDiagram
    class ITempleNotifier {
        <<interface>>
        +getChannelName() String
        +sendSingle(whatId, recipientUserId, subject, messageBody) Integer
        +sendBatch(whatIds, recipientUserIds, subjects, messageBodies) Integer
    }
    class BaseTempleNotifier {
        <<abstract>>
        +sendSingle(...) Integer
        +sendBatch(...) Integer
        #formatMessage(rawBody) String
        #dispatch(entries)* Integer
    }
    class TaskTempleNotifier {
        +getChannelName() String
        #dispatch(entries) Integer
    }
    class EmailTempleNotifier {
        +getChannelName() String
        #dispatch(entries) Integer
    }
    class TriggerHandlerBase {
        <<abstract>>
        +bypass(handlerName)$
        +clearBypass(handlerName)$
        +run()
        #getHandlerName()* String
        #beforeInsert()
        #beforeUpdate()
        #afterInsert()
        #afterUpdate()
    }
    class AccountTriggerHandler
    class ContactTriggerHandler
    class DonationTriggerHandler
    class StockTransactionTriggerHandler
    class TempleTriggerConfig {
        +areTriggersEnabled()$ Boolean
        +getHighValueDonationThreshold()$ Decimal
        +getLowStockBatchSize()$ Integer
    }
    class LowStockMonitorBatch {
        +itemsScanned Integer
        +alertsDispatched Integer
        +execute(SchedulableContext)
        +start(BatchableContext) QueryLocator
        +execute(BatchableContext, scope)
        +finish(BatchableContext)
    }

    ITempleNotifier <|.. BaseTempleNotifier
    BaseTempleNotifier <|-- TaskTempleNotifier
    BaseTempleNotifier <|-- EmailTempleNotifier
    TriggerHandlerBase <|-- AccountTriggerHandler
    TriggerHandlerBase <|-- ContactTriggerHandler
    TriggerHandlerBase <|-- DonationTriggerHandler
    TriggerHandlerBase <|-- StockTransactionTriggerHandler
    TriggerHandlerBase ..> TempleTriggerConfig : checks switch
    LowStockMonitorBatch ..> TempleTriggerConfig : batch size
    LowStockMonitorBatch ..> TaskTempleNotifier : dispatches alerts
```

#### E.3 Trigger Framework, Recursion Guard, On/Off Switch & Custom Metadata
- **`TempleTriggerConfig.cls`:** Reads `Temple_Governance_Setting__mdt.getInstance('Default')` for `Triggers_Enabled__c`, `High_Value_Donation_Threshold__c` (`25000`), and `Low_Stock_Batch_Size__c` (`200`), with `@TestVisible` overrides for unit testing.
- **`TriggerHandlerBase.cls`:** Enforces the Custom Metadata on/off switch (`TempleTriggerConfig.areTriggersEnabled()`), per-handler bypass (`bypass()` / `clearBypass()`), and re-entrancy recursion guard (`activeExecutionKeys` `Set<String>` keyed by `handlerName + ':' + Trigger.operationType` cleaned up in `finally`).
- **Refactored Triggers & `without sharing` Handlers:** All 4 triggers (`AccountTrigger`, `ContactTrigger`, `DonationTrigger`, `StockTransactionTrigger`) delegate in 1 line (`new <Handler>().run();`) to `AccountTriggerHandler`, `ContactTriggerHandler`, `DonationTriggerHandler`, and `StockTransactionTriggerHandler`. Handlers declare `without sharing` so system invariants (e.g., Peetham Admin `Temple_Code__c` cascades to private `Contact`s and manual `__Share` provisioning) operate reliably.

#### E.4 Scheduled Batch Apex (`LowStockMonitorBatch`)
- **`LowStockMonitorBatch.cls`:** Implements `Database.Batchable<SObject>, Database.Stateful, Schedulable`. Configured batch size from `Temple_Governance_Setting__mdt.Default.Low_Stock_Batch_Size__c` (`200`) scans active low-stock items (`Is_Active__c = true AND Is_Low_Stock__c = true AND Low_Stock_Alert_Open__c = false`), dispatches batch alerts via `ITempleNotifier notifier = new TaskTempleNotifier()`, and marks `Low_Stock_Alert_Open__c = true`.

#### E.5 Key Code Listing (15 Lines — `TriggerHandlerBase.run()` + `LowStockMonitorBatch.execute()`)
```apex
public void run() {
    if (!Trigger.isExecuting || !TempleTriggerConfig.areTriggersEnabled()) { return; }
    String handlerName = getHandlerName();
    if (bypassedHandlers.contains(handlerName)) { return; }
    String execKey = handlerName + ':' + String.valueOf(Trigger.operationType);
    if (activeExecutionKeys.contains(execKey)) { return; }
    activeExecutionKeys.add(execKey);
    try {
        if (Trigger.isBefore && Trigger.isInsert) { beforeInsert(); }
        else if (Trigger.isBefore && Trigger.isUpdate) { beforeUpdate(); }
        else if (Trigger.isAfter && Trigger.isInsert) { afterInsert(); }
        else if (Trigger.isAfter && Trigger.isUpdate) { afterUpdate(); }
    } finally {
        activeExecutionKeys.remove(execKey);
    }
}
```

#### E.6 200-Record Bulk Governor Proof (`measure_200_limits.apex` & `BulkAndPlatformTests`)
Executed `insert devs` across **200 Devotee `Contact` records** inside `temple-dev` (`ContactTriggerHandler` + `TempleSharingService.shareContactsByTemple`):
- **Rows Inserted:** `200`
- **SOQL Queries Used:** `3` of `100` (`BULK_200_METRICS|ROWS=200|SOQL=3|DML=1|CPU_MS=1052`)
- **DML Statements Used:** `1` of `150`
- **CPU Time:** `1,052 ms` of `10,000 ms`
- `[Insert Screenshot Figure E-1: Apex Classes, Custom Metadata Temple_Governance_Setting__mdt & Triggers in Setup]`

---

### Epic F: Testing, Coverage & Analytical Problem Solving *(US-11)*

- **Test Data Factory (`TempleTestDataFactory.cls`):** Reusable `@IsTest` builders (`createPeetham`, `createTemple`, `createDevotee`, `createDevotees(templeId, 200, ...)`, `createSeva`, `createInventoryItem`, `createExpense`, `createDonations`, `createTestUserWithPermissionSets`).
- **Latest Verified Full Local Test Run (`Test Run Id: 707gL00001i82q9QAA`):**
  - **Outcome:** **21 / 21 Passed (`100%` Pass Rate, `0` Failed, `0` Skipped, Total Time `75,344 ms`)**
  - **Org-Wide Code Coverage:** **`87%`** *(Every single Apex Class and Trigger is between **81% and 100%**)*:
    - `AccountTrigger` `100%`, `ContactTrigger` `100%`, `DonationTrigger` `100%`, `StockTransactionTrigger` `100%`, `TempleMembershipTrigger` `100%`, `EventRegistrationTrigger` `95%`
    - `AccountTriggerHandler` `100%`, `DonationTriggerHandler` `100%`, `StockTransactionTriggerHandler` `94%`, `ContactTriggerHandler` `92%`, `TriggerHandlerBase` `86%`, `TempleTriggerConfig` `86%`, `TempleMembershipTriggerHandler` `86%`
    - `VisitorStatService` `100%`, `TempleConnectPublicController` `99%`, `LowStockMonitorBatch` `97%`, `TaskTempleNotifier` `95%`, `DevoteePortalController` `94%`, `BaseTempleNotifier` `91%`, `EventService` `91%`, `ExpenseService` `91%`, `AnnouncementService` `91%`, `DevoteeService` `90%`, `InventoryService` `89%`, `SevaService` `87%`, `AnalyticsController` `87%`, `EmailTempleNotifier` `85%`, `TempleService` `84%`, `TempleSharingService` `83%`, `DonationReceiptPDFController` `83%`, `DonationService` `81%`.

#### Debug Log & Root-Cause Analysis (Salesforce Order of Execution)

| Bug Observed | How Found | Exact Order-of-Execution Step | Root Cause | Permanent Fix & Prevention |
| :--- | :--- | :--- | :--- | :--- |
| **1. Peetham Admin `Temple_Code__c` Cascade Blocked** | `DevoteeServiceTest.testTempleSpecificDevoteesSameMobileAcrossTemples` failed (`Expected TPL-DA-NEW-..., Actual TPL-DA-...`) | **Step 7 (`After Update` Triggers)** on `Account` | `AccountTriggerHandler` originally declared `with sharing`; `Peetham Admin` had zero `Contact` sharing, so SOQL returned 0 child contacts during cascade | Changed Trigger Handlers (`AccountTriggerHandler`, etc.) to `without sharing` so system invariants execute regardless of caller sharing; covered in automated `System.runAs` tests |
| **2. Cross-Temple Duplicate Rule Blocking** | `DevoteeServiceTest` failed inserting identical mobile in Temple B | **Step 6 (Duplicate Rules)** before `After Insert` | Standard `DuplicateRule` flagged same mobile across different `AccountId`s despite distinct `Temple_Mobile_Key__c` | Passed `Database.DMLOptions.DuplicateRuleHeader.allowSave = true` in `DevoteeService`, relying on DB-unique `Temple_Mobile_Key__c` for per-temple uniqueness |
| **3. `MIXED_DML_OPERATION` on Staff Provisioning** | Provisioning staff into `GroupMember` & creating `AccountShare` in one transaction | **Step 7/20 (DML & Post-Commit)** | Setup objects (`GroupMember`, `PermissionSetAssignment`) and Non-Setup objects (`ContactShare`) cannot share one synchronous Apex transaction | Split into two LWC-sequenced Apex calls (`assignEmployeeToTemple` -> `syncAndVerifyTempleAccess`) and `System.runAs` separation in `TempleTestDataFactory` |
| **4. Minimum Access Peetham Admin FLS Error** | Live `Login As` test on `TC_Temple_Management` & `TC_Analytics_Dashboard` | **UI Wire / `WITH USER_MODE` / FLS Enforcement** | `Minimum Access - Salesforce` lacked explicit FLS on `Account.ParentId`, `Account.BillingAddress`, and `DonationService` access | Added explicit FLS + class access to `TC_Peetham_Admin` and verified via `TempleSharingTest` |

- `[Insert Screenshot Figure F-1: Setup -> Apex Test Execution showing 21/21 Passed and 87% Org-Wide Coverage]`
- `[Insert Screenshot Figure F-2: Debug Log showing BULK_200_METRICS|ROWS=200|SOQL=3|DML=1|CPU_MS=1052]`

---

### Epic G: Web UI, Lightning Web Components and MVC *(US-12)*

- **MVC Implementation:** `.html` Templates act as Views; `.js` ES6 Modules act as Client Controllers; `@AuraEnabled` `with sharing` Apex Services act as Server Controllers; Custom/Standard SObjects act as Models.
- **Lightning Component Patterns Verified in Codebase:**
  - **`@wire` Adapters:** Used across `templeManagement`, `devoteeManagement`, `donationManagement`, `sevaManagement`, `expenseManagement`, `inventoryManagement`, `reportDashboard`, `templeDashboard` (e.g., `@wire(getCurrentUserContext)`, `@wire(getAccessibleTemples)`).
  - **`@api` Public Properties:** `devoteeManagement` and `templeDashboard` expose `@api recordId` so components adapt dynamically on Record Pages vs App Tabs.
  - **`refreshApex` Cache Synchronization:** `templeManagement` stores `this.wiredTemplesResult` / `this.wiredPeethamsResult` and calls `await refreshApex(...)` after Temple/Peetham saves or edits so `@wire` caches update cleanly without full page reloads.
  - **`ShowToastEvent` Notifications & Error Extraction:** All operational LWCs wrap imperative Apex calls in `try/catch` blocks, parse Aura exceptions cleanly, and dispatch `ShowToastEvent` feedback.
  - **Loading, Empty & Error States (`sevaManagement`, `inventoryManagement`, `reportDashboard`):** Added `isLoading` `<lightning-spinner>` overlays, `errorMessage` SLDS alert banners (`slds-alert_error`), and explicit empty-state messages across tabs/tables.
- `[Insert Screenshot Figure G-1: Devotee CRM Counter Search, Utility Bar & Cross-Temple Discovery]`
- `[Insert Screenshot Figure G-2: Donations & Printable Visualforce Receipt Modal]`
- `[Insert Screenshot Figure G-3: Seva Booking / Inventory Loading Spinner & Empty/Error State Handling]`

---

### Epic H: Custom Reporting and Analytics *(US-13)*

- **Custom Report Types:**
  1. `Temples_with_Donations` (`Temples_with_Donations.reportType-meta.xml`): Outer-joins `Account` with child `Donations__r`.
  2. `Temples_with_Expenses` (`Temples_with_Expenses.reportType-meta.xml`): Outer-joins `Account` with child `Expenses__r`.
- **Reports in `Temple_Connect_Reports` (`8` Reports):**
  1. `Donations_Matrix_by_Temple_and_Mode` *(Matrix Report)*: Cross-tabulates `Temple__c` (down) by `Payment_Mode__c` (across), includes Bucket Field `Donation Tier` (`Micro <= ₹1,000`, `Standard`, `High Value >= ₹25,000`), Custom Summary Formula `Average Donation (INR)` (`Donation__c.Amount__c:SUM / RowCount`), and Horizontal Stacked Bar chart.
  2. `Temple_Finance_Joined` *(Joined `MultiBlock` Report)*: Combines `Temples_with_Donations__c` (`B0`) and `Temples_with_Expenses__c` (`B1`) joined on `Account` (`Temple`).
  3. `Temples_with_High_Value_Donations` *(Cross-Filter Report)*: Filters `Account` records `WITH` child `Donation__c` (`Amount__c >= 25000`).
  4. Summary Reports: `Devotees_by_Temple`, `Donations_Summary_by_Temple`, `Expenses_Summary_by_Temple`, `Seva_Bookings_by_Temple`, `Inventory_Status_by_Temple` (plus legacy `Devotee_Memberships_by_Temple`, `Event_Registrations_by_Temple`).
- **Dynamic Executive Dashboard (`Temple_Connect_Executive_Dashboard`) & Chart Rationale:** Configured as `<dashboardType>LoggedInUser</dashboardType>` so each logged-in Temple Admin sees only their Temple while Peetham Admins see authorized summaries:
  - *Donations by Temple (Horizontal Bar Chart):* Chosen so long multi-word Indian Temple names display horizontally without label truncation while allowing quick side-by-side comparison of fundraising volume.
  - *Donations by Temple & Payment Mode (Stacked Horizontal Bar):* Chosen in the Matrix report to show both total donation volume per temple and proportional split across Cash vs UPI vs Bank Transfer.
  - *Expenses by Temple (Horizontal Bar Chart):* Matches Donations orientation for visual parity during Trustee budget review.
  - *Seva Bookings by Temple (Vertical Column Chart):* Best suited for comparing discrete transaction counts and Seva revenue across branches.
  - *Inventory Status by Temple (Dashboard Table with Conditional Highlighting):* Enables exact stock numbers and instant Red/Amber/Green risk scanning per item without losing numeric precision.
  - **Scheduled Report Subscription:** Configure `Donations_Matrix_by_Temple_and_Mode` / `Expenses_Summary_by_Temple` Weekly Monday 08:00 AM subscription to Peetham Finance Admin in Reports -> Subscribe UI (`[Insert Screenshot: Report Subscription Modal]`).
- `[Insert Screenshot Figure H-1: Matrix, Joined & Cross-Filter Reports in Temple Connect Reports]`
- `[Insert Screenshot Figure H-2: Dynamic Dashboard viewed by two different users & Report Subscription]`

---

### Epic I: Documentation, Presentation & Communication *(US-14)*

- **I.1 Git Repository & Second-Org Verification:** All source, Apex tests, custom metadata, flows, reports, and documentation are pushed cleanly to `https://github.com/Sairaviteja6/temple-connect-salesforce-` (`main` & `feat/finalized-templeconnect-crm`). `[Insert Screenshot: GitHub repo & Second Developer Org clean deploy + 21/21 test run]`
- **I.2 Demo Video & 9-Step Walkthrough Timestamps:** `[Add Unlisted YouTube / Drive Video Link]`
  1. `00:00` Problem Statement & Single-Peetham Architecture Overview (`Account` hierarchy + `Private` OWD)
  2. `01:15` Utility Bar Screen Flow (`TC_Devotee_Counter_Registration_Screen`) & Search-First Devotee CRM + Cross-Temple Discovery
  3. `02:45` Manual Donation, `FOR UPDATE` Sequential Receipt, Visualforce PDF & `>= ₹25,000` Audit Task Flow
  4. `04:15` Expense Line Items Roll-Up Summary & `TC_Expense_Approval` Submit/Lock/Approve
  5. `05:30` Seva Booking Dynamic Forms, Path & 1-Day-Prior Scheduled Reminder Flow
  6. `06:45` Inventory Stock Movement, Prasadam Sale & `LowStockMonitorBatch` + Alert/Reset Flows
  7. `08:00` Matrix, Joined, Cross-Filter Reports & Logged-In-User Dynamic Dashboard
  8. `09:15` Security Proof (`Peetham Admin` vs `SRN-BLR` Admin vs `SRN-KLD` Admin + Temple Admin `Provision Employee`)
  9. `10:45` 21/21 Apex Tests (`87%` Coverage), 200-Record Governor Limits Proof & Conclusion

---

## 5. Testing & UAT Verification

### Automated & Technical Test Matrix (`T-01` – `T-10`)

| Test Case ID | Scenario & Input | Expected Result | Verified Outcome |
| :--- | :--- | :--- | :--- |
| **T-01** | Create Temple without `Temple_Code__c` or `ParentId`; or negative Expense without `TC_Bypass_Validation` | Validation Rule blocks save (`FIELD_CUSTOM_VALIDATION_EXCEPTION`), while user with `TC_Validation_Bypass` bypasses | Pass *(Apex + UI)* |
| **T-02** | Register same mobile (`9845012345`) in `SRN-BLR` and `SRN-KLD` | Two distinct Contacts created (`SRN-BLR-9845012345`, `SRN-KLD-9845012345`); duplicate within same temple blocked | Pass |
| **T-03** | Search `9447112233` (`SRN-KLD` devotee) from `SRN-BLR` | Basic profile (`Padmavathi Menon`) displayed; `0` Kalady donations/sevas shown; **Register in This Temple** works | Pass |
| **T-04** | Record manual UPI Donation `>= ₹25,000` | Receipt `TC-YYYY-XXXXXX` created, PDF renders, High-Value Audit Task Flow fires driven by `Temple_Governance_Setting__mdt` | Pass |
| **T-05** | Void receipt without reason vs with reason | Blocked (`Void_Requires_Reason`); succeeds with reason & updates donation status | Pass |
| **T-06** | Create `Expense__c` with 2 `Expense_Line_Item__c` rows (`₹3,000 + ₹1,500`) & submit for `TC_Expense_Approval` | `Line_Item_Total__c = ₹4,500`, `Line_Item_Count__c = 2`, status becomes `Submitted` (Pending) -> `Approved` / `Rejected` | Pass *(Apex Verified)* |
| **T-07** | Inventory drops `<= Minimum_Stock_Level__c` then runs `LowStockMonitorBatch` / replenishes | Alert Flow & Batch create replenishment Task (`Low_Stock_Alert_Open__c = true`); Reset Flow closes Task & clears flag | Pass |
| **T-08** | Run as `Peetham Admin` (`Minimum Access - Salesforce`) | Creates/edits Temples, sees aggregate totals; `0` Contacts/Donations/Receipts/Expenses visible; blocked from `assignEmployeeToTemple` | Pass |
| **T-09** | Run as `SRN-BLR` Admin & Provision Employee | Provisions staff inside `SRN-BLR`, accesses `SRN-BLR` records; blocked from `SRN-KLD` records & Temple creation | Pass |
| **T-10** | Bulk 200-record `Contact` & `Donation__c` inserts (`BulkAndPlatformTests` + `measure_200_limits.apex`) | All 200 rows commit cleanly (`SOQL = 3/100`, `DML = 1/150`, `CPU = 1,052 ms`) | Pass *(21/21, 87% Cov)* |

### User Acceptance Testing (10 UAT Cases)

| UAT ID | Business Persona | UAT Step Performed | Acceptance Criteria | Result |
| :--- | :--- | :--- | :--- | :--- |
| **UAT-01** | Peetham Admin | Log in -> `Temple Management` -> Onboard new Temple branch | Temple creates with `ParentId` = Peetham & `TC_Temple_<Code>` Public Group initializes | Pass |
| **UAT-02** | Peetham Admin | Attempt to view `Devotee CRM` or `Donations` tab | Zero individual Devotee Contacts, Donations, or Receipts visible; Dashboard aggregates remain accurate | Pass |
| **UAT-03** | Bengaluru Admin | Open `Temple Dashboard` -> Click `Provision Employee` | User added to `TC_Temple_SRN_BLR` & assigned Permission Set without `MIXED_DML_OPERATION` error | Pass |
| **UAT-04** | Counter Staff | Open Utility Bar `Counter Devotee Intake` Screen Flow -> Enter invalid 8-digit phone -> Fix & submit | Validation blocks bad mobile; valid mobile creates Devotee; fault triggers friendly error screen if duplicate | Pass |
| **UAT-05** | Counter Staff | Enter `9447112233` in `Devotee CRM` at Bengaluru | Sees basic identity from Kalady network; clicks `Register in This Temple` cleanly | Pass |
| **UAT-06** | Temple Accountant | Record `₹30,000` Bank Transfer donation -> Print Receipt PDF | `TC-YYYY-XXXXXX` receipt PDF renders; Finance Audit Verification Task created automatically | Pass |
| **UAT-07** | Temple Accountant | Void test receipt with blank reason -> Retry with `'Duplicate bank entry'` | Blocked first time; second attempt voids receipt & marks Donation cancelled | Pass |
| **UAT-08** | Seva Coordinator | Book `Rudrabhisheka` using `Seva_Booking_Record_Page`, mark `Confirmed`, then test `Cancelled` | Path advances stages; `Assigned_Priest_Name__c` hides cleanly on `Cancelled`; 1-day-prior Reminder queued | Pass |
| **UAT-09** | Inventory Manager | Record `Purchase` (`Create Expense` checked) then `Sale` (`Sale_Amount__c = ₹450`) | Stock balance adjusts atomically; negative-stock attempt blocked; Prasadam revenue appears separately in Surplus | Pass |
| **UAT-10** | Peetham Trustee | Open `Donations Matrix by Temple and Mode`, `Temple Finance Joined` & `Executive Dashboard` | Matrix buckets/averages render; Joined report shows Donations & Expenses by Temple; Dashboard respects viewer sharing | Pass |

- `[Insert Screenshots T-01 through T-10 and UAT-01 through UAT-10 Input/Output]`

---

## 6. Conclusion & Key Learnings

Temple Connect demonstrates end-to-end Salesforce architecture blending strict multi-tenant security (`Private` OWD, detached Role Hierarchy, Permission Set Groups, FLS, `without sharing` invariants vs `with sharing` + `WITH USER_MODE` UI controllers) with declarative Flow/Approval automation and enterprise Apex patterns (Interfaces, Abstract Base Classes, Trigger Handler Frameworks with Custom Metadata switches and recursion guards, Batch/Schedulable Apex, and a 200-record Test Data Factory achieving **21/21 passing tests and 87% Org-Wide Code Coverage**).

**What I Learned:**
1. Separating `Setup` (`GroupMember` / `PermissionSetAssignment`) and `Non-Setup` (`AccountShare` / `ContactShare`) operations prevents `MIXED_DML_OPERATION` failures in self-service provisioning LWCs and Apex tests.
2. Keeping Trigger Handlers `without sharing` while keeping UI/Analytics controllers `with sharing` + `WITH USER_MODE` ensures system-level cascades (such as Peetham Admins renaming a `Temple_Code__c` with child Contacts) work safely without relaxing user-level privacy.
3. Moving business thresholds (`25000`) and trigger kill-switches into `Temple_Governance_Setting__mdt` avoids hardcoded deployments in production orgs.

---

## 7. Appendix: Object & Field Dictionary

| Object API Name | Label | Sharing Model | Key Fields (API Name, Type, Purpose) |
| :--- | :--- | :--- | :--- |
| `Account` | Organization / Temple | Public R/W (RT + `AccountShare`) | `Organization_Code__c` (`Text`, ExtId), `Temple_Code__c` (`Text`, ExtId), `Organization_Type__c` (`Picklist`), `Relationship_Type__c` (`Picklist`), `ParentId` (`Lookup`), `Primary_Admin__c` (`Lookup(User)`), `Presiding_Deity__c` (`Text`), `Operational_Status__c` (`Picklist`) |
| `Contact` | Devotee | `Private` | `Devotee_Code__c` (`AutoNumber`), `Normalized_Mobile__c` (`Text`, ExtId), `Temple_Mobile_Key__c` (`Text`, Unique ExtId), `Primary_Temple__c` (`Lookup(Account)`), `Gotra__c` (`Text`), `Nakshatra__c` (`Picklist`/`Text`), `Rashi__c` (`Text`), `Communication_Consent__c` (`Checkbox`), `Email_Opt_In__c` (`Checkbox`), `SMS_WhatsApp_Opt_In__c` (`Checkbox`), `Registration_Source__c` (`Picklist`) |
| `Donation__c` | Donation | `Private` (History Enabled) | `Temple__c` (`Lookup`), `Devotee__c` (`Lookup`), `Amount__c` (`Currency`, Tracked), `Donation_Date__c` (`Date`), `Payment_Mode__c` (`Picklist`, Tracked), `Donation_Purpose__c` (`Picklist`), `Status__c` (`Picklist`, Tracked), `Is_Anonymous__c` (`Checkbox`), `High_Value_Audit_Task_Created__c` (`Checkbox`), `Reference_Number__c` (`Text`) |
| `Donation_Receipt__c` | Donation Receipt | `Private` (History Enabled) | `Receipt_Number__c` (`Text`, Unique ExtId `TC-YYYY-XXXXXX`), `Donation__c` (`Lookup`), `Temple__c` (`Lookup`), `Devotee__c` (`Lookup`), `Amount__c` (`Currency`), `Status__c` (`Picklist`), `Void_Reason__c` (`TextArea`) |
| `Expense__c` | Expense | `Private` (History Enabled) | `Temple__c` (`Lookup`, Tracked), `Amount__c` (`Currency`, Tracked), `Expense_Category__c` (`Picklist`, Tracked), `Approval_Status__c` (`Picklist`, Tracked), `Line_Item_Total__c` (`Roll-Up SUM`), `Line_Item_Count__c` (`Roll-Up COUNT`), `Vendor_Name__c` (`Text`), `Invoice_Reference__c` (`Text`) |
| `Expense_Line_Item__c` | Expense Line Item | `ControlledByParent` | `Expense__c` (`MasterDetail` to `Expense__c`), `Item_Description__c` (`Text(255)`), `Line_Amount__c` (`Currency(16,2)`) |
| `Seva__c` | Seva | `Private` | `Temple__c` (`Lookup`), `Category__c` (`Picklist`), `Fee__c` (`Currency`), `Default_Daily_Slots__c` (`Number`), `Is_Active__c` (`Checkbox`) |
| `Seva_Slot__c` | Seva Slot | `Private` | `Temple__c` (`Lookup`), `Seva__c` (`Lookup`), `Slot_Date__c` (`Date`), `Slot_Label__c` (`Text`), `Capacity__c` (`Number`), `Booked_Quantity__c` (`Number`), `Available_Quantity__c` (`Formula: MAX(0, Capacity__c - BLANKVALUE(Booked_Quantity__c, 0))`) |
| `Seva_Booking__c` | Seva Booking | `Private` (History Enabled) | `Temple__c` (`Lookup`), `Seva__c` (`Lookup` w/ Filter `Is_Active__c = True`), `Seva_Slot__c` (`Lookup`), `Devotee__c` (`Lookup`), `Booking_Date__c` (`Date`), `Slot_Time__c` (`Picklist`, Tracked), `Quantity__c` (`Number`), `Total_Amount__c` (`Currency`), `Status__c` (`Picklist`, Tracked), `Assigned_Priest_Name__c` (`Text`), `Sankalpam_Notes__c` (`TextArea`) |
| `Inventory_Item__c` | Inventory Item | `Private` (History Enabled) | `Temple__c` (`Lookup`), `Item_Code__c` (`Text`, ExtId), `Category__c` (`Picklist`), `Unit_Of_Measure__c` (`Picklist`), `Opening_Stock__c` (`Number`), `Current_Stock__c` (`Number`), `Minimum_Stock_Level__c` (`Number`), `Is_Low_Stock__c` (`Formula: Current_Stock__c <= Minimum_Stock_Level__c`), `Low_Stock_Alert_Open__c` (`Checkbox`), `Is_Active__c` (`Checkbox`) |
| `Stock_Transaction__c` | Stock Transaction | `Private` (History Enabled) | `Inventory_Item__c` (`Lookup`), `Temple__c` (`Lookup`), `Transaction_Type__c` (`Picklist`), `Adjustment_Direction__c` (`Picklist`, Tracked), `Quantity__c` (`Number`), `Sale_Amount__c` (`Currency`, Tracked), `Total_Cost__c` (`Currency`), `Related_Expense__c` (`Lookup`) |
| `Temple_Governance_Setting__mdt` | Temple Governance Setting | `Public` (CMT) | `High_Value_Donation_Threshold__c` (`Currency`, default `25000`), `Low_Stock_Batch_Size__c` (`Number`, default `200`), `Triggers_Enabled__c` (`Checkbox`, default `true`) |
