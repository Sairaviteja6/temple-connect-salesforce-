/**
 * @description Service class for recording manual Donations, issuing concurrency-safe sequential
 *              Receipts, computing Temple financial summaries, and generating Statements.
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
        @AuraEnabled public Decimal totalSevaFees = 0;
        @AuraEnabled public Decimal totalPrasadamSales = 0;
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
     * @description Records a manual donation for an authorized Temple and issues an official Receipt.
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

        if (!anon) {
            List<Contact> matchingContacts = [
                SELECT Id, AccountId
                FROM Contact
                WHERE Id = :input.devoteeId AND AccountId = :input.templeId
                WITH USER_MODE
                LIMIT 1
            ];
            if (matchingContacts.isEmpty()) {
                throw new AuraHandledException('Selected Devotee does not belong to the target Temple.');
            }
        }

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
     * @description Retained for legacy confirmation compatibility; ensures receipt sharing matches temple rules.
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
        TempleSharingService.assertTempleAccess(don.Temple__c);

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
        TempleSharingService.shareByTemple(rDec.getRecords(), 'Donation_Receipt__Share', 'Temple__c');

        DonationRecordResult res = new DonationRecordResult();
        res.donationId = don.Id;
        res.donationNumber = don.Name;
        res.receiptId = rDec.getRecords()[0].Id;
        res.receiptNumber = receiptNumber;
        return res;
    }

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
     * @description Computes Temple Financial Summary using Net Operating Surplus =
     *              Donations + Paid Seva Fees + Prasadam Sales - Expenses.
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
            if (d.Donation_Date__c >= startOfYear) summary.yearDonations += amt;
            if (d.Donation_Date__c >= startOfMonth) summary.monthDonations += amt;
            if (d.Donation_Date__c >= startOfToday) summary.todayDonations += amt;
        }

        if (Schema.sObjectType.Seva_Booking__c.isAccessible()) {
            List<AggregateResult> sevaAgg = templeId != null
                ? [
                    SELECT SUM(Total_Amount__c) totalAmt
                    FROM Seva_Booking__c
                    WHERE Temple__c = :templeId AND Status__c IN ('Confirmed', 'Completed')
                    WITH USER_MODE
                ]
                : [
                    SELECT SUM(Total_Amount__c) totalAmt
                    FROM Seva_Booking__c
                    WHERE Status__c IN ('Confirmed', 'Completed')
                    WITH USER_MODE
                ];
            if (!sevaAgg.isEmpty() && sevaAgg[0].get('totalAmt') != null) {
                summary.totalSevaFees = (Decimal) sevaAgg[0].get('totalAmt');
            }
        }

        if (Schema.sObjectType.Stock_Transaction__c.isAccessible()) {
            List<AggregateResult> saleAgg = templeId != null
                ? [
                    SELECT SUM(Sale_Amount__c) totalAmt
                    FROM Stock_Transaction__c
                    WHERE Temple__c = :templeId AND Transaction_Type__c = 'Sale'
                    WITH USER_MODE
                ]
                : [
                    SELECT SUM(Sale_Amount__c) totalAmt
                    FROM Stock_Transaction__c
                    WHERE Transaction_Type__c = 'Sale'
                    WITH USER_MODE
                ];
            if (!saleAgg.isEmpty() && saleAgg[0].get('totalAmt') != null) {
                summary.totalPrasadamSales = (Decimal) saleAgg[0].get('totalAmt');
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

        summary.netBalance = (summary.totalDonations + summary.totalSevaFees + summary.totalPrasadamSales) - summary.totalExpenses;
        return summary;
    }

    @AuraEnabled(cacheable=true)
    public static IncomeExpenditureStatement getIncomeExpenditureStatement(Id templeId, Date startDate, Date endDate) {
        return getIncomeExpenditureStatementByOrg(null, templeId, startDate, endDate);
    }

    /**
     * @description Generates grouped Income & Expenditure statement for an accessible Temple (includes
     *              Donations + Paid Seva Fees + Prasadam Sales - Approved/Paid Expenses without double-counting).
     */
    @AuraEnabled(cacheable=true)
    public static IncomeExpenditureStatement getIncomeExpenditureStatementByOrg(Id organizationId, Id templeId, Date startDate, Date endDate) {
        if ((FeatureManagement.checkPermission('TC_Access_Peetham_Command')
                || FeatureManagement.checkPermission('TC_View_Consolidated_Reports'))
                && templeId == null
                && !Schema.sObjectType.Donation__c.isAccessible()) {
            return AnalyticsController.getPeethamIncomeExpenditureStatement(organizationId, startDate, endDate);
        }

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
            addBreakdown(byPurpose, pKey, amt);

            String mKey = String.isBlank(d.Payment_Mode__c) ? 'Other' : d.Payment_Mode__c;
            addBreakdown(byMode, mKey, amt);
        }

        if (Schema.sObjectType.Seva_Booking__c.isAccessible()) {
            String sevaQ =
                'SELECT Total_Amount__c FROM Seva_Booking__c ' +
                'WHERE Status__c IN (\'Confirmed\', \'Completed\') AND Booking_Date__c >= :effStart AND Booking_Date__c <= :effEnd';
            if (templeId != null) {
                sevaQ += ' AND Temple__c = :templeId';
            } else if (organizationId != null) {
                sevaQ += ' AND Temple__r.ParentId = :organizationId';
            }
            sevaQ += ' WITH USER_MODE';
            for (Seva_Booking__c sb : (List<Seva_Booking__c>) Database.query(sevaQ)) {
                Decimal amt = sb.Total_Amount__c != null ? sb.Total_Amount__c : 0;
                if (amt > 0) {
                    stmt.totalIncome += amt;
                    addBreakdown(byPurpose, 'Paid Seva Fees', amt);
                }
            }
        }

        if (Schema.sObjectType.Stock_Transaction__c.isAccessible()) {
            String saleQ =
                'SELECT Sale_Amount__c FROM Stock_Transaction__c ' +
                'WHERE Transaction_Type__c = \'Sale\' AND Transaction_Date__c >= :startDt AND Transaction_Date__c <= :endDt';
            if (templeId != null) {
                saleQ += ' AND Temple__c = :templeId';
            } else if (organizationId != null) {
                saleQ += ' AND Temple__r.ParentId = :organizationId';
            }
            saleQ += ' WITH USER_MODE';
            for (Stock_Transaction__c st : (List<Stock_Transaction__c>) Database.query(saleQ)) {
                Decimal amt = st.Sale_Amount__c != null ? st.Sale_Amount__c : 0;
                if (amt > 0) {
                    stmt.totalIncome += amt;
                    addBreakdown(byPurpose, 'Prasadam Sales', amt);
                }
            }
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
            addBreakdown(byCat, cKey, amt);
        }

        stmt.incomeByPurpose.addAll(byPurpose.values());
        stmt.incomeByMode.addAll(byMode.values());
        stmt.expenseByCategory.addAll(byCat.values());
        stmt.netSurplus = stmt.totalIncome - stmt.totalExpenditure;
        return stmt;
    }

    private static void addBreakdown(Map<String, BreakdownItem> targetMap, String key, Decimal amt) {
        BreakdownItem item = targetMap.containsKey(key) ? targetMap.get(key) : new BreakdownItem();
        item.label = key;
        item.amount += amt;
        item.recordCount++;
        targetMap.put(key, item);
    }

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
