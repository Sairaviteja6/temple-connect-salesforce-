# Temple Connect: Salesforce CRM Project Documentation

> **Note:** Replace `[bracketed personal details]` and insert your captured Salesforce Setup / UI screenshots at each `[Insert Screenshot: ...]` placeholder before exporting to PDF.

| Item | Details |
| :--- | :--- |
| **Project** | **Temple Connect — Peetham & Multi-Temple CRM** |
| **Learner name and ID** | `[Learner Name, ID]` |
| **Batch and trainer** | `[Batch, Trainer Name]` |
| **Submission date** | `[DD Month YYYY]` |
| **Developer Edition org** | `https://orgfarm-d22f66527b-dev-ed.develop.my.salesforce.com` *(Lightning App: `/lightning/app/c__Temple_Connect` — no passwords stored)* |
| **Git repository** | `https://github.com/Sairaviteja6/temple-connect-salesforce-` *(Branch: `main` / `feat/finalized-templeconnect-crm`)* |
| **Public directory page** | `https://orgfarm-d22f66527b-dev-ed.develop.my.salesforce-sites.com/directory` *(Requires Sites Terms activation in Setup)* |
| **Demo video (unlisted)** | `[Unlisted YouTube / Drive Demo Video Link]` |

**Declaration:** This work is my own and all sources are listed in the Appendix. `[Learner Name, Date]`

---

## 1. Project Overview

**Temple Connect** is a native Salesforce Lightning CRM designed for a parent spiritual organization (**Peetham** — demonstrated with *Sri Sringeri Sharada Peetham*) and its network of regional **Temples and Branches** across India (*Bengaluru, Kalady, Hyderabad, Srisailam, Chennai, Varanasi*). The platform separates institutional executive governance from temple-level counter operations: **Peetham Administrators** onboard temples and review aggregate-only financial summaries without accessing individual devotee PII or individual receipts, while **Temple Administrators and Staff** manage local devotee check-ins, manual donations and sequential PDF receipts, Seva bookings, expenses, and Prasadam/inventory movements within their own temple's security boundary—with controlled cross-temple discovery of basic devotee identity details (Name, Mobile, Email, Gotra/Nakshatra) when devotees visit another branch.

**Key features:**
1. **Single-Peetham Multi-Temple Governance (`Account` Hierarchy)** with Peetham aggregate KPIs and Income & Expenditure statements (`peethamDashboard`, `reportDashboard`).
2. **Mobile Search-First Temple Devotee CRM (`Contact`)** with database-enforced per-temple uniqueness (`Temple_Mobile_Key__c`) and cross-temple basic identity discovery without exposing other temples' financial or Seva history (`devoteeManagement`, `DevoteeService`).
3. **Manual Donations, Concurrency-Safe Official Receipts & Expenses** (`Cash`, `UPI`, `Card`, `Bank Transfer`), printable Visualforce PDF receipts (`DonationReceiptPDF`), void audit trail, and multi-stage expense approvals (`donationManagement`, `expenseManagement`).
4. **Seva Booking Lifecycle, Prasadam Counter Sales & Inventory Control** (`Requested -> Confirmed -> Completed / Cancelled`, atomic stock tracking, negative-stock prevention, automated low-stock task alerts/resets).

---

## 2. Objectives

Temple Connect replaces fragmented spreadsheets and paper receipt books with a unified, audit-ready Salesforce platform that preserves devotee privacy and strict inter-temple financial isolation.

- **Temple-Scoped Devotee Privacy & Seamless Pilgrimage Experience:** Enforces `Private` OWD and `<Temple_Code>-<Mobile>` composite keys so temples only transact on their own devotee records, while allowing staff to look up basic identity details across the Peetham network when a devotee travels between temples.
- **Aggregate-Only Peetham Financial Oversight:** Gives Peetham leadership real-time visibility into Donations, Paid Seva Fees, Prasadam Counter Sales, Approved Expenses, and Net Operating Surplus per temple via guarded `AnalyticsController` aggregation—without exposing individual `Contact`, `Donation__c`, `Donation_Receipt__c`, or `Expense__c` rows.
- **Streamlined Counter & Back-Office Automation:** Automates sequential receipt numbering (`Receipt_Counter__c`), low-stock replenishment Alerts/Resets, High-Value Donation (`>= ₹25,000`) audit tasks, Expense approval tasks, and self-service Temple employee provisioning (`TempleSharingService`).

---

## 3. Requirement Analysis and Scope

### Business Requirements
1. Support one parent **Peetham** managing multiple **Temples / Branches** via `Account.ParentId`, allowing Peetham Admins to create/edit temples and view consolidated financial totals.
2. Isolate operational data (`Contact`, `Donation__c`, `Donation_Receipt__c`, `Expense__c`, `Seva__c`, `Seva_Booking__c`, `Inventory_Item__c`, `Stock_Transaction__c`) per Temple so employees of Temple A cannot view or alter Temple B's financial or Seva records.
3. Enforce mobile uniqueness within each Temple (`TEMPLE_CODE-9845012345`) while allowing the same mobile number across different temples and showing read-only basic identity across temples during counter search.
4. Support manual payment modes (`Cash`, `UPI`, `Card`, `Bank Transfer`) with concurrency-safe official receipt numbering and mandatory void reasons.
5. Track canonical inventory movements (`Purchase`, `Sale`, `Free Distribution`, `Wastage`, `Adjustment`) and compute Net Operating Surplus (`Donations + Paid Seva Fees + Prasadam Sales - Approved/Paid Expenses`) without double-counting purchase expenses.

### Scope
- **In Scope:** Account (`Peetham` / `Temple`) hierarchy, Devotee (`Contact`) Search-First CRM & CSV import, Donations & PDF Receipts, Expenses & approval tasks, Sevas & Slot Bookings, Inventory & Prasadam counter sales, Multi-tier Role/Permission Set/Public Group security, Consolidated Analytics & Salesforce Reports/Dashboard, Public-safe Salesforce Site Directory page.
- **Out of Scope / Deferred:** Online payment gateway integrations (`Payment_Transaction__c`), public devotee self-service login portal (`devoteePortal`), large Event/Volunteer management (`Temple_Event__c`), and daily anonymous Darshan headcount UI (`Daily_Darshan_Stat__c`) — underlying metadata is retained passively in the repository without active navigation exposure.

### Personas and Licence Plan

| Persona | Role (`UserRole`) | Licence & Profile | Permission Set(s) | Scope of Access |
| :--- | :--- | :--- | :--- | :--- |
| **System Administrator** | *Org Admin* | `Salesforce` (`System Administrator`) | Full org setup & maintenance | Full deployment, data setup, and test execution |
| **Peetham Admin** *(Test User A)* | `Peetham_Administrator` | `Salesforce` (`Minimum Access - Salesforce`) | `TC_Peetham_Admin` | Creates/edits Temples, views aggregate dashboards & statements; **0 access** to individual Contacts/Donations/Expenses |
| **Temple A Admin (Bengaluru)** *(Test User B)* | `Temple_Administrator` | `Salesforce Platform` (`Standard Platform User`) | `TC_Temple_Admin` + `TC_Temple_SRN_BLR` group | Full counter operations & employee provisioning strictly for `SRN-BLR` |
| **Temple B Admin (Kalady)** *(Test User C)* | `Temple_Administrator` | `Salesforce Platform` (`Standard Platform User`) | `TC_Temple_Admin` + `TC_Temple_SRN_KLD` group | Full counter operations & employee provisioning strictly for `SRN-KLD` |
| **Temple Staff / Specialist Users** | `Temple_Operations_Staff` | `Salesforce Platform` (`Standard Platform User`) | `TC_Temple_Accountant`, `TC_Seva_Coordinator`, `TC_Inventory_Manager`, `TC_Temple_Staff_Volunteer` | Functional duties scoped via Temple Admin provisioning |

### Data Model & Security Model Overview
- **Data Model:** Standard `Account` (`Peetham` & `Temple` Record Types) and `Contact` (`Devotee` Record Type) sit at the center, linked via lookups to operational custom objects (`Donation__c`, `Donation_Receipt__c`, `Expense__c`, `Seva__c`, `Seva_Slot__c`, `Seva_Booking__c`, `Inventory_Item__c`, `Stock_Transaction__c`, `Announcement__c`, `Receipt_Counter__c`).
- **Security Model:** `Contact` OWD is `Private` and `Temple_Administrator` is detached from `Peetham_Administrator` in the Role Hierarchy; Apex controllers enforce `with sharing`, `WITH USER_MODE`, and `Security.stripInaccessible`, while `TempleSharingService` dynamically provisions `TC_Temple_<Code>` Public Groups and manual `Share` records.

- `[Insert Screenshot Figure 3-1: Schema Builder ERD showing Account, Contact, and core custom objects]`
- `[Insert Screenshot Figure 3-2: Setup -> Company Information showing Salesforce and Salesforce Platform User Licences]`

---

## 4. Implementation by Epic

### Epic A: Data Modelling and Relational Database Design

#### A.1 Objects and Tabs
- **Standard Objects Extended:** `Account` (`Peetham`, `Temple` Record Types), `Contact` (`Devotee` Record Type, OWD `Private`).
- **Active Custom Objects:** `Donation__c`, `Donation_Receipt__c`, `Receipt_Counter__c`, `Expense__c`, `Seva__c`, `Seva_Slot__c`, `Seva_Booking__c`, `Inventory_Item__c`, `Stock_Transaction__c`, `Announcement__c`.
- **Retained / Passive Objects:** `Organization_Temple_Relationship__c`, `Temple_Membership__c`, `Payment_Transaction__c`, `Temple_Event__c`, `Event_Registration__c`, `Volunteer_Assignment__c`, `Daily_Darshan_Stat__c`.
- **App Tabs (`Temple_Connect`):** `TC_Peetham_Dashboard`, `TC_Temple_Management`, `TC_Analytics_Dashboard`, `TC_Temple_Dashboard`, `TC_Devotee_CRM`, `TC_Seva_Management`, `TC_Inventory_Management`, `TC_Donation_Management`, `TC_Expense_Management`, `standard-Account`, `standard-Contact`, `Donation__c`, `Expense__c`, `Seva_Booking__c`, `Inventory_Item__c`, `standard-report`, `standard-Dashboard`.

#### A.2 Key Fields and Data Types
- **Auto-Numbers & External IDs:**
  - `Contact.Devotee_Code__c` (`AutoNumber`, `External ID`)
  - `Contact.Normalized_Mobile__c` (`Text(20)`, `External ID`, non-unique 10-digit mobile)
  - `Contact.Temple_Mobile_Key__c` (`Text(60)`, `External ID`, `unique=true` — `<Temple_Code>-<Normalized_Mobile>`)
  - `Account.Organization_Code__c` & `Account.Temple_Code__c` (`External ID`)
  - `Donation_Receipt__c.Receipt_Number__c` (`External ID`, `TC-YYYY-XXXXXX`), `Inventory_Item__c.Item_Code__c` (`External ID`), `Receipt_Counter__c.Counter_Year__c` (`External ID`).
- **Key Picklists & Accounting Fields:**
  - `Donation__c.Payment_Mode__c`: `Cash`, `UPI`, `Card`, `Bank Transfer` *(plus legacy `Cheque`, `Online`)*.
  - `Seva_Booking__c.Status__c`: `Requested` *(default)*, `Confirmed`, `Completed`, `Cancelled`.
  - `Stock_Transaction__c.Transaction_Type__c`: `Purchase` *(default)*, `Sale`, `Free Distribution`, `Wastage`, `Adjustment`.
  - `Stock_Transaction__c.Sale_Amount__c` (`Currency`) & `Stock_Transaction__c.Adjustment_Direction__c` (`Increase` / `Decrease`).

#### A.3 Relationships (with Justification)
- `Account.ParentId` (`Lookup(Account)`): Connects every Temple to its single parent Peetham (`Sri Sringeri Sharada Peetham`) natively without competing parent models.
- `Contact.AccountId` & `Contact.Primary_Temple__c` (`Lookup(Account)`): Scopes each devotee profile to a specific Temple Account for `Private` record ownership and `ContactShare` isolation.
- `Donation__c.Temple__c`, `Donation__c.Devotee__c`, `Donation_Receipt__c.Donation__c`: Links offerings and sequential receipts while keeping anonymous Hundi donations valid (`Donor_Required_Unless_Anonymous`).
- `Seva_Booking__c.Seva__c`, `Seva_Slot__c`, `Temple__c`, `Devotee__c`: Binds bookings to temple schedules and capacity slots cleanly.
- `Stock_Transaction__c.Inventory_Item__c`, `Temple__c`, `Related_Expense__c`: Tracks atomic inventory movements and optionally links Inventory Purchase transactions to an `Expense__c` without double-counting.

#### A.4 Formula Fields
1. **`Inventory_Item__c.Is_Low_Stock__c` (`Checkbox` Formula):**
   - Formula: `Current_Stock__c <= Minimum_Stock_Level__c`
   - Edge Case: Triggers even when `Current_Stock__c` reaches exact minimum threshold (`<=`), firing the Low Stock alert Flow.
2. **`Seva_Slot__c.Available_Quantity__c` (`Number` Formula):**
   - Formula: `MAX(0, Capacity__c - BLANKVALUE(Booked_Quantity__c, 0))`
   - Edge Case: Uses `BLANKVALUE(..., 0)` when `Booked_Quantity__c` is null and `MAX(0, ...)` to prevent negative availability display.

#### A.5 Data Model Diagram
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
    ACCOUNT_TEMPLE ||--o{ INVENTORY_ITEM : "Temple__c"
    INVENTORY_ITEM ||--o{ STOCK_TRANSACTION : "Inventory_Item__c"
    EXPENSE ||--o| STOCK_TRANSACTION : "Related_Expense__c"
```
- `[Insert Screenshot Figure A-1: Object Manager & App Tabs setup]`
- `[Insert Screenshot Figure A-2: Custom Fields on Contact (Temple_Mobile_Key__c) and Stock_Transaction__c]`
- `[Insert Screenshot Figure A-3: Formula Fields Is_Low_Stock__c and Available_Quantity__c on live records]`
- `[Insert Screenshot Figure A-4: Schema Builder ERD export]`

---

### Epic B: Solution Configuration and Data Management

- **B.1 Lightning App (`Temple_Connect`):** Standard Lightning navigation configured via `force-app/main/default/applications/Temple_Connect.app-meta.xml` exposing executive, temple operations, finance, inventory, and reporting tabs while removing deferred portal/event tabs.
- **B.2 Record Types & Page Layouts:**
  - `Account`: `Peetham` (`Account-Peetham Layout`) and `Temple` (`Account-Temple Layout` displaying `RelatedContactList`, `Donation__c`, and `Inventory_Item__c` related lists).
  - `Contact`: `Devotee` (`Contact-Devotee Layout` surfacing read-only `Normalized_Mobile__c` and `Temple_Mobile_Key__c`).
- **B.3 Lightning Record Pages:** `Temple_Account_Record_Page` and `Devotee_Contact_Record_Page` (`force-app/main/default/flexipages/`).
- **B.4 Business-Process Setup:** Counter search-first workflow in `devoteeManagement`, passing `c__templeId` & `c__devoteeId` page state into `donationManagement` and `sevaManagement`.
- **B.5 Data Loading & Deduplicated Import:** `DevoteeService.importDevoteesCsv` (up to 200 rows/batch via UI) and Apex seed scripts loaded 1 Peetham (`Sri Sringeri Sharada Peetham`), 6 Indian Temples (`SRN-BLR`, `SRN-KLD`, `SRN-HYD`, `SRN-SRS`, `SRN-CHN`, `SRN-VNS`), 16 Devotees, 14 Sevas, 9 Donations/Receipts, 6 Expenses, and 5 Inventory Items; re-running CSV import deduplicates by `Normalized_Mobile__c` within the target temple with zero duplicates.
- **B.6 Duplicate Rules & Matching Rules:** `Contact.matchingRule-meta.xml` (`Devotee_Matching_Rule` on `AccountId + Email`) and `Contact.Devotee_Duplicate_Rule.duplicateRule-meta.xml` (`Allow + Alert`), paired with database-unique `Temple_Mobile_Key__c` and `DuplicateRuleHeader.allowSave = true` in `DevoteeService` for valid cross-temple registrations.
- `[Insert Screenshot Figure B-1: App Manager -> Temple Connect Navigation Items]`
- `[Insert Screenshot Figure B-2: Duplicate Rule / Matching Rule & Storage Usage page]`

---

### Epic C: Multi-Tier Security Model

- **C.1 User Management:** Configured isolated Demo Personas (`peetham.admin@templeconnect.can98.demo`, `temple.blr@templeconnect.can98.demo`, `temple.kld@templeconnect.can98.demo`) plus `System Administrator`.
- **C.2 Profiles & Permission Sets Matrix:**

| Permission Set | Key Object / App Access | Restricted From |
| :--- | :--- | :--- |
| `TC_Peetham_Admin` | `Account` (Read/Create/Edit/ViewAll), `Announcement__c` (Read/Create/Edit/ViewAll), `AnalyticsController`, `TempleService`, `DonationService` *(aggregate path)*, `LightningExperienceUser`, `RunReports`, `ViewPublicReports` | **No** `Contact`, `Donation__c`, `Donation_Receipt__c`, `Expense__c`, `Seva_Booking__c` CRUD; **blocked** from `assignEmployeeToTemple` |
| `TC_Peetham_Finance_Admin` | `Account` (Read/ViewAll), `AnalyticsController`, `DonationService` *(aggregate path)*, `TC_View_Consolidated_Reports` | **No** individual Contact/transaction access |
| `TC_Temple_Admin` | Scoped Read/Create/Edit (`ViewAll=false`, `ModifyAll=false`) across `Contact`, `Donation__c`, `Donation_Receipt__c`, `Expense__c`, `Seva__c`, `Seva_Slot__c`, `Seva_Booking__c`, `Inventory_Item__c`, `Stock_Transaction__c`; employee provisioning (`assertProvisionEmployee`) | **No** `TC_Manage_Temples`; **cannot** create Temples or access other temples |
| `TC_Temple_Accountant` | Donations, Receipts, PDF receipts, Expenses, Inventory view (`TC_Manage_Financials`) | Seva admin, Temple creation |
| `TC_Seva_Coordinator` | Sevas, Slots, Bookings, Devotee read/create (`TC_Manage_Sevas`, `TC_Manage_Devotees`) | Financial approvals |
| `TC_Inventory_Manager` | Inventory items, Stock movements (`TC_Manage_Inventory`) | Donation receipts, Temple admin |
| `TC_Temple_Staff_Volunteer` | Operational read/assistance (`TC_Manage_Devotees`) | Consolidated Analytics & Financial writes |
| `TC_Public_Directory_Guest` | Public read-only VF page `TempleConnectPublic` + `TempleConnectPublicController` only | Zero CRM object access |

- **C.3 Field-Level Security (FLS):** On `Minimum Access - Salesforce`, `TC_Peetham_Admin` explicitly grants only `Account.ParentId`, `Account.BillingAddress`, and Temple/Organization metadata fields—all devotee and transaction fields remain hidden.
- **C.4 Org-Wide Defaults & Role Hierarchy:** `Contact` OWD is `Private`; `Temple_Administrator` (`roles/Temple_Administrator.role-meta.xml`) has no `<parentRole>`, severing `Peetham_Administrator` hierarchy inheritance over Temple Contacts, Donations, Receipts, Expenses, and Tasks.
- **C.5 Dynamic Group & Manual Sharing (`TempleSharingService.cls`):** Synchronous Public Group creation (`TC_Temple_<TempleCode>`), `GroupMember` + `PermissionSetAssignment` provisioning in Setup transaction, followed by `AccountShare` (`ContactAccessLevel = 'None'`), `ContactShare` (`Edit`), and custom object `__Share` synchronization + `UserRecordAccess` verification. Also includes `Announcement__c.sharingRules-meta.xml` sharing published notices.
- **C.6–C.7 Security Proof:** Verified in `TempleSharingTest` (`707gL00001i74Yp`) and live `UserRecordAccess` checks (`peetham.admin` `HasReadAccess = false` on all Contacts; `temple.blr` `HasReadAccess = true` on `SRN-BLR` and `false` on `SRN-KLD`; `temple.blr` calling `recordDonationAndGenerateReceipt` on `SRN-KLD` throws `AuraHandledException`; `peethamAdmin` calling `assignEmployeeToTemple` throws `AuraHandledException`).
- `[Insert Screenshot Figure C-1: Role Hierarchy showing detached Temple Administrator branch]`
- `[Insert Screenshot Figure C-2: Permission Set comparison & TempleSharingService Public Groups]`
- `[Insert Screenshot Figure C-3: Login As Peetham Admin vs Temple Bengaluru Admin proving isolation]`

---

### Epic D: Business Logic Automation (Declarative)

#### D.1 Validation Rules (9 Active Rules)

| Object | Rule Name | Formula Summary | Error Message |
| :--- | :--- | :--- | :--- |
| `Account` | `Temple_Requires_Code` | `RecordType.DeveloperName = 'Temple' && ISBLANK(Temple_Code__c)` | `Temple Code is required for Temple records.` |
| `Account` | `Temple_Requires_Parent_Peetham` | `RecordType.DeveloperName = 'Temple' && ISBLANK(ParentId) && NOT(ISPICKVAL(Relationship_Type__c, 'Independent'))` | `An Institution must be associated with a Managing Organization unless marked Independent.` |
| `Contact` | `Opt_In_Requires_Master_Consent` | `(Email_Opt_In__c \|\| SMS_WhatsApp_Opt_In__c) && NOT(Communication_Consent__c)` | `Master Communication Consent must be checked before enabling Email or SMS/WhatsApp opt-ins.` |
| `Donation__c` | `Donation_Positive_Amount` | `Amount__c <= 0` | `Donation Amount must be greater than zero.` |
| `Donation__c` | `Donor_Required_Unless_Anonymous` | `NOT(Is_Anonymous__c) && ISBLANK(Devotee__c)` | `Select a Devotee or mark the donation as Anonymous.` |
| `Donation_Receipt__c` | `Void_Requires_Reason` | `ISPICKVAL(Status__c, 'Voided') && ISBLANK(Void_Reason__c)` | `Provide a Void Reason when voiding a donation receipt.` |
| `Expense__c` | `Expense_Positive_Amount` | `Amount__c <= 0` | `Expense Amount must be greater than zero.` |
| `Stock_Transaction__c` | `Positive_Quantity` | `Quantity__c <= 0` | `Transaction Quantity must be greater than zero.` |
| `Temple_Event__c` | `End_After_Start` | `End_DateTime__c < Start_DateTime__c` | `Event End Date & Time must be on or after Start Date & Time.` |

#### D.2 Record-Triggered Flows (4 Active After-Save Flows)
1. **`TC_High_Value_Donation_Audit_Task`** (`Donation__c`, `CreateAndUpdate`, `RecordAfterSave`): When `Amount__c >= 25000` becomes `Recorded` and `High_Value_Audit_Task_Created__c = false`, creates a Finance Audit verification `Task` and marks the flag `true` to prevent duplicate tasks.
2. **`TC_Expense_Approval_Review_Task`** (`Expense__c`, `CreateAndUpdate`, `RecordAfterSave`): Creates a Finance Approval Review `Task` whenever an `Expense__c` enters `Approval_Status__c = 'Submitted'`.
3. **`TC_Inventory_Low_Stock_Task_Alert`** (`Inventory_Item__c`, `Update`, `RecordAfterSave`): When active item `Is_Low_Stock__c` becomes `true` and `Low_Stock_Alert_Open__c = false`, creates a replenishment `Task` and sets `Low_Stock_Alert_Open__c = true`.
4. **`TC_Inventory_Low_Stock_Reset`** (`Inventory_Item__c`, `Update`, `RecordAfterSave`): When `Current_Stock__c` returns above `Minimum_Stock_Level__c` (`Is_Low_Stock__c = false`), closes open replenishment `Task`s and clears `Low_Stock_Alert_Open__c`.
- `[Insert Screenshot Figure D-1: Validation Rules configuration & triggered error proof]`
- `[Insert Screenshot Figure D-2: Flow Builder canvas for TC_High_Value_Donation_Audit_Task and TC_Inventory_Low_Stock_Task_Alert]`
- `[Insert Screenshot Figure D-3: Bulk 200-record DML test / Flow Debug run]`

---

### Epic E: Apex Programming and Platform Fundamentals

- **E.1–E.2 Design & Modularity:** Service-layer architecture separating data access, sharing (`TempleSharingService`), PDF rendering (`DonationReceiptPDFController`), and analytics aggregation (`AnalyticsController` inner `without sharing class SummaryAggregator`, `DevoteeService` inner `NetworkDirectoryLookup` guarded by Custom Permissions—no hardcoded Record IDs or passwords).
- **E.3 Triggers & Handler:**
  - `AccountTrigger.trigger`: Normalizes `Temple_Code__c` and shares Temple Accounts (`ContactAccessLevel = 'None'`).
  - `ContactTrigger.trigger`: Normalizes mobile numbers, computes `Temple_Mobile_Key__c`, and maintains Temple-scoped `ContactShare` (`Edit`), revoking stale shares on temple transfer.
  - `DonationTrigger.trigger` & `StockTransactionTrigger.trigger`: Bulk-safe map lookups, negative-stock guards via `addError()`, and share propagation (`TempleSharingService.shareByTemple`).
  - `TempleMembershipTriggerHandler.cls`: Passive compatibility handler retaining historical membership records without granting cross-temple PII access.
- **E.4 SOQL & Concurrency:**
  - `DonationService` uses `FOR UPDATE` locking on `Receipt_Counter__c` for race-free `TC-YYYY-XXXXXX` receipt numbering.
  - `AnalyticsController` uses bind-variable `AggregateResult` queries (`SUM`, `COUNT`, `GROUP BY Temple__c`) across `Donation__c`, `Seva_Booking__c`, `Stock_Transaction__c` (`Sale_Amount__c`), and `Expense__c`.
- **E.5–E.6 Governor Limits & Security:** Setup (`assignEmployeeToTempleGroup` on `GroupMember`/`PermissionSetAssignment`) and Non-Setup (`syncAndVerifyTempleShares` on `AccountShare`/`ContactShare`/`__Share`) are intentionally split into two transactions in the LWC controller flow to avoid Salesforce `MIXED_DML_OPERATION`; bulkification keeps SOQL/DML calls constant across 200-row CSV imports and bulk trigger updates.

Key Snippet (`DevoteeService.normalizeMobileDigits` & `Temple_Mobile_Key__c` isolation):
```apex
String normMobile = normalizeMobileDigits(rawMobile);
String compositeKey = targetTemple.Temple_Code__c.trim().toUpperCase() + '-' + normMobile;
Database.DMLOptions allowDupOpts = new Database.DMLOptions();
allowDupOpts.DuplicateRuleHeader.allowSave = true;
Database.SaveResult[] insRes = Database.insert(dec.getRecords(), allowDupOpts);
```
*(Full Apex listings are maintained in `force-app/main/default/classes/` and `force-app/main/default/triggers/` in the Git repository.)*
- `[Insert Screenshot Figure E-1: Apex Classes & Triggers list in Setup]`

---

### Epic F: Testing and Analytical Problem Solving

- **Test Classes Implemented:**
  1. `TempleServiceTest.cls` (`2` tests): Organization/Temple creation, group initialization, Peetham vs Temple Admin provisioning separation, validation rule checks.
  2. `DevoteeServiceTest.cls` (`2` tests): Same mobile across two temples creating distinct Contacts while blocking same-temple duplicates; CSV bulk import & guards.
  3. `FinanceServiceTest.cls` (`1` test): Manual donations, sequential receipts, PDF controller, void reason enforcement, Expense workflow, and Income & Expenditure statement.
  4. `TempleOperationsTest.cls` (`2` tests): Seva lifecycle, Prasadam Sales vs Purchase Expense accounting (zero double-counting), date preset analytics, and announcements.
  5. `TempleSharingTest.cls` (`1` test): Full `System.runAs` matrix across `Peetham Admin` (`Minimum Access - Salesforce`), `Peetham Finance Admin`, `Temple A/B/C Admins`, `Temple Staff`, cross-temple basic devotee lookup without financial leakage, and share revocation on transfer.
  6. `TempleConnectPublicControllerTest.cls` (`1` test): Public directory projection and Peetham filter.
- **Latest Verified Apex Test Run (`Test Run Id: 707gL00001i74Yp`):**
  - **Outcome:** **9 / 9 Passed (`100%` pass rate, `0` failed, `0` skipped)**
  - **Active Class/Trigger Coverage:** `DevoteeService` **90%**, `TempleService` **84%**, `TempleSharingService` **83%**, `DonationService` **81%**, `ExpenseService` **91%**, `SevaService` **87%**, `AnalyticsController` **87%**, `InventoryService` **89%**, `AnnouncementService` **91%**, `DonationReceiptPDFController` **83%**, `TempleConnectPublicController` **99%**, `AccountTrigger` **100%**, `ContactTrigger` **87%**, `DonationTrigger` **100%**, `StockTransactionTrigger` **93%**, `TempleMembershipTrigger` **100%** *(Org-Wide Coverage: **76%** including deferred untouched legacy classes `EventService`, `VisitorStatService`, `DevoteePortalController`)*.
- **Root-Cause Defect Fixes Demonstrated:**
  1. *Minimum Access Peetham Admin Errors:* Symptom — Peetham Admin saw permission errors on `TC_Temple_Management` & `TC_Analytics_Dashboard`. Root Cause — `Account.ParentId` / `Account.BillingAddress` FLS missing on `TC_Peetham_Admin`, `DonationService` class missing, and `templeManagement` calling `DevoteeService.getCurrentUserContext`. Fix — Added FLS/class access to Permission Sets and moved `getCurrentUserContext` + `UserDirectory` onto `TempleService`.
  2. *Cross-Temple Duplicate Rule Blocking:* Symptom — Inserting same mobile in Temple B failed on Salesforce Standard Duplicate Rule despite unique `Temple_Mobile_Key__c`. Fix — Passed `Database.DMLOptions.DuplicateRuleHeader.allowSave = true` in `DevoteeService` so `Temple_Mobile_Key__c` (`unique=true`) enforces per-temple uniqueness cleanly.
  3. *Provisioning Responsibility Separation:* Symptom — Peetham Admin saw `Provision Employee` while Temple Admin did not. Fix — Separated `canManageTemples` vs `canProvisionEmployees` in UI and enforced `assertProvisionEmployee` in `TempleService`.
- `[Insert Screenshot Figure F-1: Apex Test Execution showing 9/9 Pass and coverage percentages]`
- `[Insert Screenshot Figure F-2: Developer Console / Trace Flag Debug Log]`

---

### Epic G: Web UI, Lightning Web Components and MVC

- **Active LWCs Implemented (MVC Pattern: LWC `.html` = View, `.js` = Client Controller, Apex `@AuraEnabled` Services = Server Controller, Salesforce Objects = Model):**
  - `peethamDashboard`: Organization & Date Preset filters, Aggregate KPIs, Temple breakdown table.
  - `templeManagement`: Peetham Temple/Org creation & edit; Temple Admin employee provisioning (`assignEmployeeToTemple` + `syncAndVerifyTempleAccess`).
  - `templeDashboard`: Temple selector, live metrics, recent devotees, and direct **Provision Employee** action.
  - `devoteeManagement`: Temple + Mobile Search-First counter lookup (`searchDevoteeByMobile`), Cross-Temple Basic Network Directory (`searchPeethamDevotees`), **Register in This Temple**, QR check-in, CSV import, 360° profile modal, and deep-link navigation via `NavigationMixin`.
  - `donationManagement`, `sevaManagement`, `expenseManagement`, `inventoryManagement`, `reportDashboard`.
- `[Insert Screenshot Figure G-1: Devotee CRM Counter Search & Cross-Temple Basic Discovery]`
- `[Insert Screenshot Figure G-2: Donations & Printable Receipt Modal]`
- `[Insert Screenshot Figure G-3: Inventory & Prasadam Counter Sale / Seva Booking]`

---

### Epic H: Custom Reporting and Analytics

- **Salesforce Reports (`Temple_Connect_Reports`):**
  1. `Devotees_by_Temple.report-meta.xml` *(Summary report on `ContactList` grouped by `ACCOUNT.NAME`)* — Answers how devotee profiles are distributed across temples.
  2. `Donations_Summary_by_Temple.report-meta.xml` — Answers total offerings collected per temple.
  3. `Expenses_Summary_by_Temple.report-meta.xml` — Answers temple-wise expenditure by category/status.
  4. `Seva_Bookings_by_Temple.report-meta.xml` — Answers Seva demand and fee volume per temple.
  5. `Inventory_Status_by_Temple.report-meta.xml` — Answers low-stock risks across temples.
- **Dynamic Executive Dashboard:** `Temple_Connect_Executive_Dashboard.dashboard-meta.xml` configured with `<dashboardType>LoggedInUser</dashboardType>` (respecting the viewing user's sharing matrix across 5 charts: Donations Bar, Expenses Bar, Seva Bookings Column, Inventory Status Table with Red/Amber/Green thresholds, Devotees by Temple Bar).
- `[Insert Screenshot Figure H-1: Temple Connect Reports Folder & Summary Reports]`
- `[Insert Screenshot Figure H-2: Executive Dashboard viewed by two different users]`

---

### Epic I: Documentation, Presentation and Communication

- **I.1 Solution Design & Implementation Document:** This document (`docs/TempleConnect_Project_Documentation.md`) captures the ERD, security matrix, validation/flow inventory, and Flow-vs-Apex decisions.
- **I.2 Git Repository & Second-Org Verification:** Public repository `https://github.com/Sairaviteja6/temple-connect-salesforce-` with updated `README.md`. `[Insert Screenshot: GitHub repo + second-org Apex test run]`
- **I.3 Demo Video & Timestamps:** `[Add Unlisted Video Link]`
  1. `00:00` Introduction & Business Problem
  2. `01:00` Temple Connect App Overview & Single-Peetham Architecture
  3. `02:30` Employee Workflow (Mobile Search-First, Cross-Temple Lookup, Donations/PDF, Sevas, Inventory Sales)
  4. `05:30` Automation (Validation Rules & 4 Record-Triggered Flows)
  5. `07:00` Reports & Dynamic Dashboard
  6. `08:30` Security Proof (`Peetham Admin` vs `SRN-BLR` vs `SRN-KLD`, Provision Employee)
  7. `10:30` Apex Tests & Debugging Overview
  8. `11:30` Highlights & Conclusion
- **I.4 Technical Questions:**
  - *Multi-tenancy & governor limits:* Bulkified triggers/DML, map-based lookups, split Setup vs Non-Setup employee provisioning, and `200`-row batch CSV imports keep SOQL/DML counts well within synchronous governor limits.
  - *Key relationship choice:* Standard `Account.ParentId` (`Peetham -> Temple`) and `Contact.AccountId` (`Temple -> Devotee`) replaced centralized `Temple_Membership__c` for strict per-temple record isolation.
  - *Flow vs Apex:* Used Record-Triggered Flows for declarative task alerts/resets on Expenses, High-Value Donations, and Low Stock; used Apex for `FOR UPDATE` receipt counters, dynamic Public Group/`Share` provisioning, composite mobile-key dedupe, and aggregate-only Peetham projection.
  - *Security layers:* Combined Detached Roles, `Private` Contact OWD, `Minimum Access - Salesforce` + granular Permission Sets, FLS (`Account.ParentId`), and `ContactShare`/`__Share` Public Groups.
  - *Bug fixed:* Fixed Peetham Admin permission errors (`Account.ParentId`/`BillingAddress` FLS + `DonationService` access + `TempleService.getCurrentUserContext`), cross-temple duplicate blocking (`DuplicateRuleHeader.allowSave`), and separated Temple Admin employee provisioning from Peetham Admin Temple creation.

---

## 5. Testing

- **Testing Approach:** Verified all validation rules, record-triggered Flows, trigger stock/share automation, PDF generation, reports, and role/sharing boundaries via automated `System.runAs` Apex unit tests (`9/9` passing) and live multi-user UAT across `Peetham Admin`, `Bengaluru Temple Admin`, and `Kalady Temple Admin`.

| Test Case ID | Scenario | Expected Result | Outcome |
| :--- | :--- | :--- | :--- |
| **T-01** | Create Temple without `Temple_Code__c` or `ParentId` | Validation Rule blocks save | Pass |
| **T-02** | Register same mobile (`9845012345`) in `SRN-BLR` and `SRN-KLD` | Two distinct Contacts created (`SRN-BLR-9845012345`, `SRN-KLD-9845012345`); duplicate within same temple blocked | Pass |
| **T-03** | Search `9447112233` (`SRN-KLD` devotee) from `SRN-BLR` | Basic profile (`Padmavathi Menon`) displayed; `0` Kalady donations/sevas shown; **Register in This Temple** available | Pass |
| **T-04** | Record manual UPI Donation `>= ₹25,000` | Sequential receipt `TC-YYYY-XXXXXX` created, PDF renders, High-Value Audit Task Flow fires once | Pass |
| **T-05** | Void receipt without reason vs with reason | Blocked without reason (`Void_Requires_Reason`); succeeds with reason & cancels donation | Pass |
| **T-06** | Record Stock `Purchase` (create expense) + Prasadam `Sale` | Stock updates, single expense created, `Sale_Amount__c` added to Net Surplus without creating `Donation__c` | Pass |
| **T-07** | Inventory drops `<= Minimum_Stock_Level__c` then replenishes | Alert Flow creates Task & sets flag; Reset Flow closes Task & clears flag | Pass |
| **T-08** | Login/run as `Peetham Admin` (`Minimum Access - Salesforce`) | Views dashboards, creates/edits Temples, sees aggregate totals; `0` Contacts/Donations/Receipts/Expenses/Tasks visible; blocked from `assignEmployeeToTemple` | Pass |
| **T-09** | Login/run as `SRN-BLR` Admin & Provision Employee | Provisions staff inside `SRN-BLR`, accesses `SRN-BLR` records; blocked from `SRN-KLD` records & Temple creation | Pass |
| **T-10** | Bulk CSV / Trigger execution (`200` rows) | Completes cleanly within SOQL/DML limits with duplicate guard intact | Pass |

- **Apex Tests Summary (`707gL00001i74Yp`):** **9 / 9 Passed (`100%`)**, Active Classes `81%–100%` (lowest active service class: `DonationService` `81%`; Org-Wide `76%` including deferred classes).
- `[Insert Screenshots T-01 through T-10 Input/Output]`

---

## 6. Advantages and Disadvantages

- **Advantages:** Native Salesforce security isolation across temples with zero external servers; concurrency-safe receipts and audit trails; instant aggregate oversight for Peetham leadership without exposing PII.
- **Limitations:** Deferred modules (`devoteePortal`, `Temple_Event__c`, `Payment_Transaction__c`) exist as inactive metadata in the repo (resulting in `76%` org-wide coverage until activated or removed); Salesforce Sites `/directory` public guest page requires one-time Terms acceptance in Setup UI.

## 7. Future Scope

- Activate Devotee Self-Service Portal on Experience Cloud LWR.
- Integrate verified UPI / payment gateway settlement webhooks into `Payment_Transaction__c`.
- Add WhatsApp / SMS receipt dispatch notifications.
- Add AI-assisted festival footfall & Prasadam demand forecasting.

## 8. Conclusion

Temple Connect delivers a complete, production-structured Salesforce CRM tailored for Peetham governance and multi-temple operations. Through strict Role separation, dynamic Public Group sharing, automated Flows, custom SLDS Lightning Web Components, and 100% passing Apex verification tests (`9/9`), the project validates full-stack Salesforce declarative + programmatic engineering readiness.

## 9. Appendix
- **A. Object & Metadata Manifest:** `manifest/package.xml`
- **B. Full-Size ERD:** `[Insert Screenshot Figure B-Full: Schema Builder Full ERD]`
- **C. Code Listings & Validation Formulas:** `force-app/main/default/classes/`, `force-app/main/default/triggers/`, and `force-app/main/default/objects/*/validationRules/`
- **D. Demo Video Link & UAT Timestamps:** `[Add Unlisted Demo Video Link]`
- **E. References:** Salesforce Apex Developer Guide (`WITH USER_MODE`, `Security.stripInaccessible`), Lightning Web Components Developer Guide, Salesforce Sharing & Security Architecture Trailhead.
