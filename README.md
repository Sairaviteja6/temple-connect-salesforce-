# Temple Connect — Salesforce CRM

A multi-temple CRM built natively on the **Salesforce Platform** using Salesforce DX, Apex (`with sharing` + `USER_MODE` / `Security.stripInaccessible`), Lightning Web Components (SLDS), Record-Triggered Flows, Reports, Dashboards, and Visualforce PDF generation.

## Architecture Highlights
- **Single-Peetham & Multiple Temples Hierarchy (`Account`)**: Uses `Account.ParentId` (`Peetham` -> `Temple` Record Types) with `Sri Sringeri Sharada Peetham` (`ORG-SRINGERI`) managing 6 Indian temples (`SRN-BLR`, `SRN-KLD`, `SRN-HYD`, `SRN-SRS`, `SRN-CHN`, `SRN-VNS`). `Organization_Temple_Relationship__c` is retained for institutional relationship tracking.
- **Temple-Isolated Devotees with Cross-Temple Basic Discovery (`Contact`)**: Each Temple maintains its own `Contact` (`Devotee` Record Type, `AccountId = TempleId`) enforced by unique database composite key `Temple_Mobile_Key__c` (`<Temple_Code>-<10-digit-mobile>`) and `Normalized_Mobile__c`. Via `DevoteeService.searchPeethamDevotees` and `searchDevoteeByMobile`, Temple staff can discover a visiting devotee's basic identity (Name, Mobile, Email, Gotra/Nakshatra) across Peetham temples while **zero** donations, receipts, expenses, or Seva bookings from other temples are ever exposed.
- **Role-Separated Multi-Tier Security**:
  - Detached Role branches (`Peetham_Administrator` / `Peetham_Finance_Administrator` separate from `Temple_Administrator` / `Temple_Operations_Staff`).
  - **Peetham Admin (`TC_Peetham_Admin`)**: Creates/edits Temples, initializes sharing groups (`ensureTempleSharingGroup`), and views **aggregate-only** financial metrics (`AnalyticsController.SummaryAggregator`) with **zero access** to individual `Contact`, `Donation__c`, `Donation_Receipt__c`, `Expense__c`, or `Seva_Booking__c` rows.
  - **Temple Admin (`TC_Temple_Admin`)**: Owns day-to-day Temple operations and **employee provisioning** (`assignEmployeeToTemple` + `syncAndVerifyTempleAccess`) strictly for their assigned Temple's Public Group (`TC_Temple_<Code>`).
- **Manual Counter Donations, Concurrency-Safe Receipts & PDF**: Counter modes (`Cash`, `UPI`, `Card`, `Bank Transfer`), `Receipt_Counter__c` sequential numbering (`TC-YYYY-XXXXXX`), `DonationReceiptPDF` Visualforce PDF export, and audit-enforced receipt voiding (`Void_Requires_Reason`).
- **Simplified Seva & Canonical Stock/Prasadam Accounting**: Employee-operated Sevas (`Requested` -> `Confirmed` -> `Completed` / `Cancelled`) and stock movements (`Purchase`, `Sale` with `Sale_Amount__c`, `Free Distribution`, `Wastage`, `Adjustment` with `Adjustment_Direction__c`) rolled into `Net Operating Surplus = Donations + Paid Seva Fees + Prasadam Sales - Approved/Paid Expenses`.
- **Documentation**: Full Epic A–I implementation documentation is available in [docs/TempleConnect_Project_Documentation.md](docs/TempleConnect_Project_Documentation.md).

## Deployment & Verification (Salesforce CLI)
```powershell
# 1. Verify Salesforce CLI & login
sf --version
sf org login web --alias temple-dev --set-default

# 2. Deploy active metadata folders cleanly
sf project deploy start --source-dir force-app/main/default --target-org temple-dev --wait 10

# 3. Run all 6 Temple Connect Apex test classes (9/9 tests, 76% org-wide coverage)
sf apex run test --tests TempleServiceTest --tests DevoteeServiceTest --tests FinanceServiceTest --tests TempleOperationsTest --tests TempleSharingTest --tests TempleConnectPublicControllerTest --code-coverage --result-format human --target-org temple-dev --wait 10
```
