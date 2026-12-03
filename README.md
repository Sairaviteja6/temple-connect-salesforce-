# Temple Connect

Centralized multi-organization temple management platform built natively on the **Salesforce Platform** using Salesforce DX, Apex (`with sharing`), Lightning Web Components (SLDS), Salesforce Flows, Reports, and Dashboards.

## Multi-Organization Architecture
- **Organizations & Temples (`Account`)**: Supports `Peetham`, `Matha`, `Endowment Department`, `Temple Trust` (`Peetham` Record Type) and `Temple`, `Matha`, `Branch / Centre` (`Temple` Record Type) linked via `ParentId`, with `Relationship_Type__c`, `Verification_Status__c`, `Published_Scale_Note__c`, `Source_URL__c`, and `District__c`.
- **Centralized Devotee CRM (`Contact` + `Temple_Membership__c`)**: One deduplicated `Contact` (`Devotee` Record Type) per known devotee, connected to multiple temples across organizations via `Temple_Membership__c`, with opt-in consent enforcement and separate `Daily_Darshan_Stat__c` for anonymous footfall.
- **Security & Isolation**: `with sharing` Apex controllers, `WITH USER_MODE` / `Security.stripInaccessible`, Role Hierarchy (`Peetham_Administrator` → `Temple_Administrator`), 8 `TC_*` Permission Sets, `TC_*` Custom Permissions, and `TempleSharingService`.

## Implemented Phases (1–7)
1. **Phase 1 — Foundation & Security**: `Account` (`Peetham`, `Temple`), `Contact` (`Devotee` + Duplicate/Matching Rules), `Temple_Membership__c`, Roles, Permission Sets, Sharing Triggers, and Page Layouts (`Account-Peetham Layout`, `Account-Temple Layout`, `Contact-Devotee Layout`).
2. **Phase 2 — Core UI & Devotee CRM**: `Temple_Connect` Lightning App, `peethamDashboard` (multi-organization executive console), `templeDashboard`, `templeManagement`, and `devoteeManagement` (QR/walk-in, CSV import, multi-temple linking).
3. **Phase 3 — Donations & Financials**: `Donation__c`, `Donation_Receipt__c` (sequential `TC-YYYY-XXXXXX` receipts & void audit trail), `Expense__c`, `donationManagement`, `expenseManagement`, plus `TC_High_Value_Donation_Audit_Task` and `TC_Expense_Approval_Review_Task` Flows.
4. **Phase 4 — Sevas, Events & Volunteers**: `Seva__c`, `Seva_Booking__c` (daily slot validation), `Temple_Event__c`, `Event_Registration__c` (capacity & duplicate guards), `Volunteer_Assignment__c`, `sevaManagement`, `eventManagement`.
5. **Phase 5 — Inventory & Communications**: `Inventory_Item__c`, `Stock_Transaction__c` (atomic stock calculation, negative-stock prevention, optional Expense link), `TC_Inventory_Low_Stock_Task_Alert` Flow, `Announcement__c` (consent-aware emails).
6. **Phase 6 — Devotee Self-Service Portal**: `devoteePortal` LWC (`DevoteePortalController`) with Parent Organization & Temple selection, sign-in/registration, Seva booking modal, Event registration modal, online Offering submission with instant official Receipt, and printable receipt preview.
7. **Phase 7 — Consolidated Analytics, Reports & Dashboards**: `reportDashboard` LWC (multi-org comparison, Income & Expenditure statements, CSV export), 6 Salesforce Reports in `Temple_Connect_Reports`, and the 6-widget `Temple_Connect_Executive_Dashboard`.

## Verified Real-World Reference Dataset
- [organizations_register.csv](docs/research/organizations_register.csv): 9 verified Indian organizations (Sringeri Sharada Peetham, Kanchi Kamakoti Peetham, Govardhan Math, Sharada Peeth Dwarka, Jyotirmath, Udupi Ashta Mathas, Sri Ahobila Math, Andhra Pradesh Endowments Department, Odisha Hindu Religious Endowment Commission).
- [temples_register.csv](docs/research/temples_register.csv): 23 verified temples, branches, and Mathas.
- Seed scripts in `scripts/apex/resetAndSeedRealData.apex`.

## Development & Deployment Workflow (Salesforce CLI)
```powershell
# 1. Verify Salesforce CLI
sf --version

# 2. Authorize your Developer Edition org
sf org login web --alias temple-dev --set-default

# 3. Deploy all metadata (264 components)
sf project deploy start --manifest manifest/package.xml --wait 10

# 4. Run all Temple Connect Apex tests with code coverage
sf apex run test --tests TempleServiceTest --tests DevoteeServiceTest --tests FinanceServiceTest --tests TempleOperationsTest --tests TempleSharingTest --code-coverage --result-format human --wait 10
```
