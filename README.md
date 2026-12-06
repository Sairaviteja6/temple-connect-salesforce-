# Faith Connect — Multi-Faith Institutional Salesforce CRM

A multi-institution CRM built natively on the **Salesforce Platform** for religious governing bodies and local places of worship across faiths (**Hindu Temples / Peethams, Christian Churches / Dioceses, Gurudwaras, Masjids, and Charitable Religious Trusts**) using Salesforce DX, Apex (`with sharing` + `WITH USER_MODE` / `Security.stripInaccessible` + modular Trigger Handler Framework + OOP Notification hierarchy + Batch Apex), Lightning Web Components (SLDS), Screen & Record-Triggered Flows with Fault Paths, Approval Processes, Custom Metadata Types, Reports, Dynamic Dashboards, and Visualforce PDF generation. *(Implemented in the demo org with a Peetham & affiliated Indian Temples reference dataset; underlying Salesforce custom schema API names such as `Temple_Connect` / `Temple__c` / `Seva__c` remain stable for deployment compatibility.)*

## Architecture Highlights
- **Multi-Faith Governing Body & Local Branch Hierarchy (`Account`)**: Uses `Account.ParentId` (`Peetham` -> `Temple` Record Types, adaptable to any religious governing trust/diocese -> local parish/temple/institution) demonstrated with `Sri Sringeri Sharada Peetham` (`ORG-SRINGERI`) managing 6 Indian branches (`SRN-BLR`, `SRN-KLD`, `SRN-HYD`, `SRN-SRS`, `SRN-CHN`, `SRN-VNS`). `Expense__c` supports itemized `Expense_Line_Item__c` children via Master-Detail with `Line_Item_Total__c` and `Line_Item_Count__c` Roll-Up Summaries.
- **Temple-Isolated Devotees with Cross-Temple Basic Discovery (`Contact`)**: Each Temple maintains its own `Contact` (`Devotee` Record Type, `AccountId = TempleId`) enforced by unique database composite key `Temple_Mobile_Key__c` (`<Temple_Code>-<10-digit-mobile>`) and `Normalized_Mobile__c`. Staff can look up basic identity across temples (`DevoteeService.searchPeethamDevotees`) while **zero** donations, receipts, expenses, or Seva bookings from other temples are exposed.
- **Role-Separated Multi-Tier Security**:
  - Detached Role branches (`Peetham_Administrator` / `Peetham_Finance_Administrator` separate from `Temple_Administrator` / `Temple_Operations_Staff`).
  - **Peetham Admin (`TC_Peetham_Admin`)**: Creates/edits Temples, initializes sharing groups (`ensureTempleSharingGroup`), and views **aggregate-only** financial metrics (`AnalyticsController.SummaryAggregator`) with **zero access** to individual `Contact`, `Donation__c`, `Donation_Receipt__c`, `Expense__c`, or `Seva_Booking__c` rows.
  - **Temple Admin (`TC_Temple_Admin`)**: Owns day-to-day Temple operations and **employee provisioning** (`assignEmployeeToTemple` + `syncAndVerifyTempleAccess`) strictly for their assigned Temple's Public Group (`TC_Temple_<Code>`), complemented by Permission Set Group `TC_Temple_Operations_PSG` and `TC_Validation_Bypass`.
- **Declarative & Programmatic Automation**:
  - **9 Validation Rules** with `$Permission.TC_Bypass_Validation` bypass support, **Expense Approval Process** (`Expense__c.TC_Expense_Approval`) with record locking and `Draft`/`Submitted`/`Approved`/`Rejected` field updates.
  - **6 Active Flows** with `<faultConnector>` error-logging Tasks (`Log_Flow_Fault`): 4 Record-Triggered Flows (`TC_High_Value_Donation_Audit_Task` driven dynamically by `Temple_Governance_Setting__mdt`, `TC_Expense_Approval_Review_Task`, `TC_Inventory_Low_Stock_Task_Alert`, `TC_Inventory_Low_Stock_Reset`), 1 **Scheduled-Path Flow** (`TC_Seva_Booking_Daily_Reminder`, 1 day prior to Confirmed `Booking_Date__c`), and 1 **Counter Screen Flow** (`TC_Devotee_Counter_Registration_Screen`) embedded in `Temple_Connect_UtilityBar`.
  - **OOP & Trigger Architecture**: `ITempleNotifier` -> `BaseTempleNotifier` -> `TaskTempleNotifier` / `EmailTempleNotifier`; `TriggerHandlerBase` (re-entrancy recursion guard + per-handler bypass + `TempleTriggerConfig` Custom Metadata on/off switch); `LowStockMonitorBatch` (`Database.Batchable<SObject>, Schedulable`).
- **Lightning UX & Analytics**: `Seva_Booking_Record_Page` (Dynamic Forms + `Seva_Booking_Status_Path`), `Temple_Connect_UtilityBar`, Custom Report Types (`Temples_with_Donations`, `Temples_with_Expenses`), Matrix Report (`Donations_Matrix_by_Temple_and_Mode` with Bucket + Summary Formula), Joined Report (`Temple_Finance_Joined`), Cross-Filter Report (`Temples_with_High_Value_Donations`), and Dynamic Dashboard (`Temple_Connect_Executive_Dashboard`).
- **Documentation**: Full Epic A–I implementation documentation, ERD, UML Class Diagram, Object/Field Dictionary, and UAT Suite are in [docs/TempleConnect_Project_Documentation.md](docs/TempleConnect_Project_Documentation.md).

## Deployment & Verification (Salesforce CLI)
```powershell
# 1. Verify Salesforce CLI & login
sf --version
sf org login web --alias temple-dev --set-default

# 2. Deploy all active metadata folders cleanly
sf project deploy start --source-dir force-app/main/default --target-org temple-dev --wait 15

# 3. Run all 21 Apex tests across all local test classes (21/21 Passed, 87% Org-Wide Coverage)
sf apex run test --target-org temple-dev --test-level RunLocalTests --code-coverage --result-format human --wait 15
```
