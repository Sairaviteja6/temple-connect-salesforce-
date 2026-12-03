/**
 * @description Service class for recording Donations, generating sequential Receipts,
 *              and computing daily, monthly, and yearly financial summaries.
 */
public with sharing class DonationService {
    public class DonationInput {
        @AuraEnabled public Id templeId { get; set; }
        @AuraEnabled public Id devoteeId { get; set; }
        @AuraEnabled public Boolean isAnonymous { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public String paymentMode { get; set; }
        @AuraEnabled public String referenceNumber { get; set; }
        @AuraEnabled public String purpose { get; set; }
        @AuraEnabled public String remarks { get; set; }
        @AuraEnabled public String initialStatus { get; set; }
        @AuraEnabled public String gatewayName { get; set; }
    }

    public class DonationRecordResult {
        @AuraEnabled public Id donationId;
        @AuraEnabled public Id receiptId;
        @AuraEnabled public String receiptNumber;
        @AuraEnabled public String donationNumber;
    }

    public class DonationRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String donationNumber;
        @AuraEnabled public Id templeId;
        @AuraEnabled public String templeName;
        @AuraEnabled public Id devoteeId;
        @AuraEnabled public String donorName;
        @AuraEnabled public DateTime donationDate;
        @AuraEnabled public Decimal amount;
        @AuraEnabled public String paymentMode;
        @AuraEnabled public String referenceNumber;
        @AuraEnabled public String purpose;
        @AuraEnabled public String status;
        @AuraEnabled public Id receiptId;
        @AuraEnabled public String receiptNumber;
        @AuraEnabled public String receiptStatus;
    }

    public class FinancialSummary {
        @AuraEnabled public Decimal todayDonations = 0;
        @AuraEnabled public Decimal monthDonations = 0;
        @AuraEnabled public Decimal yearDonations = 0;
        @AuraEnabled public Decimal totalDonations = 0;
        @AuraEnabled public Decimal totalExpenses = 0;
        @AuraEnabled public Decimal netBalance = 0;
    }

    public class BreakdownItem {
        @AuraEnabled public String label;
        @AuraEnabled public Decimal amount = 0;
        @AuraEnabled public Integer recordCount = 0;
    }

    public class IncomeExpenditureStatement {
        @AuraEnabled public Decimal totalIncome = 0;
        @AuraEnabled public Decimal totalExpenditure = 0;
        @AuraEnabled public Decimal netSurplus = 0;
        @AuraEnabled public List<BreakdownItem> incomeByPurpose = new List<BreakdownItem>();
        @AuraEnabled public List<BreakdownItem> incomeByMode = new List<BreakdownItem>();
        @AuraEnabled public List<BreakdownItem> expenseByCategory = new List<BreakdownItem>();
    }

    public class ReceiptPrintData {
        @AuraEnabled public Id receiptId { get; set; }
        @AuraEnabled public String receiptNumber { get; set; }
        @AuraEnabled public Date receiptDate { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String templeName { get; set; }
        @AuraEnabled public String templeCode { get; set; }
        @AuraEnabled public String peethamName { get; set; }
        @AuraEnabled public String templeAddress { get; set; }
        @AuraEnabled public String donorName { get; set; }
        @AuraEnabled public String devoteeCode { get; set; }
        @AuraEnabled public String donorEmail { get; set; }
        @AuraEnabled public String paymentMode { get; set; }
        @AuraEnabled public String referenceNumber { get; set; }
        @AuraEnabled public String purpose { get; set; }
        @AuraEnabled public String issuedByName { get; set; }
    }

    /**
     * @description Records a donation and automatically generates an official Donation Receipt.
     */
    @AuraEnabled
    public static DonationRecordResult recordDonationAndGenerateReceipt(DonationInput input) {
        if (!FeatureManagement.checkPermission('TC_Manage_Financials')) {
            throw new AuraHandledException('You do not have permission to record donations.');
        }
        if (input == null || input.templeId == null || input.amount == null || input.amount <= 0) {
            throw new AuraHandledException('Valid Temple and positive Donation Amount are required.');
        }
        Boolean anon = input.isAnonymous == true;
        if (!anon && input.devoteeId == null) {
            throw new AuraHandledException('Select a Devotee or mark the donation as Anonymous / Hundi.');
        }

        List<Account> temples = [
            SELECT Id, Temple_Code__c
            FROM Account
            WHERE Id = :input.templeId AND RecordType.DeveloperName = 'Temple'
            WITH USER_MODE
            LIMIT 1
        ];
        if (temples.isEmpty()) {
            throw new AuraHandledException('Target Temple is invalid or inaccessible.');
        }
        TempleSharingService.assertTempleAccess(input.templeId);

        String effStatus = String.isBlank(input.initialStatus) ? 'Recorded' : input.initialStatus;
        Boolean issueNow = (effStatus == 'Recorded' || effStatus == 'Verified');

        Donation__c donation = new Donation__c(
            Temple__c = input.templeId,
            Devotee__c = anon ? null : input.devoteeId,
            Is_Anonymous__c = anon,
            Donation_Date__c = System.now(),
            Amount__c = input.amount,
            Payment_Mode__c = String.isBlank(input.paymentMode) ? 'Cash' : input.paymentMode,
            Reference_Number__c = input.referenceNumber,
            Donation_Purpose__c = String.isBlank(input.purpose) ? 'General Hundi' : input.purpose,
            Status__c = effStatus,
            Receipt_Generated__c = issueNow,
            Remarks__c = input.remarks
        );

        SObjectAccessDecision donDecision = Security.stripInaccessible(
            AccessType.CREATABLE,
            new List<Donation__c>{ donation }
        );
        insert donDecision.getRecords();
        Id donationId = donDecision.getRecords()[0].Id;

        Donation__c insertedDon = [
            SELECT Id, Name
            FROM Donation__c
            WHERE Id = :donationId
            WITH USER_MODE
            LIMIT 1
        ];

        DonationRecordResult result = new DonationRecordResult();
        result.donationId = donationId;
        result.donationNumber = insertedDon.Name;

        if (!issueNow) {
            Payment_Transaction__c ptx = new Payment_Transaction__c(
                Donation__c = donationId,
                Gateway_Name__c = String.isBlank(input.gatewayName) ? 'Manual / Gateway Pending' : input.gatewayName,
                Payment_Status__c = effStatus == 'Failed' ? 'Failed' : 'Pending',
                Transaction_Amount__c = input.amount,
                Payment_Reference__c = input.referenceNumber
            );
            SObjectAccessDecision ptxDec = Security.stripInaccessible(AccessType.CREATABLE, new List<Payment_Transaction__c>{ ptx });
            insert ptxDec.getRecords();
            return result;
        }

        String receiptNumber = generateNextReceiptNumber();
        Donation_Receipt__c receipt = new Donation_Receipt__c(
            Receipt_Number__c = receiptNumber,
            Donation__c = donationId,
            Temple__c = input.templeId,
            Devotee__c = anon ? null : input.devoteeId,
            Receipt_Date__c = Date.today(),
            Amount__c = input.amount,
            Issued_By__c = UserInfo.getUserId(),
            Status__c = 'Issued'
        );

        SObjectAccessDecision rcptDecision = Security.stripInaccessible(
            AccessType.CREATABLE,
            new List<Donation_Receipt__c>{ receipt }
        );
        insert rcptDecision.getRecords();
        TempleSharingService.shareByTemple(rcptDecision.getRecords(), 'Donation_Receipt__Share', 'Temple__c');

        result.receiptId = rcptDecision.getRecords()[0].Id;
        result.receiptNumber = receiptNumber;
        return result;
    }

    /**
     * @description Confirms a Pending/Initiated online donation payment and issues a unique official receipt.
     */
    @AuraEnabled
    public static DonationRecordResult confirmPaymentAndIssueReceipt(
        Id donationId,
        String gatewayName,
        String gatewayTxId,
        String paymentReference
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Financials')) {
            throw new AuraHandledException('You do not have permission to confirm donation payments.');
        }
        if (donationId == null) {
            throw new AuraHandledException('Donation ID is required.');
        }

        List<Donation__c> donations = [
            SELECT Id, Name, Temple__c, Devotee__c, Is_Anonymous__c, Amount__c, Status__c, Receipt_Generated__c
            FROM Donation__c
            WHERE Id = :donationId
            WITH USER_MODE
            LIMIT 1
        ];
        if (donations.isEmpty()) {
            throw new AuraHandledException('Donation not found or inaccessible.');
        }
        Donation__c don = donations[0];

        List<Donation_Receipt__c> existingIssued = [
            SELECT Id, Receipt_Number__c
            FROM Donation_Receipt__c
            WHERE Donation__c = :donationId AND Status__c = 'Issued'
            WITH USER_MODE
            LIMIT 1
        ];
        if (!existingIssued.isEmpty()) {
            throw new AuraHandledException('An active receipt has already been issued for this donation.');
        }

        List<Payment_Transaction__c> ptxs = [
            SELECT Id, Payment_Status__c
            FROM Payment_Transaction__c
            WHERE Donation__c = :donationId
            WITH USER_MODE
            LIMIT 1
        ];
        Payment_Transaction__c ptx = ptxs.isEmpty() ? new Payment_Transaction__c(Donation__c = donationId, Transaction_Amount__c = don.Amount__c) : ptxs[0];
        if (!String.isBlank(gatewayName)) ptx.Gateway_Name__c = gatewayName;
        if (!String.isBlank(gatewayTxId)) ptx.Gateway_Transaction_ID__c = gatewayTxId;
        if (!String.isBlank(paymentReference)) ptx.Payment_Reference__c = paymentReference;
        ptx.Payment_Status__c = 'Captured';
        ptx.Verified_At__c = System.now();
        if (ptx.Id == null) {
            SObjectAccessDecision pIns = Security.stripInaccessible(AccessType.CREATABLE, new List<Payment_Transaction__c>{ ptx });
            insert pIns.getRecords();
        } else {
            SObjectAccessDecision pUpd = Security.stripInaccessible(AccessType.UPDATABLE, new List<Payment_Transaction__c>{ ptx });
            update pUpd.getRecords();
        }

        Donation__c donUpd = new Donation__c(
            Id = don.Id,
            Status__c = 'Recorded',
            Receipt_Generated__c = true,
            Reference_Number__c = paymentReference
        );
        SObjectAccessDecision dUpdDec = Security.stripInaccessible(AccessType.UPDATABLE, new List<Donation__c>{ donUpd });
        update dUpdDec.getRecords();

        String receiptNumber = generateNextReceiptNumber();
        Donation_Receipt__c receipt = new Donation_Receipt__c(
            Receipt_Number__c = receiptNumber,
            Donation__c = don.Id,
            Temple__c = don.Temple__c,
            Devotee__c = don.Is_Anonymous__c ? null : don.Devotee__c,
            Receipt_Date__c = Date.today(),
            Amount__c = don.Amount__c,
            Issued_By__c = UserInfo.getUserId(),
            Status__c = 'Issued'
        );
        SObjectAccessDecision rDec = Security.stripInaccessible(AccessType.CREATABLE, new List<Donation_Receipt__c>{ receipt });
        insert rDec.getRecords();

        DonationRecordResult res = new DonationRecordResult();
        res.donationId = don.Id;
        res.donationNumber = don.Name;
        res.receiptId = rDec.getRecords()[0].Id;
        res.receiptNumber = receiptNumber;
        return res;
    }

    /**
     * @description Lists donations filtered optionally by Temple and Date range.
     */
    @AuraEnabled(cacheable=true)
    public static List<DonationRow> getDonations(Id templeId, Date startDate, Date endDate) {
        String baseQuery =
            'SELECT Id, Name, Temple__c, Temple__r.Name, Devotee__c, Devotee__r.Name, Is_Anonymous__c, ' +
            'Donation_Date__c, Amount__c, Payment_Mode__c, Reference_Number__c, Donation_Purpose__c, Status__c ' +
            'FROM Donation__c WHERE Id != null';

        if (templeId != null) {
            baseQuery += ' AND Temple__c = :templeId';
        }
        if (startDate != null) {
            DateTime startDt = DateTime.newInstance(startDate, Time.newInstance(0, 0, 0, 0));
            baseQuery += ' AND Donation_Date__c >= :startDt';
        }
        if (endDate != null) {
            DateTime endDt = DateTime.newInstance(endDate, Time.newInstance(23, 59, 59, 999));
            baseQuery += ' AND Donation_Date__c <= :endDt';
        }
        baseQuery += ' WITH USER_MODE ORDER BY Donation_Date__c DESC LIMIT 200';

        List<Donation__c> donations = Database.query(baseQuery);
        Set<Id> donationIds = new Set<Id>();
        for (Donation__c d : donations) {
            donationIds.add(d.Id);
        }

        Map<Id, Donation_Receipt__c> receiptByDonation = new Map<Id, Donation_Receipt__c>();
        if (!donationIds.isEmpty()) {
            for (Donation_Receipt__c r : [
                SELECT Id, Donation__c, Receipt_Number__c, Status__c
                FROM Donation_Receipt__c
                WHERE Donation__c IN :donationIds
                WITH USER_MODE
                ORDER BY CreatedDate DESC
            ]) {
                if (!receiptByDonation.containsKey(r.Donation__c)) {
                    receiptByDonation.put(r.Donation__c, r);
                }
            }
        }

        List<DonationRow> rows = new List<DonationRow>();
        for (Donation__c d : donations) {
            DonationRow row = new DonationRow();
            row.id = d.Id;
            row.donationNumber = d.Name;
            row.templeId = d.Temple__c;
            row.templeName = d.Temple__r != null ? d.Temple__r.Name : '';
            row.devoteeId = d.Devotee__c;
            row.donorName = d.Is_Anonymous__c ? 'Anonymous / Hundi' : (d.Devotee__r != null ? d.Devotee__r.Name : '');
            row.donationDate = d.Donation_Date__c;
            row.amount = d.Amount__c;
            row.paymentMode = d.Payment_Mode__c;
            row.referenceNumber = d.Reference_Number__c;
            row.purpose = d.Donation_Purpose__c;
            row.status = d.Status__c;

            Donation_Receipt__c rcpt = receiptByDonation.get(d.Id);
            if (rcpt != null) {
                row.receiptId = rcpt.Id;
                row.receiptNumber = rcpt.Receipt_Number__c;
                row.receiptStatus = rcpt.Status__c;
            }
            rows.add(row);
        }
        return rows;
    }

    /**
     * @description Computes Today, Month-to-Date, Year-to-Date Donations and Total Expenses / Net Balance.
     */
    @AuraEnabled(cacheable=true)
    public static FinancialSummary getFinancialSummary(Id templeId) {
        FinancialSummary summary = new FinancialSummary();
        Date today = Date.today();
        DateTime startOfToday = DateTime.newInstance(today, Time.newInstance(0, 0, 0, 0));
        DateTime startOfMonth = DateTime.newInstance(today.toStartOfMonth(), Time.newInstance(0, 0, 0, 0));
        DateTime startOfYear = DateTime.newInstance(Date.newInstance(today.year(), 1, 1), Time.newInstance(0, 0, 0, 0));

        List<Donation__c> donations = templeId != null
            ? [
                SELECT Amount__c, Donation_Date__c
                FROM Donation__c
                WHERE Temple__c = :templeId AND Status__c IN ('Recorded', 'Verified')
                WITH USER_MODE
            ]
            : [
                SELECT Amount__c, Donation_Date__c
                FROM Donation__c
                WHERE Status__c IN ('Recorded', 'Verified')
                WITH USER_MODE
            ];

        for (Donation__c d : donations) {
            Decimal amt = d.Amount__c != null ? d.Amount__c : 0;
            summary.totalDonations += amt;
            if (d.Donation_Date__c >= startOfYear) {
                summary.yearDonations += amt;
            }
            if (d.Donation_Date__c >= startOfMonth) {
                summary.monthDonations += amt;
            }
            if (d.Donation_Date__c >= startOfToday) {
                summary.todayDonations += amt;
            }
        }

        List<AggregateResult> expAgg = templeId != null
            ? [
                SELECT SUM(Amount__c) totalAmt
                FROM Expense__c
                WHERE Temple__c = :templeId AND Approval_Status__c IN ('Approved', 'Paid')
                WITH USER_MODE
            ]
            : [
                SELECT SUM(Amount__c) totalAmt
                FROM Expense__c
                WHERE Approval_Status__c IN ('Approved', 'Paid')
                WITH USER_MODE
            ];

        if (!expAgg.isEmpty() && expAgg[0].get('totalAmt') != null) {
            summary.totalExpenses = (Decimal) expAgg[0].get('totalAmt');
        }
        summary.netBalance = summary.totalDonations - summary.totalExpenses;
        return summary;
    }

    /**
     * @description Generates grouped Income & Expenditure statement for a Temple or entire Organization.
     */
    @AuraEnabled(cacheable=true)
    public static IncomeExpenditureStatement getIncomeExpenditureStatement(Id templeId, Date startDate, Date endDate) {
        return getIncomeExpenditureStatementByOrg(null, templeId, startDate, endDate);
    }

    /**
     * @description Generates grouped Income & Expenditure statement filtered optionally by Parent Organization and/or Temple.
     */
    @AuraEnabled(cacheable=true)
    public static IncomeExpenditureStatement getIncomeExpenditureStatementByOrg(Id organizationId, Id templeId, Date startDate, Date endDate) {
        IncomeExpenditureStatement stmt = new IncomeExpenditureStatement();
        Date effStart = startDate != null ? startDate : Date.newInstance(Date.today().year(), 1, 1);
        Date effEnd = endDate != null ? endDate : Date.today();
        DateTime startDt = DateTime.newInstance(effStart, Time.newInstance(0, 0, 0, 0));
        DateTime endDt = DateTime.newInstance(effEnd, Time.newInstance(23, 59, 59, 999));

        String donQuery =
            'SELECT Donation_Purpose__c, Payment_Mode__c, Amount__c ' +
            'FROM Donation__c WHERE Status__c IN (\'Recorded\', \'Verified\') ' +
            'AND Donation_Date__c >= :startDt AND Donation_Date__c <= :endDt';
        if (templeId != null) {
            donQuery += ' AND Temple__c = :templeId';
        } else if (organizationId != null) {
            donQuery += ' AND Temple__r.ParentId = :organizationId';
        }
        donQuery += ' WITH USER_MODE';

        Map<String, BreakdownItem> byPurpose = new Map<String, BreakdownItem>();
        Map<String, BreakdownItem> byMode = new Map<String, BreakdownItem>();
        for (Donation__c d : (List<Donation__c>) Database.query(donQuery)) {
            Decimal amt = d.Amount__c != null ? d.Amount__c : 0;
            stmt.totalIncome += amt;

            String pKey = String.isBlank(d.Donation_Purpose__c) ? 'Other' : d.Donation_Purpose__c;
            BreakdownItem pItem = byPurpose.containsKey(pKey) ? byPurpose.get(pKey) : new BreakdownItem();
            pItem.label = pKey;
            pItem.amount += amt;
            pItem.recordCount++;
            byPurpose.put(pKey, pItem);

            String mKey = String.isBlank(d.Payment_Mode__c) ? 'Other' : d.Payment_Mode__c;
            BreakdownItem mItem = byMode.containsKey(mKey) ? byMode.get(mKey) : new BreakdownItem();
            mItem.label = mKey;
            mItem.amount += amt;
            mItem.recordCount++;
            byMode.put(mKey, mItem);
        }

        String expQuery =
            'SELECT Expense_Category__c, Amount__c ' +
            'FROM Expense__c WHERE Approval_Status__c IN (\'Approved\', \'Paid\') ' +
            'AND Expense_Date__c >= :effStart AND Expense_Date__c <= :effEnd';
        if (templeId != null) {
            expQuery += ' AND Temple__c = :templeId';
        } else if (organizationId != null) {
            expQuery += ' AND Temple__r.ParentId = :organizationId';
        }
        expQuery += ' WITH USER_MODE';

        Map<String, BreakdownItem> byCat = new Map<String, BreakdownItem>();
        for (Expense__c e : (List<Expense__c>) Database.query(expQuery)) {
            Decimal amt = e.Amount__c != null ? e.Amount__c : 0;
            stmt.totalExpenditure += amt;

            String cKey = String.isBlank(e.Expense_Category__c) ? 'Other' : e.Expense_Category__c;
            BreakdownItem cItem = byCat.containsKey(cKey) ? byCat.get(cKey) : new BreakdownItem();
            cItem.label = cKey;
            cItem.amount += amt;
            cItem.recordCount++;
            byCat.put(cKey, cItem);
        }

        stmt.incomeByPurpose.addAll(byPurpose.values());
        stmt.incomeByMode.addAll(byMode.values());
        stmt.expenseByCategory.addAll(byCat.values());
        stmt.netSurplus = stmt.totalIncome - stmt.totalExpenditure;
        return stmt;
    }

    /**
     * @description Retrieves complete data for printing/viewing an official Donation Receipt.
     */
    @AuraEnabled(cacheable=true)
    public static ReceiptPrintData getReceiptDetails(Id receiptId) {
        if (receiptId == null) {
            throw new AuraHandledException('Receipt ID is required.');
        }
        if (!Schema.sObjectType.Donation_Receipt__c.isAccessible()) {
            throw new AuraHandledException('You do not have permission to access donation receipts.');
        }

        List<Donation_Receipt__c> receipts = [
            SELECT Id, Receipt_Number__c, Receipt_Date__c, Amount__c, Status__c,
                   Temple__r.Name, Temple__r.Temple_Code__c, Temple__r.Parent.Name,
                   Temple__r.BillingStreet, Temple__r.BillingCity, Temple__r.BillingState, Temple__r.BillingPostalCode,
                   Devotee__r.Name, Devotee__r.Devotee_Code__c, Devotee__r.Email,
                   Donation__r.Payment_Mode__c, Donation__r.Reference_Number__c, Donation__r.Donation_Purpose__c,
                   Donation__r.Is_Anonymous__c, Issued_By__r.Name
            FROM Donation_Receipt__c
            WHERE Id = :receiptId
            WITH USER_MODE
            LIMIT 1
        ];
        if (receipts.isEmpty()) {
            throw new AuraHandledException('Receipt not found or inaccessible.');
        }

        Donation_Receipt__c r = receipts[0];
        ReceiptPrintData data = new ReceiptPrintData();
        data.receiptId = r.Id;
        data.receiptNumber = r.Receipt_Number__c;
        data.receiptDate = r.Receipt_Date__c;
        data.amount = r.Amount__c;
        data.status = r.Status__c;
        data.templeName = r.Temple__r != null ? r.Temple__r.Name : '';
        data.templeCode = r.Temple__r != null ? r.Temple__r.Temple_Code__c : '';
        data.peethamName = (r.Temple__r != null && r.Temple__r.Parent != null) ? r.Temple__r.Parent.Name : '';
        data.templeAddress = r.Temple__r != null
            ? String.join(
                filterBlank(new List<String>{
                    r.Temple__r.BillingStreet, r.Temple__r.BillingCity, r.Temple__r.BillingState, r.Temple__r.BillingPostalCode
                }),
                ', '
            )
            : '';
        data.donorName = (r.Donation__r != null && r.Donation__r.Is_Anonymous__c)
            ? 'Anonymous / Hundi Donor'
            : (r.Devotee__r != null ? r.Devotee__r.Name : 'Donor');
        data.devoteeCode = r.Devotee__r != null ? r.Devotee__r.Devotee_Code__c : '';
        data.donorEmail = r.Devotee__r != null ? r.Devotee__r.Email : '';
        data.paymentMode = r.Donation__r != null ? r.Donation__r.Payment_Mode__c : '';
        data.referenceNumber = r.Donation__r != null ? r.Donation__r.Reference_Number__c : '';
        data.purpose = r.Donation__r != null ? r.Donation__r.Donation_Purpose__c : '';
        data.issuedByName = r.Issued_By__r != null ? r.Issued_By__r.Name : '';
        return data;
    }

    /**
     * @description Voids an issued receipt with a mandatory audit reason.
     */
    @AuraEnabled
    public static void voidReceipt(Id receiptId, String reason) {
        if (!FeatureManagement.checkPermission('TC_Manage_Financials')) {
            throw new AuraHandledException('You do not have permission to void receipts.');
        }
        if (receiptId == null || String.isBlank(reason)) {
            throw new AuraHandledException('Receipt ID and Void Reason are required.');
        }

        List<Donation_Receipt__c> receipts = [
            SELECT Id, Donation__c, Status__c
            FROM Donation_Receipt__c
            WHERE Id = :receiptId
            WITH USER_MODE
            LIMIT 1
        ];
        if (receipts.isEmpty()) {
            throw new AuraHandledException('Receipt not found or inaccessible.');
        }

        Donation_Receipt__c toUpdate = new Donation_Receipt__c(
            Id = receipts[0].Id,
            Status__c = 'Voided',
            Void_Reason__c = reason.trim()
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.UPDATABLE, new List<Donation_Receipt__c>{ toUpdate });
        update dec.getRecords();

        if (receipts[0].Donation__c != null) {
            Donation__c donUpdate = new Donation__c(Id = receipts[0].Donation__c, Status__c = 'Cancelled');
            SObjectAccessDecision donDec = Security.stripInaccessible(AccessType.UPDATABLE, new List<Donation__c>{ donUpdate });
            update donDec.getRecords();
        }
    }

    private static String generateNextReceiptNumber() {
        return new ReceiptCounterHelper().nextReceiptNumber();
    }

    private without sharing class ReceiptCounterHelper {
        public String nextReceiptNumber() {
            String yearStr = String.valueOf(Date.today().year());
            String yearPrefix = 'TC-' + yearStr + '-';
            String likePattern = yearPrefix + '%';

            List<Receipt_Counter__c> counters = [
                SELECT Id, Last_Sequence__c
                FROM Receipt_Counter__c
                WHERE Counter_Year__c = :yearStr
                LIMIT 1
                FOR UPDATE
            ];

            Receipt_Counter__c counter;
            if (counters.isEmpty()) {
                Integer maxExisting = 0;
                List<Donation_Receipt__c> latest = [
                    SELECT Receipt_Number__c
                    FROM Donation_Receipt__c
                    WHERE Receipt_Number__c LIKE :likePattern
                    ORDER BY Receipt_Number__c DESC
                    LIMIT 1
                ];
                if (!latest.isEmpty() && latest[0].Receipt_Number__c != null) {
                    String suffix = latest[0].Receipt_Number__c.substringAfter(yearPrefix);
                    if (suffix.isNumeric()) {
                        maxExisting = Integer.valueOf(suffix);
                    }
                }
                counter = new Receipt_Counter__c(
                    Name = yearStr,
                    Counter_Year__c = yearStr,
                    Last_Sequence__c = maxExisting
                );
                insert counter;
                counter = [
                    SELECT Id, Last_Sequence__c
                    FROM Receipt_Counter__c
                    WHERE Id = :counter.Id
                    LIMIT 1
                    FOR UPDATE
                ];
            } else {
                counter = counters[0];
            }

            Integer nextSeq = (counter.Last_Sequence__c != null ? Integer.valueOf(counter.Last_Sequence__c) : 0) + 1;
            counter.Last_Sequence__c = nextSeq;
            update counter;

            return yearPrefix + String.valueOf(nextSeq).leftPad(6, '0');
        }
    }

    private static List<String> filterBlank(List<String> parts) {
        List<String> out = new List<String>();
        for (String p : parts) {
            if (!String.isBlank(p)) {
                out.add(p);
            }
        }
        return out;
    }
}
