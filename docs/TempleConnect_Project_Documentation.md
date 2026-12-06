# Faith Connect: Multi-Faith Salesforce CRM Project Documentation

> **Submission Checklist:** Fill in `[Learner Name, ID]`, `[Batch, Trainer Name]`, `[DD Month YYYY]`, and `[Unlisted Demo Video Link]` below, and paste your captured Salesforce Setup / UI screenshots at each `[Insert Screenshot ...]` marker before exporting to PDF. No org passwords are stored in this document.

| Item | Details |
| :--- | :--- |
| **Project** | **Faith Connect — Multi-Faith Religious Institution & Congregation CRM** |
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

**Faith Connect** is a native Salesforce Lightning CRM designed as a universal, faith-agnostic platform for religious governing bodies (Dioceses, Peethams, Trusts, Endowment Boards, Sanghas) and their affiliated places of worship across faiths (**Christian Churches, Hindu Temples, Gurudwaras, Masjids, Buddhist Viharas, and charitable spiritual centres**). Central governing executives use it to onboard regional branches and monitor consolidated offerings and budgets without viewing private congregant PII, while local Branch Administrators, Accountants, Service/Seva Coordinators, and Counter Volunteers use it daily to check in members/devotees, issue official PDF offering receipts, schedule religious services/ceremonies, approve itemized expenses, and control community kitchen/material stock. *(In the live reference org, the platform is demonstrated with Sri Sringeri Sharada Peetham (`ORG-SRINGERI`) and 6 affiliated branches across India — `SRN-BLR`, `SRN-KLD`, `SRN-HYD`, `SRN-SRS`, `SRN-CHN`, `SRN-VNS` — while remaining directly applicable to Churches, Parishes, Masjids, Gurudwaras, and any multi-branch religious trust; underlying Salesforce schema API identifiers such as `Temple_Connect`, `Temple__c`, and `Seva__c` are preserved for deployment stability.)*

**Key features:** **Multi-Faith Governing Body & Local Branch Hierarchy (`Account.ParentId`) with Aggregate Analytics**, **Branch-Isolated Member/Devotee CRM (`Temple_Mobile_Key__c`) with Cross-Branch Basic Discovery**, **Manual Counter Offerings/Donations, Concurrency-Safe Receipts (`TC-YYYY-XXXXXX`), Visualforce PDF & Expense Approvals**, **Service/Seva Booking Lifecycle, Community Kitchen/Prasadam Sales & Automated Inventory Alerts**.

---

## 2. Objectives

The main goal of **Faith Connect** is to replace disconnected parish/temple registers and paper receipt books with a unified, privacy-preserving Salesforce CRM usable across any religious denomination—giving parent governing boards real-time financial oversight while keeping each local congregation's member and financial records strictly isolated.

- **Faith-Inclusive Congregation Management & Cross-Branch Discovery:** Prevents duplicate member/devotee profiles inside each branch (`Temple_Mobile_Key__c`) while enabling counter staff to recognize visiting congregants across branches (parishes/temples/centres) without exposing prior offerings or service bookings.
- **Streamlined Service/Ceremony Bookings, Offerings & Approvals:** Cuts counter queue time via guided Screen Flow intake, concurrency-safe sequential receipt numbering (`FOR UPDATE`), printable PDF receipts, itemized Expense roll-ups, and automated Expense Approval locking.
- **Audit-Ready Financial & Inventory Governance:** Enforces `Private` sharing, Role separation, Field History Tracking, real-time low-stock alerts/resets, scheduled batch audits, and role-aware dynamic dashboards across any religious network.

---

## 3. Requirement Analysis and Scope

**Business requirements:**
1. Model one parent governing religious organization (e.g., Diocese, Peetham, Trust, or Board) managing multiple regional worship centres/branches across any faith so central leadership views aggregate financial totals only.
2. Isolate operational data (`Contact`, `Donation__c`, `Donation_Receipt__c`, `Expense__c`, `Seva_Booking__c`, `Inventory_Item__c`, `Stock_Transaction__c`) per branch so staff at Branch A (`SRN-BLR`) cannot access Branch B (`SRN-KLD`) transactions.
3. Enforce per-branch mobile uniqueness (`<Branch_Code>-<10DigitMobile>`) while allowing the same mobile across different branches and sharing read-only basic identity during cross-branch search.
4. Support counter payment modes (`Cash`, `UPI`, `Card`, `Bank Transfer`), sequential PDF receipts, itemized Expense approvals (`TC_Expense_Approval`), and canonical inventory accounting (`Purchase`, `Sale`, `Free Distribution`, `Wastage`, `Adjustment`).

**Scope:**
- **In scope:** `Account` (`Peetham` & `Temple` Record Types), `Contact` (`Devotee` Search-First CRM, Utility Bar Screen Flow & CSV deduplicated import), Manual Donations & Visualforce PDF Receipts, Expenses (`Expense_Line_Item__c` Master-Detail + Roll-Ups + Approval Process), Sevas & Capacity Slots (`Dynamic Forms`, `Path`, 1-day-prior Scheduled Reminder Flow), Inventory & Prasadam Sales (`LowStockMonitorBatch` + Alert/Reset Flows), Multi-tier Security (`Roles`, `Permission Sets`, `TC_Temple_Operations_PSG`, Public Groups, Manual Sharing), Custom Report Types, Summary/Matrix/Joined/Cross-Filter Reports, Dynamic Dashboard, and `TempleConnectPublic` directory page.
- **Out of scope:** Live online payment gateway webhooks (`Payment_Transaction__c` retained passively), unauthenticated public Experience Cloud portal login (`devoteePortal` retained passively and unit-tested at 94%), and SMS/WhatsApp external carrier integration.

**Personas and licence plan:**

| Persona | Test User Mapping | User Licence & Profile | Role (`UserRole`) | Permission Set / PSG |
| :--- | :--- | :--- | :--- | :--- |
| **System Administrator** | Org Admin (`23jr1a05b8.91642e2f274a@agentforce.com`) | `Salesforce` (`System Administrator`) | *Admin* | Full org setup & `TC_Validation_Bypass` |
| **Test User A (Peetham Admin)** | `peetham.admin@templeconnect.can98.demo` | `Salesforce` (`Minimum Access - Salesforce`) | `Peetham_Administrator` | `TC_Peetham_Admin` |
| **Test User B (Bengaluru Temple Admin)** | `temple.blr@templeconnect.can98.demo` | `Salesforce Platform` (`Standard Platform User`) | `Temple_Administrator` | `TC_Temple_Admin` + `TC_Temple_SRN_BLR` |
| **Test User C (Kalady Temple Admin)** | `temple.kld@templeconnect.can98.demo` | `Salesforce Platform` (`Standard Platform User`) | `Temple_Administrator` | `TC_Temple_Admin` + `TC_Temple_SRN_KLD` |
| **Temple Operations Staff** | Temple Staff Users | `Salesforce Platform` (`Standard Platform User`) | `Temple_Operations_Staff` | `TC_Temple_Operations_PSG` / `TC_Temple_Accountant` |

**Data model and security model:**
- **Data model:** Standard `Account` (`Peetham` / `Temple`) and `Contact` (`Devotee`) sit at the center, linked via lookups and master-detail (`Expense_Line_Item__c` -> `Expense__c`) to custom donation, receipt, Seva, expense, inventory, and governance metadata objects.
- **Security model:** `Contact` and all custom objects enforce `<sharingModel>Private</sharingModel>` (`Expense_Line_Item__c` uses `ControlledByParent`), `Temple_Administrator` is detached from `Peetham_Administrator` in Role Hierarchy, and `TempleSharingService` syncs Temple Public Groups (`TC_Temple_<Code>`) with Apex `with sharing` + `WITH USER_MODE`.
- `[Insert Screenshot Figure 3-1: Schema Builder ERD showing Account, Contact, and core custom objects]`
- `[Insert Screenshot Figure 3-2: Setup -> Company Information showing Salesforce and Salesforce Platform licences]`

---

## 4. Implementation by Epic

### Epic A: Data Modelling and Relational Database Design (10 marks)
**User stories covered:** `US-01` to `US-02`

- **A.1 Objects and tabs:**
  - *Standard objects extended:* `Account` (`Peetham`, `Temple` Record Types), `Contact` (`Devotee` Record Type).
  - *Custom objects & record names:* `Donation__c` (`DON-{000000}`), `Donation_Receipt__c` (`RCP-{000000}`), `Receipt_Counter__c`, `Expense__c` (`EXP-{000000}`), `Expense_Line_Item__c` (`ELI-{0000}`), `Seva__c`, `Seva_Slot__c`, `Seva_Booking__c`, `Inventory_Item__c`, `Stock_Transaction__c`, `Announcement__c`, `Organization_Temple_Relationship__c`, `Temple_Membership__c`, `Temple_Governance_Setting__mdt` (Custom Metadata).
  - *App tabs (`Temple_Connect`):* `TC_Peetham_Dashboard`, `TC_Temple_Management`, `TC_Analytics_Dashboard`, `TC_Temple_Dashboard`, `TC_Devotee_CRM`, `TC_Seva_Management`, `TC_Donation_Management`, `TC_Expense_Management`, `TC_Inventory_Management`, plus `standard-Account`, `standard-Contact`, `Donation__c`, `Expense__c`, `Seva_Booking__c`, `Inventory_Item__c`, `standard-report`, `standard-Dashboard`.
- **A.2 Fields and data types:**
  - *Auto-Numbers & External IDs:* `Contact.Devotee_Code__c` (`AutoNumber`, External ID), `Contact.Normalized_Mobile__c` (`Text(20)`, External ID), `Contact.Temple_Mobile_Key__c` (`Text(80)`, Unique External ID), `Account.Temple_Code__c` (`External ID`), `Donation_Receipt__c.Receipt_Number__c` (`External ID`, `TC-YYYY-XXXXXX`), `Inventory_Item__c.Item_Code__c` (`External ID`).
  - *Picklists:* `Donation__c.Payment_Mode__c` (`Cash`, `UPI`, `Card`, `Bank Transfer`, `Cheque`, `Online`), `Seva_Booking__c.Slot_Time__c` (`Morning`, `Midday`, `Evening`, `Special`), `Seva_Booking__c.Status__c` (`Requested`, `Confirmed`, `Completed`, `Cancelled`, `Pending`, `No-Show`), `Expense__c.Approval_Status__c` (`Draft`, `Submitted`, `Approved`, `Paid`, `Rejected`), `Stock_Transaction__c.Adjustment_Direction__c` (`Increase`, `Decrease`).
  - *Help text (`<inlineHelpText>`):* Added to `Contact.Temple_Mobile_Key__c`, `Contact.Normalized_Mobile__c`, `Donation__c.Amount__c`, `Inventory_Item__c.Minimum_Stock_Level__c`, `Stock_Transaction__c.Sale_Amount__c`, `Expense__c.Line_Item_Total__c`, `Expense__c.Line_Item_Count__c`, `Seva_Booking__c.Seva__c`, and `Expense_Line_Item__c` fields.
- **A.3 Relationships (one-line justification each):**
  - `Expense_Line_Item__c.Expense__c` *(Master-Detail -> `Expense__c`)*: Tightly binds itemized vendor bill lines to the parent voucher so native Roll-Up Summaries compute exact totals and inherit parent sharing (`ControlledByParent`).
  - `Account.ParentId` *(Lookup -> `Account`)*: Models single-Peetham governance over regional Temples natively without duplicate hierarchy tables.
  - `Contact.AccountId` & `Primary_Temple__c` *(Lookup -> `Account`)*: Isolates devotee PII under `Private` per-temple ownership while preserving cross-temple mobile search.
  - `Donation__c.Temple__c` / `Devotee__c` *(Lookups)*: Associates offerings with a Temple and optional Devotee (allowing anonymous Hundi donations).
  - `Seva_Booking__c.Seva__c` *(Lookup -> `Seva__c` with **Lookup Filter** `Seva__c.Is_Active__c = True`, `isOptional=false`)*: Prevents staff from booking inactive or retired Sevas.
  - `Organization_Temple_Relationship__c` *(Junction: `Organization__c` & `Institution__c` Lookups to `Account`)* & `Temple_Membership__c` *(Junction: `Devotee__c` & `Temple__c`)*: Retains historical institutional affiliations and cross-branch memberships without granting cross-temple PII access.
- **A.4 Formula and roll-up summary fields:**
  - `Inventory_Item__c.Is_Low_Stock__c` *(Formula Checkbox)*: `Current_Stock__c <= Minimum_Stock_Level__c` (`BlankAsZero`) — flags low stock at or below minimum threshold (`<=` edge case).
  - `Seva_Slot__c.Available_Quantity__c` *(Formula Number)*: `MAX(0, Capacity__c - BLANKVALUE(Booked_Quantity__c, 0))` — handles blank booked count safely without negative display.
  - `Expense__c.Line_Item_Total__c` *(Roll-Up Summary `SUM` of `Expense_Line_Item__c.Line_Amount__c`)* & `Expense__c.Line_Item_Count__c` *(Roll-Up `COUNT`)* — verified in Apex (`3,000 + 1,500 = ₹4,500`, count `2`).
- **A.5 Data model diagram:**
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
```
- `[Insert Screenshot Figure A-1: Setup -> Object Manager Expense__c Roll-Up Summary & Expense_Line_Item__c Master-Detail]`
- `[Insert Screenshot Figure A-2: Seva_Booking__c.Seva__c Lookup Filter & Formula Fields on live record]`
- `[Insert Screenshot Figure A-3: Schema Builder ERD export]`

---

### Epic B: Solution Configuration and Data Management (6 marks)
**User stories covered:** `US-03` to `US-04`

- **B.1 Lightning app set up in App Manager:** `Temple_Connect` (`Temple_Connect.app-meta.xml`) exposes custom LWC tabs (`TC_Peetham_Dashboard`, `TC_Temple_Management`, `TC_Analytics_Dashboard`, `TC_Temple_Dashboard`, `TC_Devotee_CRM`, `TC_Seva_Management`, `TC_Donation_Management`, `TC_Expense_Management`, `TC_Inventory_Management`) and standard/custom object tabs. Includes Utility Bar `Temple_Connect_UtilityBar` (`flexipage:recentItems` for recent Bookings/Donations/Expenses + `flowruntime:interview` launching `TC_Devotee_Counter_Registration_Screen`). Access is assigned via Permission Sets (`TC_Peetham_Admin`, `TC_Peetham_Finance_Admin`, `TC_Temple_Admin`, `TC_Temple_Accountant`, `TC_Seva_Coordinator`, `TC_Inventory_Manager`, `TC_Temple_Staff_Volunteer`) across `Minimum Access - Salesforce`, `Standard Platform User`, and `System Administrator` profiles.
- **B.2 Record types and page layouts:** `Account` uses `Peetham` (`Account-Peetham Layout`) and `Temple` (`Account-Temple Layout`); `Contact` uses `Devotee` (`Contact-Devotee Layout` exposing read-only `Normalized_Mobile__c` & `Temple_Mobile_Key__c`). All custom objects use tailored single-record layouts in `force-app/main/default/layouts/`.
- **B.3 Lightning pages, Dynamic Forms and Path:**
  - `Temple_Account_Record_Page` and `Devotee_Contact_Record_Page` (`force-app/main/default/flexipages/`).
  - `Seva_Booking_Record_Page` *(Dynamic Forms + Path, wired via `<actionOverrides>` in `Temple_Connect`)* renders `runtime_sales_pathassistant:pathAssistant` (`Seva_Booking_Status_Path` across `Requested -> Confirmed -> Completed`) and `flexipage:fieldSection` Dynamic Form fields with a `<visibilityRule>` hiding `Assigned_Priest_Name__c` when `Status__c == 'Cancelled'`.
- **B.4 Business-process setup:** Counter intake routes from Utility Bar (`TC_Devotee_Counter_Registration_Screen`) or Search-First `devoteeManagement` (passing `c__templeId` & `c__devoteeId` page state into `donationManagement` and `sevaManagement`), while `TC_Temple_<TempleCode>` Public Groups route record visibility and Task reviews (`High-Value Donation`, `Expense Approval`, `Low Stock Alert`) to Temple owners/accountants.
- **B.5 Data loading:** Seeded via Apex scripts and `DevoteeService.importDevoteesCsv` (`ImportSummary` tracks `totalProcessed`, `createdContacts`, `linkedExistingContacts`, `failedRows`, `errorMessages`) with upsert/deduplication key **`Temple_Mobile_Key__c` (`<Temple_Code>-<Normalized_Mobile>`)** and `Normalized_Mobile__c`. Seeded `1` Peetham (`Sri Sringeri Sharada Peetham`), `6` Temples (`SRN-BLR`, `SRN-KLD`, `SRN-HYD`, `SRN-SRS`, `SRN-CHN`, `SRN-VNS`), `16` Devotees, `14` Sevas, `9` Donations/Receipts, `6` Expenses, and `5` Inventory Items. On a duplicate-run test (`DevoteeServiceTest.testBulkCsvImportAndGuards` submitting valid rows + duplicate existing mobile + invalid blank-mobile row), valid new rows load (`createdContacts`), existing mobile links without creating duplicates (`linkedExistingContacts`), invalid rows increment `failedRows`, and a repeat run produces **0 duplicates**.
- **B.6 Duplicate rules and matching rules, and the Storage Usage page:** `Contact.matchingRule-meta.xml` (`Devotee_Matching_Rule` matching `AccountId + Email`) and `Contact.Devotee_Duplicate_Rule.duplicateRule-meta.xml` (`Allow + Alert`). `DevoteeService` passes `Database.DMLOptions.DuplicateRuleHeader.allowSave = true` so legitimate cross-temple duplicates save while `Temple_Mobile_Key__c` enforces strict same-temple uniqueness.
- `[Insert Screenshot Figure B-1: App Manager -> Temple Connect, Utility Bar & Seva_Booking_Record_Page Dynamic Forms + Path]`
- `[Insert Screenshot Figure B-2: Duplicate/Matching Rule, CSV Import result & Setup -> Storage Usage page]`

---

### Epic C: Multi-tier Security Model (8 marks)
**User stories covered:** `US-05` to `US-06`

- **C.1 User management:** `System Administrator` (`Salesforce` licence), `Test User A` (`peetham.admin@templeconnect.can98.demo`, `Minimum Access - Salesforce`, role `Peetham_Administrator`), `Test User B` (`temple.blr@templeconnect.can98.demo`, `Standard Platform User` / `Salesforce Platform`, role `Temple_Administrator`), `Test User C` (`temple.kld@templeconnect.can98.demo`, `Standard Platform User` / `Salesforce Platform`, role `Temple_Administrator`), and Staff (`Temple_Operations_Staff`).
- **C.2 Profiles, permission sets and permission set groups (Access Matrix):**

| Permission Set / PSG | Target Persona | Object / Class Access | Restricted From |
| :--- | :--- | :--- | :--- |
| `TC_Peetham_Admin` | Peetham Admin | `Account` (R/C/E/ViewAll), `Announcement__c`, `AnalyticsController`, `TempleService`, `TC_Manage_Temples` | Zero `Contact`, `Donation__c`, `Donation_Receipt__c`, `Expense__c`, `Seva_Booking__c` access; blocked from employee provisioning |
| `TC_Peetham_Finance_Admin` | Peetham Finance Admin | `Account` (R/ViewAll), `AnalyticsController`, `TC_View_Consolidated_Reports` | Zero devotee PII or receipt-level rows |
| `TC_Temple_Admin` | Temple A / B Admin | Scoped R/C/E (`ViewAll=false`, `ModifyAll=false`) across Temple objects + `assignEmployeeToTemple` | No `TC_Manage_Temples`; cannot access sibling temples |
| `TC_Temple_Operations_PSG` *(PSG)* | Operations Staff | Bundles `TC_Seva_Coordinator`, `TC_Inventory_Manager`, `TC_Event_Coordinator`, `TC_Temple_Staff_Volunteer` | Cannot manage Temples or cross-temple finances |
| `TC_Temple_Accountant` | Temple Accountant | Donations, Receipts, PDF receipts, Expenses (`TC_Manage_Financials`) | No Seva admin or Temple creation |
| `TC_Validation_Bypass` | Migration Admin | Grants `TC_Bypass_Validation` Custom Permission | Never assigned to counter/staff users |
| `TC_Public_Directory_Guest` | Public Guest Profile | `TempleConnectPublic` VF page + `TempleConnectPublicController` | Zero CRM object access |

- **C.3 Field-level security:** Under `Minimum Access - Salesforce`, `TC_Peetham_Admin` grants FLS only on `Account.ParentId`, `Account.BillingAddress`, and Temple/Peetham metadata—all `Contact` PII (`MobilePhone`, `Gotra__c`, `Nakshatra__c`), `Donation__c.Amount__c`, `Donation_Receipt__c`, and `Expense__c` fields are hidden from Peetham Admin and Public Guest.
- **C.4 Org-wide defaults and role hierarchy:** `Contact` and all custom operational objects use `<sharingModel>Private</sharingModel>` (`Expense_Line_Item__c` is `ControlledByParent`). `Temple_Administrator` has no `<parentRole>`, severing Role Hierarchy visibility upward into `Peetham_Administrator` (`TempleSharingTest` verifies `Peetham Admin` sees 0 `SRN-BLR`/`SRN-KLD` Contacts/Donations).
- **C.5 Sharing rules, teams, manual sharing and advanced sharing:** `Announcement__c.sharingRules-meta.xml` (`Share_Published_Organization_Announcements`) shares published notices across internal users; `TempleSharingService.cls` creates per-temple Public Groups (`TC_Temple_<Code>`), `AccountShare` (`ContactAccessLevel='None'`), `ContactShare` (`Edit`), and manual `__Share` rows (`Donation__Share`, `Expense__Share`, `Seva_Booking__Share`, `Inventory_Item__Share`, `Stock_Transaction__Share`), revoking old shares on Temple transfer.
- **C.6 Field history tracking:** Enabled (`<enableHistory>true</enableHistory>`) on `Donation__c` (`Amount__c`, `Status__c`, `Payment_Mode__c`), `Expense__c` (`Amount__c`, `Approval_Status__c`, `Expense_Category__c`, `Temple__c`), `Seva_Booking__c` (`Status__c`, `Seva__c`, `Slot_Time__c`), `Inventory_Item__c`, `Stock_Transaction__c` (`Adjustment_Direction__c`, `Sale_Amount__c`), and `Donation_Receipt__c`.
- **C.7 Security proof:** `TempleSharingTest` and `UserRecordAccess` confirm `Peetham Admin` has `HasReadAccess = false` on all Contacts/Donations and receives `AuraHandledException` if calling `assignEmployeeToTemple`; `temple.blr` has `HasReadAccess = true` on `SRN-BLR` and `false` on `SRN-KLD` and is blocked if attempting cross-temple donation entry.
- `[Insert Screenshot Figure C-1: Setup -> Users, Role Hierarchy & TC_Temple_Operations_PSG Permission Set Group]`
- `[Insert Screenshot Figure C-2: Login As Test User A (Peetham Admin insufficient privileges / hidden fields) & Test User B vs C isolation]`

---

### Epic D: Business Logic Automation, Declarative (12 marks)
**User stories covered:** `US-07` to `US-09`

- **D.1 Validation rules (9 rules with `$Permission.TC_Bypass_Validation`):** Every rule begins with `NOT($Permission.TC_Bypass_Validation) && (...)` backed by Custom Permission `TC_Bypass_Validation` (`TC_Validation_Bypass`):
  1. `Account.Temple_Requires_Code`: `RecordType.DeveloperName = 'Temple' && ISBLANK(Temple_Code__c)` -> *"Temple Code is required for Temple records."*
  2. `Account.Temple_Requires_Parent_Peetham`: `RecordType.DeveloperName = 'Temple' && ISBLANK(ParentId) && TEXT(Relationship_Type__c) != 'Independent'` -> *"An Institution must be associated with a Managing Organization unless marked Independent."*
  3. `Contact.Opt_In_Requires_Master_Consent`: `(Email_Opt_In__c || SMS_WhatsApp_Opt_In__c) && NOT(Communication_Consent__c)` -> *"Master Communication Consent must be checked before enabling Email or SMS/WhatsApp opt-in."*
  4. `Donation__c.Donation_Positive_Amount`: `Amount__c <= 0` -> *"Donation Amount must be greater than zero."*
  5. `Donation__c.Donor_Required_Unless_Anonymous`: `NOT(Is_Anonymous__c) && ISBLANK(Devotee__c)` -> *"Select a Devotee or mark the donation as Anonymous / Hundi."*
  6. `Donation_Receipt__c.Void_Requires_Reason`: `ISPICKVAL(Status__c, 'Voided') && ISBLANK(Void_Reason__c)` -> *"Provide a Void Reason when voiding a donation receipt."*
  7. `Expense__c.Expense_Positive_Amount`: `Amount__c <= 0` -> *"Expense Amount must be greater than zero."*
  8. `Stock_Transaction__c.Positive_Quantity`: `Quantity__c <= 0` -> *"Transaction Quantity must be greater than zero."*
  9. `Temple_Event__c.End_After_Start`: `End_DateTime__c < Start_DateTime__c` -> *"Event End Date & Time must be on or after Start Date & Time."*
- **D.2 Record-triggered flows (all `RecordAfterSave` + `<faultConnector>` -> `Log_Flow_Fault`):**
  *Why After-Save:* All automated flows create or update related `Task` records using `$Record.Id` (`WhatId`), which requires post-save record IDs and cross-object DML unavailable in Before-Save flows.
  1. `TC_High_Value_Donation_Audit_Task` (`Donation__c`, `CreateAndUpdate`): Entry `Amount__c > 0 AND Status__c = 'Recorded' AND High_Value_Audit_Task_Created__c = false`; Decision compares `$Record.Amount__c >= $CustomMetadata.Temple_Governance_Setting__mdt.Default.High_Value_Donation_Threshold__c` (₹25,000 default); creates High-Priority Audit `Task` & sets flag `true`; `<faultConnector>` on both DML nodes -> `Log_Flow_Fault`.
  2. `TC_Expense_Approval_Review_Task` (`Expense__c`, `CreateAndUpdate`): Entry `Approval_Status__c = 'Submitted'` (`doesRequireRecordChangedToMeetCriteria=true`); creates Finance review `Task`; `<faultConnector>` -> `Log_Flow_Fault`.
  3. `TC_Inventory_Low_Stock_Task_Alert` (`Inventory_Item__c`, `Update`): Entry `Is_Low_Stock__c = true AND Is_Active__c = true AND Low_Stock_Alert_Open__c = false`; creates replenishment `Task` & sets flag `true`; `<faultConnector>` -> `Log_Flow_Fault`.
  4. `TC_Inventory_Low_Stock_Reset` (`Inventory_Item__c`, `Update`): Entry `Is_Low_Stock__c = false AND Low_Stock_Alert_Open__c = true`; closes open replenishment `Task`s (`Completed`) & clears flag; `<faultConnector>` -> `Log_Flow_Fault`.
- **D.3 Screen flow (`TC_Devotee_Counter_Registration_Screen`):** Hosted inside `Temple_Connect_UtilityBar`. Features `Devotee_Intake_Screen` (dynamic `Temple_Choices` dropdown, Regex mobile/email `<validationRule>`, conditional `Email_Opt_In_Input` & `SMS_Opt_In_Input` hidden until `Communication_Consent_Input = true`), `Create_Devotee_Contact` (`Walk-In`), `Confirmation_Screen`, and `<faultConnector>` routing to `Friendly_Error_Screen` showing `{!$Flow.FaultMessage}`.
- **D.4 Scheduled flows / scheduled paths (`TC_Seva_Booking_Daily_Reminder`):** Record-Triggered Flow (`RecordAfterSave`, `CreateAndUpdate`) on `Seva_Booking__c` (`Status__c = 'Confirmed' AND Booking_Date__c != null`) using `<scheduledPaths>` `Send_One_Day_Prior_Reminder` (`offsetNumber = -1`, `offsetUnit = Days`, `recordField = Booking_Date__c`) to create `Upcoming Seva Reminder (Tomorrow)` Tasks with `<faultConnector>` -> `Log_Seva_Reminder_Fault`.
- **D.5 Approval process (`Expense__c.TC_Expense_Approval`):** Entry criteria `Expense__c.Amount__c >= 1` (`allowRecall=true`, `finalApprovalRecordLock=true`); Initial submission runs Workflow Field Update `Set_Expense_Submitted` (`Submitted`) and locks record; Ad-hoc approver step approves (`Set_Expense_Approved` -> `Approved`, locked) or rejects (`Set_Expense_Rejected` -> `Rejected`, unlocked); recall triggers `Set_Expense_Draft` (`Draft`).
- **D.6 Bulk test (200-record insert & update):** Tested via `BulkAndPlatformTests` (`testBulk200DevoteeContactsAndGovernorLimits`, `testBulk200DonationsAndTempleCodeCascade`) and `measure_200_update.apex`: updating **200** `Contact` records completed in **`3` SOQL queries (`3/100`), `1` DML statement (`1/150`), and `805 ms` CPU**, while inserting **200** `Contact` records used **`3` SOQL, `1` DML, and `1,052 ms` CPU**.
- `[Insert Screenshot Figure D-1: Validation Rule w/ Bypass & Expense Approval Process TC_Expense_Approval]`
- `[Insert Screenshot Figure D-2: Screen Flow TC_Devotee_Counter_Registration_Screen & Scheduled Path TC_Seva_Booking_Daily_Reminder w/ Fault Connectors]`
- `[Insert Screenshot Figure D-3: 200-record Bulk Update Execution & Limits proof]`

---

### Epic E: Apex Programming and Platform Fundamentals (12 marks)
**User stories covered:** `US-10`

- **E.1 Object-oriented design:**
  - *Interface:* `ITempleNotifier` (`getChannelName()`, `sendSingle(...)`, `sendBatch(...)`).
  - *Abstract class:* `BaseTempleNotifier` implements payload normalization (`formatMessage()`), single-to-batch delegation, and declares `protected abstract Integer dispatch(List<NotificationEntry> entries)`.
  - *Subclasses:* `TaskTempleNotifier` inserts Task alerts (`Database.insert(..., false)`); `EmailTempleNotifier` sends `Messaging.SingleEmailMessage` notifications safely.
- **E.2 Custom metadata types and settings:** `Temple_Governance_Setting__mdt` (`Default` record) externalizes `High_Value_Donation_Threshold__c` (`25000`), `Low_Stock_Batch_Size__c` (`200`), and `Triggers_Enabled__c` (`true`), read by `TempleTriggerConfig.cls` and `TC_High_Value_Donation_Audit_Task` Flow with zero hardcoded magic numbers.
- **E.3 Trigger and handler:** `AccountTrigger`, `ContactTrigger`, `DonationTrigger`, and `StockTransactionTrigger` delegate in 1 line (`new <Handler>().run();`) to handlers extending `TriggerHandlerBase` (`without sharing` so system cascades run cleanly). `TriggerHandlerBase` enforces `TempleTriggerConfig.areTriggersEnabled()` (on/off switch), per-handler `bypass()`, and a re-entrancy recursion guard (`activeExecutionKeys`), while `StockTransactionTriggerHandler` shows user-friendly `tx.addError('Insufficient stock...')` on negative stock attempts.
- **E.4 SOQL (relationship, aggregate, bind variables):**
  - *Relationship queries:* `TempleService.getAccessibleTemples()` queries `Parent.Name, Primary_Admin__r.Name`; `DevoteePortalController.getDevoteePortalHistory()` queries `Temple__r.Name, Seva__r.Name`; `TempleConnectPublicController` filters `Inventory_Item__r.Temple__c IN :templeIds`.
  - *Aggregate queries & bind variables:* `AnalyticsController.SummaryAggregator` runs `SELECT Temple__c templeId, SUM(Amount__c) totalAmount, COUNT(Id) rowCount FROM Donation__c WHERE Temple__c IN :templeIds AND Donation_Date__c >= :startDate GROUP BY Temple__c`.
- **E.5 Asynchronous Apex:** `LowStockMonitorBatch` (`Database.Batchable<SObject>, Database.Stateful, Schedulable`) queries active items where `Is_Low_Stock__c = true AND Low_Stock_Alert_Open__c = false`, reads configured batch size (`200`), invokes `ITempleNotifier notifier = new TaskTempleNotifier()`, and updates `Low_Stock_Alert_Open__c = true`.
- **E.6 Governor limits:** Multi-tenant limits (`100` synchronous SOQL / `200` async SOQL; `150` DML; `10,000 ms` sync CPU / `60,000 ms` async CPU) are respected using map-based lookups, `FOR UPDATE` counter locking (`Receipt_Counter__c`), Setup/Non-Setup transaction splitting (`assignEmployeeToTemple` vs `syncAndVerifyTempleAccess`), and `LowStockMonitorBatch` chunking (`batchSize = 200` from `Temple_Governance_Setting__mdt`).

Key code (15 lines — `TriggerHandlerBase.run()` recursion guard & metadata on/off switch):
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
- **E.7 UML class diagram:**
```mermaid
classDiagram
    class ITempleNotifier { <<interface>> }
    class BaseTempleNotifier { <<abstract>> }
    class TaskTempleNotifier
    class EmailTempleNotifier
    class TriggerHandlerBase { <<abstract>> }
    class AccountTriggerHandler
    class ContactTriggerHandler
    class DonationTriggerHandler
    class StockTransactionTriggerHandler
    class TempleTriggerConfig
    class LowStockMonitorBatch

    ITempleNotifier <|.. BaseTempleNotifier
    BaseTempleNotifier <|-- TaskTempleNotifier
    BaseTempleNotifier <|-- EmailTempleNotifier
    TriggerHandlerBase <|-- AccountTriggerHandler
    TriggerHandlerBase <|-- ContactTriggerHandler
    TriggerHandlerBase <|-- DonationTriggerHandler
    TriggerHandlerBase <|-- StockTransactionTriggerHandler
    TriggerHandlerBase ..> TempleTriggerConfig
    LowStockMonitorBatch ..> TempleTriggerConfig
    LowStockMonitorBatch ..> TaskTempleNotifier
```
- `[Insert Screenshot Figure E-1: Custom Metadata Temple_Governance_Setting__mdt, OOP Classes, Trigger Handlers & LowStockMonitorBatch]`

---

### Epic F: Testing and Analytical Problem Solving (6 marks)
**User stories covered:** `US-11`

- **F.1 Test data factory and test classes:** `TempleTestDataFactory.cls` provides standardized builders (`createPeetham`, `createTemple`, `createDevotee`, `createDevotees(200)`, `createSeva`, `createInventoryItem`, `createExpense`, `createDonations`, `createTestUserWithPermissionSets`). `BulkAndPlatformTests`, `TempleSharingTest`, `DevoteeServiceTest`, `TempleServiceTest`, `FinanceServiceTest`, `TempleOperationsTest`, and `TempleConnectPublicControllerTest` verify positive paths, negative validation/permission errors (`try/catch`), `200`-record bulk governor bounds (`System.assert(queriesAfterBulkInsert < 25)`), Approval submission/approve/reject (`System.assertEquals('Approved', ...)`), Batch execution, and `System.runAs` persona boundaries.
- **F.2 Test results and code coverage (`Test Run Id: 707gL00001i82q9QAA`):**
  - **Overall Result:** **21 / 21 Passed (`100%` Pass Rate, `0` Failed, `0` Skipped, `75,344 ms`)**
  - **Org-Wide Coverage:** **`87%`** *(Lowest class: `DonationService` & `SiteRegisterController` at **`81%`**; all 36 classes & triggers are `>= 81%`)*: `AccountTrigger` `100%`, `ContactTrigger` `100%`, `DonationTrigger` `100%`, `StockTransactionTrigger` `100%`, `AccountTriggerHandler` `100%`, `DonationTriggerHandler` `100%`, `VisitorStatService` `100%`, `TempleConnectPublicController` `99%`, `LowStockMonitorBatch` `97%`, `TaskTempleNotifier` `95%`, `DevoteePortalController` `94%`, `StockTransactionTriggerHandler` `94%`, `ContactTriggerHandler` `92%`, `BaseTempleNotifier` `91%`, `EventService` `91%`, `ExpenseService` `91%`, `AnnouncementService` `91%`, `DevoteeService` `90%`, `InventoryService` `89%`, `SevaService` `87%`, `AnalyticsController` `87%`, `TempleMembershipTriggerHandler` `86%`, `TriggerHandlerBase` `86%`, `TempleTriggerConfig` `86%`, `EmailTempleNotifier` `85%`, `TempleService` `84%`, `TempleSharingService` `83%`, `DonationReceiptPDFController` `83%`, `DonationService` `81%`.
- **F.3 Debug logs and flow debug:** Captured Debug Log telemetry (`68.0 APEX_CODE,DEBUG;APEX_PROFILING,INFO`) showing `BULK_200_METRICS|ROWS=200|SOQL=3|DML=1|CPU_MS=1052` (insert) and `BULK_200_UPDATE|ROWS=200|SOQL=3|DML=1|CPU_MS=805` (update), plus Flow Debug runs for `TC_Devotee_Counter_Registration_Screen` and `TC_High_Value_Donation_Audit_Task`.
- **F.4 Root-cause analysis for each defect:**

| Defect | Symptom & How Found | Order-of-Execution Step | Root Cause | Fix & Prevention |
| :--- | :--- | :--- | :--- | :--- |
| **1. Peetham Admin `Temple_Code__c` Cascade Blocked** | `DevoteeServiceTest` failed (`Expected TPL-DA-NEW-..., Actual TPL-DA-...`) | **Step 7 (`After Update` Trigger on Account)** | `AccountTriggerHandler` initially used `with sharing`; `Peetham Admin` had 0 Contact shares, returning empty SOQL | Set Trigger Handlers to `without sharing`; keep UI controllers `with sharing`; covered in `DevoteeServiceTest` |
| **2. Cross-Temple Duplicate Rule Blocking** | Inserting existing mobile in Temple B failed in `DevoteeServiceTest` | **Step 6 (Duplicate Rules)** before Save | Salesforce Standard `DuplicateRule` blocked identical Email/Phone across distinct Accounts | Passed `DuplicateRuleHeader.allowSave = true` in `DevoteeService` so unique `Temple_Mobile_Key__c` governs per-temple uniqueness |
| **3. `MIXED_DML_OPERATION` on Staff Provisioning** | Synchronous setup + share assignment threw DML error | **Steps 7/20 (DML & Transaction Commit)** | Setup objects (`GroupMember`, `PermissionSetAssignment`) mixed with Non-Setup (`ContactShare`) | Split `assignEmployeeToTemple` (Setup) & `syncAndVerifyTempleAccess` (Non-Setup) in `templeManagement.js` |
| **4. Minimum Access Peetham Admin FLS Error** | Live `Login As` test hit permission errors on `TC_Temple_Management` | **UI Wire / `WITH USER_MODE` Execution** | Missing `Account.ParentId`, `BillingAddress` FLS and `DonationService` access on `TC_Peetham_Admin` | Added explicit FLS + class access to `TC_Peetham_Admin`; verified via `TempleSharingTest` |

- `[Insert Screenshot Figure F-1: Apex Test Execution showing 21/21 Passed and 87% Org-Wide Coverage]`
- `[Insert Screenshot Figure F-2: Debug Log Inspector showing SOQL=3, DML=1 across 200 records & Flow Debug]`

---

### Epic G: Web UI, Lightning Web Components and MVC (6 marks)
**User stories covered:** `US-12`

- **G.1 Component overview and Lightning pages:** All custom tabs in `Temple_Connect` host dedicated SLDS LWCs (`peethamDashboard` on `TC_Peetham_Dashboard`, `templeManagement` on `TC_Temple_Management`, `reportDashboard` on `TC_Analytics_Dashboard`, `templeDashboard` on `TC_Temple_Dashboard`, `devoteeManagement` on `TC_Devotee_CRM`, `sevaManagement` on `TC_Seva_Management`, `donationManagement` on `TC_Donation_Management`, `expenseManagement` on `TC_Expense_Management`, `inventoryManagement` on `TC_Inventory_Management`).
- **G.2 JavaScript, HTML template and CSS:** Uses `@wire` adapters across components (`@wire(getCurrentUserContext)`, `@wire(getAccessibleTemples)`), `@api recordId` in `devoteeManagement` & `templeDashboard` for record-context embedding, `NavigationMixin` deep linking, and SLDS layout grids with custom CSS (`peethamDashboard.css`, `templeDashboard.css`, `templeManagement.css`, `devoteeManagement.css`).
- **G.3 Loading, empty and error states:** `sevaManagement`, `inventoryManagement`, `reportDashboard`, `templeManagement`, and `devoteeManagement` track `isLoading` `<lightning-spinner>` overlays, `errorMessage` SLDS error alert banners (`slds-alert_error`), and conditional empty-state `<template if:false={has...}>` notices.
- **G.4 Action with toast and data refresh:** `templeManagement.js` captures wire handles (`wiredPeethamsResult`, `wiredTemplesResult`), invokes `@AuraEnabled` Apex (`createTempleWithClassification`, `updateTempleDetails`, `assignEmployeeToTemple`, `syncAndVerifyTempleAccess`), calls `await refreshApex(this.wiredTemplesResult)`, and dispatches `ShowToastEvent`.
- **G.5 MVC mapping and data flow:**
  - *Model:* Standard/Custom SObjects (`Account`, `Contact`, `Donation__c`, `Donation_Receipt__c`, `Expense__c`, `Expense_Line_Item__c`, `Seva_Booking__c`, `Inventory_Item__c`, `Stock_Transaction__c`).
  - *View:* LWC `.html` + `.css` SLDS UI and `DonationReceiptPDF.page` / `TempleConnectPublic.page`.
  - *Controller (Client + Server):* LWC `.js` controllers calling `@AuraEnabled` `with sharing` Apex Services (`TempleService`, `DevoteeService`, `DonationService`, `ExpenseService`, `SevaService`, `InventoryService`, `AnalyticsController`, `AnnouncementService`).
- `[Insert Screenshot Figure G-1: LWC Devotee CRM Counter Search, Loading Spinner & Error/Empty State]`
- `[Insert Screenshot Figure G-2: Donations & Visualforce PDF Receipt / Temple Management Refresh Toast]`

---

### Epic H: Custom Reporting and Analytics (5 marks)
**User stories covered:** `US-13`

- **H.1 Custom report types and reports (with business questions answered):**
  1. `Temples_with_Donations` & `Temples_with_Expenses` *(Custom Report Types)*: Join `Account` (Temple) with `Donations__r` and `Expenses__r` for cross-object financial audits.
  2. `Donations_Summary_by_Temple` *(Summary)*: *"How much donation revenue is each Temple raising?"*
  3. `Donations_Matrix_by_Temple_and_Mode` *(Matrix)*: *"How do donations distribute across Temples (rows) vs Payment Modes (`Cash`, `UPI`, `Bank Transfer`) (columns)?"*
  4. `Temple_Finance_Joined` *(Joined `MultiBlock`)*: *"Side-by-side by Temple, what are total Donations (`Temples_with_Donations__c`) vs Expenses (`Temples_with_Expenses__c`)?"*
  5. `Devotees_by_Temple`, `Expenses_Summary_by_Temple`, `Seva_Bookings_by_Temple`, `Inventory_Status_by_Temple`: Operational branch-by-branch breakdown questions.
- **H.2 Bucket fields, cross filters, summary formulas, folder sharing and subscription:**
  - *Bucket Field (`Donations_Matrix_by_Temple_and_Mode`):* `Donation Tier` buckets `Amount__c` into `Micro Offering (<= ₹1,000)`, `Standard Offering`, and `High Value (Audit Tier >= ₹25,000)`.
  - *Summary Formula (`Donations_Matrix_by_Temple_and_Mode`):* `Average Donation (INR)` = `Donation__c.Amount__c:SUM / RowCount`.
  - *Cross Filter (`Temples_with_High_Value_Donations`):* `AccountList` with `<crossFilters>` `WITH Donation__c` where `Amount__c >= 25000`.
  - *Folder Sharing & Subscription:* `Temple_Connect_Reports` folder configured as Public (`ReadWrite`); weekly Monday 08:00 AM Report Subscription configured in Setup UI for Peetham Finance Admin.
- **H.3 Dashboard (`Temple_Connect_Executive_Dashboard`) & chart choices:**
  - *Donations by Temple (Horizontal Bar):* Accommodates long Temple names horizontally for clear comparison.
  - *Donations by Temple & Mode (Stacked Horizontal Bar in Matrix):* Compares total revenue AND Payment Mode mix per Temple simultaneously.
  - *Expenses by Temple (Horizontal Bar):* Visual parity with Donations Bar for rapid Trustee review.
  - *Seva Bookings by Temple (Vertical Column):* Compares discrete Seva counts cleanly across temples.
  - *Inventory Status by Temple (Dashboard Table):* Preserves exact SKU quantities with Red/Amber/Green conditional highlighting for immediate reorder action.
- **H.4 Dynamic dashboard:** Uses `<dashboardType>LoggedInUser</dashboardType>` so Peetham Admin vs Bengaluru Temple Admin vs Kalady Temple Admin each view metrics scoped strictly to their sharing boundary.
- `[Insert Screenshot Figure H-1: Matrix, Joined, Cross-Filter Reports & Subscription Setup]`
- `[Insert Screenshot Figure H-2: Dynamic Dashboard viewed by Test User A vs Test User B]`

---

### Epic I: Documentation, Presentation and Communication (5 marks)
**User stories covered:** `US-14`

- **I.1 Solution design document:** [TempleConnect_Project_Documentation.md](TempleConnect_Project_Documentation.md) contains the full ERD, Security Matrix, Validation/Flow/Approval Inventory, Flow-vs-Apex rationale, UML Class Diagram, Test/UAT Suites, and Object/Field Dictionary.
- **I.2 Git repository, README & second-org test run:** Hosted publicly at `https://github.com/Sairaviteja6/temple-connect-salesforce-` with [README.md](../README.md) CLI deployment instructions. `[Insert Screenshot: GitHub repo + Clean Second-Org Deploy & 21/21 Apex Test Run]`
- **I.3 Demo video & nine-step timestamps:** `[Add Unlisted Demo Video Link — confirm 5–10 min vs 15–20 min duration with trainer]`
  1. `00:00` **Introduction:** Problem statement & Single-Peetham multi-temple privacy goal
  2. `01:00` **App Overview:** `Temple_Connect` navigation, 6 Temples & `Utility Bar`
  3. `02:15` **User Interface:** Search-First `devoteeManagement`, Utility Bar Screen Flow, `donationManagement` + PDF, `sevaManagement` Path/Dynamic Forms, `inventoryManagement`
  4. `05:00` **Automation:** Validation Rules (`TC_Bypass_Validation`), `TC_Expense_Approval`, `TC_Seva_Booking_Daily_Reminder`, Fault-handled Flows, `LowStockMonitorBatch`
  5. `07:00` **Reports & Dashboards:** Custom Report Types, Matrix (Buckets/Formula), Joined, Cross-Filter & Logged-In-User Dynamic Dashboard
  6. `08:30` **Security:** Live `Login As` (`Peetham Admin` vs `SRN-BLR` Admin vs `SRN-KLD` Admin + Temple Admin `Provision Employee`)
  7. `10:00` **Debugging:** Debug Log inspector (`SOQL=3, DML=1` on 200 rows) & Order-of-Execution root-cause fix walkthrough
  8. `11:00` **Highlights:** Aggregate-only Peetham Surplus & zero double-counting Prasadam accounting
  9. `11:45` **Conclusion:** Summary of `21/21` passing tests (`87%` coverage) and next steps
- **I.4 Technical questions (concise answers):**
  - *Multi-tenancy and governor limits:* Trigger handlers use map-based `SOQL`, `FOR UPDATE` locking on `Receipt_Counter__c`, Setup/Non-Setup transaction splitting, and `LowStockMonitorBatch` (`batchSize=200`), keeping 200-row bulk DML at `3` SOQL queries and `1` DML statement.
  - *Key relationship choice:* Chose native `Account.ParentId` (`Peetham -> Temple`), `Contact.AccountId` (`Private` OWD), and `Expense_Line_Item__c -> Expense__c` (`Master-Detail`) so branch isolation and itemized expense roll-ups work natively without brittle junction sharing.
  - *Flow over Apex:* Chose Flows for declarative notifications/reminders (`TC_Expense_Approval_Review_Task`, `TC_Seva_Booking_Daily_Reminder`, `TC_Inventory_Low_Stock_Task_Alert`/`Reset`, `TC_Devotee_Counter_Registration_Screen`) and Apex for concurrency-safe `FOR UPDATE` counters, composite mobile key dedupe, `ITempleNotifier` batching, and aggregate-only analytics.
  - *Security layers:* Combined detached Role Hierarchy (`Temple_Administrator` has no parent role), `Private` OWD, `Minimum Access - Salesforce` FLS restrictions, `TC_Temple_Operations_PSG`, and synchronous Public Group `__Share` provisioning.
  - *One bug fixed:* When Peetham Admin updated `Temple_Code__c`, `AccountTriggerHandler` (`with sharing`) couldn't see private child `Contact`s to recalculate `Temple_Mobile_Key__c`; changing trigger handlers to `without sharing` (while keeping UI controllers `with sharing`) fixed Step 7 cascading cleanly.

---

## 5. Testing

**Testing approach:** Verified validation rules, flows, approvals, triggers, batch jobs, reports, and security isolation via `21` automated Apex tests (`System.runAs` across `System Administrator`, `Peetham Admin`, `Peetham Finance Admin`, `Bengaluru Temple Admin`, `Kalady Temple Admin`, and `Temple Staff`), 200-record anonymous governor checks, and live UI UAT inside `temple-dev`.

### Technical Test Cases (`T-01` – `T-10`)

| Test Case ID | Feature & Scenario | Expected Result | Outcome |
| :--- | :--- | :--- | :--- |
| **T-01** | Record creation & validation (`Account` missing `Temple_Code__c`, negative `Expense__c`, with/without `TC_Validation_Bypass`) | Blocked by Validation Rule unless user holds `TC_Bypass_Validation` | Pass |
| **T-02** | Per-temple mobile key isolation (register `9845012345` in `SRN-BLR` & `SRN-KLD`; duplicate in `SRN-BLR`) | Two separate Contacts (`SRN-BLR-9845012345`, `SRN-KLD-9845012345`); same-temple duplicate blocked | Pass |
| **T-03** | Cross-temple basic discovery (`SRN-BLR` searches Kalady mobile `9447112233`) | Basic profile returned; `0` Kalady donations/sevas shown; **Register in This Temple** creates local profile | Pass |
| **T-04** | Manual Donation `>= ₹25,000` & Audit Task Flow (`TC_High_Value_Donation_Audit_Task`) | Sequential `TC-YYYY-XXXXXX` receipt + PDF generated; High-Priority Audit `Task` created once | Pass |
| **T-05** | Receipt Void validation (`Void_Requires_Reason`) | Voiding without reason blocked; voiding with reason updates receipt & cancels donation | Pass |
| **T-06** | Master-Detail Roll-Up (`Expense_Line_Item__c`) & Approval Process (`TC_Expense_Approval`) | Line items roll up (`₹4,500`, count `2`); Submit sets `Submitted` & locks (`Pending`) -> `Approved` / `Rejected` | Pass |
| **T-07** | Inventory Trigger (`StockTransactionTriggerHandler`), Low Stock Flow & `LowStockMonitorBatch` | Negative stock blocked via `addError`; low stock creates alert Task (`Low_Stock_Alert_Open__c=true`); replenish closes Task | Pass |
| **T-08** | Screen Flow (`TC_Devotee_Counter_Registration_Screen`) & Scheduled Flow (`TC_Seva_Booking_Daily_Reminder`) | Invalid phone blocked; duplicate triggers Friendly Fault Screen; Confirmed Seva queues `-1` Day reminder | Pass |
| **T-09** | Security (`Peetham Admin` vs `SRN-BLR` Admin vs `SRN-KLD` Admin) | `Peetham Admin` sees 0 Contacts/Donations & cannot provision employees; `SRN-BLR` Admin blocked from `SRN-KLD` | Pass |
| **T-10** | Bulk 200-record `Contact` & `Donation__c` Insert + Update (`BulkAndPlatformTests`) | All `200` rows pass (`Insert`: `SOQL=3, DML=1, CPU=1,052ms`; `Update`: `SOQL=3, DML=1, CPU=805ms`) | Pass |

- `[Insert Screenshot T-01 input]`, `[Insert Screenshot T-01 output]` *(Paste paired input & output screenshots for T-01 through T-10 here)*

### Apex Tests, Bulk Proof & 10 UAT Cases
- **Apex Tests (`707gL00001i82q9QAA`):** Overall Coverage **`87%`**, Lowest Class **`81%`** (`DonationService` / `SiteRegisterController`), **21 / 21 Passed (`100%`)**. `[Insert Screenshot: Setup -> Apex Test Execution & Class Coverage]`
- **200-Record Bulk Test Result:** Inserted `200` Contacts (`3 SOQL / 1 DML / 1,052 ms CPU`) and updated `200` Contacts (`3 SOQL / 1 DML / 805 ms CPU`) inside `BulkAndPlatformTests` and verified Debug Log limits. `[Insert Screenshot: Bulk 200-record Test Pass & Debug Log]`
- **UAT Script (10 End-to-End Cases with Video Timestamps):**
  1. **UAT-01 (`01:15`):** Peetham Admin creates Temple branch -> `TC_Temple_<Code>` group initialized.
  2. **UAT-02 (`08:30`):** Peetham Admin checks Devotee CRM/Donations -> `0` individual PII records exposed; Aggregate KPIs display.
  3. **UAT-03 (`08:50`):** Bengaluru Admin provisions Staff user -> Setup + Share split completes without `MIXED_DML_OPERATION`.
  4. **UAT-04 (`02:15`):** Staff runs Utility Bar Counter Screen Flow -> Regex phone guard & Fault Screen verified.
  5. **UAT-05 (`02:45`):** Staff searches Kalady devotee mobile from Bengaluru -> Read-only identity shown, zero Kalady finances leaked.
  6. **UAT-06 (`03:15`):** Accountant records `₹30,000` Donation -> Visualforce PDF Receipt & High-Value Audit Task generated.
  7. **UAT-07 (`04:00`):** Accountant voids receipt with blank reason -> Blocked, then succeeds with valid reason.
  8. **UAT-08 (`04:30`):** Accountant attaches 2 `Expense_Line_Item__c` rows (`₹4,500`) & submits Expense -> Approved via `TC_Expense_Approval`.
  9. **UAT-09 (`05:30`):** Seva Coordinator advances `Seva_Booking_Record_Page` Path (`Requested -> Confirmed`) & tests Dynamic Form rule (`Cancelled` hides Priest field).
  10. **UAT-10 (`07:00`):** Inventory Manager records Prasadam Sale (`Sale_Amount__c`), then Peetham Trustee opens Matrix/Joined Reports & Dynamic Dashboard.

---

## 6. Advantages and Disadvantages

- **Advantages:**
  1. *Zero Cross-Temple PII Leakage with Seamless Pilgrimage Discovery:* Enforced natively via `Private` OWD + `<TempleCode>-<Mobile>` unique keys and `NetworkDirectoryLookup`.
  2. *Audit-Ready Accounting Without Double Counting:* Concurrency-safe `FOR UPDATE` receipt numbering, Visualforce PDF receipts, itemized Expense roll-ups, and clean separation of `Sale_Amount__c` from Donations.
  3. *Metadata-Driven Maintainability:* Thresholds (`₹25,000`), trigger switches, and batch sizes live in `Temple_Governance_Setting__mdt` with `87%` Apex test coverage.
- **Disadvantages and limitations:**
  1. *Manual Report Subscription & Sites Terms Setup:* Report email schedules and Salesforce Sites `/directory` public guest access require one-time Setup UI activation per new org. *Handled by:* Documenting exact post-deploy steps in Setup checklists.
  2. *Setup vs Non-Setup Provisioning Latency Split:* Splitting `assignEmployeeToTemple` and `syncAndVerifyTempleAccess` adds a brief sequential second call in LWC to avoid `MIXED_DML_OPERATION`. *Handled by:* Loading spinner & automated verification in `templeManagement.js`.
  3. *Deferred Portal & Event Modules Unused in Main Nav:* Passive classes (`EventService`, `DevoteePortalController`, `VisitorStatService`) add metadata footprint until Phase 2. *Handled by:* Covering all three with `91%–100%` unit test coverage in `BulkAndPlatformTests`.

---

## 7. Future Scope

- Integrate verified UPI / Razorpay settlement webhooks into `Payment_Transaction__c` for automated online offerings.
- Dispatch WhatsApp / SMS digital receipts and Seva reminders using Devotee opt-in consent preferences (`SMS_WhatsApp_Opt_In__c`).
- Activate Experience Cloud LWR portal exposing `devoteePortal` for online devotee self-registration and Seva slot booking.
- Add AI-assisted festival footfall & Prasadam inventory demand forecasting using historical `Daily_Darshan_Stat__c` and `Stock_Transaction__c` trends.

---

## 8. Conclusion

**Faith Connect** delivers a secure, faith-inclusive, production-structured Salesforce Lightning CRM tailored for central religious governing bodies and multi-branch worship centres (Hindu Temples, Christian Churches/Dioceses, Gurudwaras, Masjids, and Spiritual Trusts). Through detached Role hierarchies, dynamic Public Group sharing, `Private` OWD, fault-handled Flows, Approval locking, Custom Metadata configuration, OOP notification channels, Scheduled Batch Apex, custom SLDS Lightning Web Components, and **21 / 21 passing Apex tests (`87%` org-wide coverage)** verified across 200-record bulk loads, the project demonstrates full-stack Salesforce declarative and programmatic proficiency and is completely tested and documented.

---

## 9. Appendix

- **A. Object and field dictionary:**

| Object API Name | Label | Sharing Model | Key Fields (API Name, Type, Notes) |
| :--- | :--- | :--- | :--- |
| `Account` | Organization / Temple | Public R/W + `AccountShare` | `Organization_Code__c` (`Text`, ExtId), `Temple_Code__c` (`Text`, ExtId), `ParentId` (`Lookup`), `Primary_Admin__c` (`Lookup(User)`), `Operational_Status__c` (`Picklist`) |
| `Contact` | Devotee | `Private` | `Devotee_Code__c` (`AutoNumber`), `Normalized_Mobile__c` (`Text`, ExtId, Help Text), `Temple_Mobile_Key__c` (`Text`, Unique ExtId, Help Text), `Primary_Temple__c` (`Lookup`), `Communication_Consent__c` (`Checkbox`) |
| `Donation__c` | Donation | `Private` (Tracked) | `Temple__c`, `Devotee__c`, `Amount__c` (`Currency`, Tracked, Help Text), `Payment_Mode__c` (`Picklist`, Tracked), `Status__c` (`Picklist`, Tracked), `High_Value_Audit_Task_Created__c` (`Checkbox`) |
| `Donation_Receipt__c` | Donation Receipt | `Private` (Tracked) | `Receipt_Number__c` (`Text`, Unique ExtId), `Donation__c`, `Temple__c`, `Amount__c`, `Status__c`, `Void_Reason__c` |
| `Expense__c` | Expense | `Private` (Tracked) | `Temple__c` (Tracked), `Amount__c` (Tracked), `Approval_Status__c` (`Picklist`, Tracked), `Line_Item_Total__c` (`Roll-Up SUM`), `Line_Item_Count__c` (`Roll-Up COUNT`) |
| `Expense_Line_Item__c` | Expense Line Item | `ControlledByParent` | `Expense__c` (`MasterDetail`), `Item_Description__c` (`Text(255)`), `Line_Amount__c` (`Currency(16,2)`) |
| `Seva__c` / `Seva_Slot__c` | Seva / Slot | `Private` | `Fee__c`, `Is_Active__c`, `Capacity__c`, `Booked_Quantity__c`, `Available_Quantity__c` (`Formula`) |
| `Seva_Booking__c` | Seva Booking | `Private` (Tracked) | `Seva__c` (Lookup w/ Active Filter), `Booking_Date__c`, `Slot_Time__c` (Tracked), `Status__c` (Tracked, Path), `Assigned_Priest_Name__c`, `Sankalpam_Notes__c` |
| `Inventory_Item__c` | Inventory Item | `Private` (Tracked) | `Item_Code__c` (`Text`, ExtId), `Current_Stock__c`, `Minimum_Stock_Level__c` (Help Text), `Is_Low_Stock__c` (`Formula`), `Low_Stock_Alert_Open__c` |
| `Stock_Transaction__c` | Stock Transaction | `Private` (Tracked) | `Inventory_Item__c`, `Transaction_Type__c`, `Adjustment_Direction__c` (Tracked), `Quantity__c`, `Sale_Amount__c` (Tracked, Help Text), `Related_Expense__c` |
| `Temple_Governance_Setting__mdt` | Governance Setting | `Public` (CMT) | `High_Value_Donation_Threshold__c` (`25000`), `Low_Stock_Batch_Size__c` (`200`), `Triggers_Enabled__c` (`true`) |

- **B. Full-size ERD:** `[Insert Screenshot Figure B-Full: Schema Builder Full ERD]` *(Interactive Mermaid ERD rendered in Section A.5)*
- **C. Code listings and validation rule formulas:**
  - *Apex Classes & Triggers:* `force-app/main/default/classes/` & `force-app/main/default/triggers/` (listed in [manifest/package.xml](../manifest/package.xml))
  - *Validation Formulas:* `force-app/main/default/objects/*/validationRules/` (all 9 documented in Section **D.1**)
- **D. Demo video link and UAT timestamps:** `[Add Unlisted Demo Video Link]` *(Nine steps & UAT-01 through UAT-10 mapped in Sections I.3 and 5)*
- **E. References:**
  - Salesforce Apex Developer Guide (*Trigger Frameworks, `WITH USER_MODE`, `Security.stripInaccessible`, Batch Apex*)
  - Salesforce Flow Builder & Approval Process Documentation (*After-Save Flows, Scheduled Paths, Screen Flows, Fault Connectors*)
  - Salesforce Lightning Web Components Developer Guide (*`@wire`, `@api`, `refreshApex`, SLDS*)
  - Salesforce Trailhead (*Data Security, Reports & Dashboards for Lightning Experience*)
