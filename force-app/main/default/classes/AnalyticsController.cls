/**
 * @description Role-aware Analytics Controller.
 *              - Peetham Admin / Peetham Finance Admin receive strictly aggregated temple-level financial
 *                summaries (Donations + Paid Seva Fees + Prasadam Sales - Expenses) via a tightly guarded
 *                SummaryAggregator without ever exposing Contact names, mobiles, counts, or raw rows.
 *              - Temple users with TC_Manage_Financials receive metrics strictly for their shared Temples.
 */
public with sharing class AnalyticsController {
    public class TempleComparisonRow {
        @AuraEnabled public Id templeId;
        @AuraEnabled public String templeName;
        @AuraEnabled public String templeCode;
        @AuraEnabled public Id parentOrgId;
        @AuraEnabled public String parentOrgName;
        @AuraEnabled public String relationshipType;
        @AuraEnabled public String verificationStatus;
        @AuraEnabled public Decimal donations = 0;
        @AuraEnabled public Decimal sevaRevenue = 0;
        @AuraEnabled public Decimal prasadamSales = 0;
        @AuraEnabled public Decimal expenses = 0;
        @AuraEnabled public Decimal netBalance = 0;
        @AuraEnabled public Integer sevaBookings = 0;
        @AuraEnabled public Integer lowStockItems = 0;
    }

    public class ConsolidatedAnalytics {
        @AuraEnabled public Decimal totalDonations = 0;
        @AuraEnabled public Decimal totalSevaRevenue = 0;
        @AuraEnabled public Decimal totalPrasadamSales = 0;
        @AuraEnabled public Decimal totalExpenses = 0;
        @AuraEnabled public Decimal netBalance = 0;
        @AuraEnabled public Integer totalSevaBookings = 0;
        @AuraEnabled public Integer totalLowStockItems = 0;
        @AuraEnabled public Integer pendingApprovalsCount = 0;
        @AuraEnabled public String datePreset = 'ALL';
        @AuraEnabled public Boolean isAggregateOnlyView = false;
        @AuraEnabled public List<TempleComparisonRow> templeBreakdown = new List<TempleComparisonRow>();
    }

    @AuraEnabled(cacheable=true)
    public static ConsolidatedAnalytics getConsolidatedAnalytics() {
        return getConsolidatedAnalyticsFiltered(null, 'ALL');
    }

    @AuraEnabled(cacheable=true)
    public static ConsolidatedAnalytics getConsolidatedAnalyticsByOrg(Id organizationId) {
        return getConsolidatedAnalyticsFiltered(organizationId, 'ALL');
    }

    @AuraEnabled(cacheable=true)
    public static ConsolidatedAnalytics getConsolidatedAnalyticsFiltered(Id organizationId, String datePreset) {
        Boolean isPeethamSummaryUser = FeatureManagement.checkPermission('TC_Access_Peetham_Command')
            || FeatureManagement.checkPermission('TC_View_Consolidated_Reports');
        Boolean isTempleFinanceUser = FeatureManagement.checkPermission('TC_Manage_Financials');

        if (!isPeethamSummaryUser && !isTempleFinanceUser) {
            throw new AuraHandledException('Insufficient privileges for financial analytics.');
        }

        String normalizedPreset = String.isBlank(datePreset) ? 'ALL' : datePreset.trim().toUpperCase();
        Date startDate = resolveStartDate(normalizedPreset);

        try {
            if (isPeethamSummaryUser) {
                return new SummaryAggregator().computePeethamSummary(organizationId, normalizedPreset, startDate);
            }
            return computeTempleScopedSummary(normalizedPreset, startDate);
        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception ex) {
            throw new AuraHandledException('Unable to compute consolidated financial summary.');
        }
    }

    /**
     * @description Aggregate-only Income & Expenditure summary for Peetham users who lack object Read
     *              on underlying Donation__c / Expense__c / Seva_Booking__c / Stock_Transaction__c rows.
     */
    public static DonationService.IncomeExpenditureStatement getPeethamIncomeExpenditureStatement(
        Id organizationId,
        Date startDate,
        Date endDate
    ) {
        Boolean isPeethamSummaryUser = FeatureManagement.checkPermission('TC_Access_Peetham_Command')
            || FeatureManagement.checkPermission('TC_View_Consolidated_Reports');
        if (!isPeethamSummaryUser) {
            throw new AuraHandledException('Insufficient privileges for consolidated statements.');
        }
        return new SummaryAggregator().computeIncomeExpenditureSummary(organizationId, startDate, endDate);
    }

    /**
     * @description Temple-scoped computation running strictly WITH USER_MODE sharing.
     */
    private static ConsolidatedAnalytics computeTempleScopedSummary(String normalizedPreset, Date startDate) {
        List<Account> temples = [
            SELECT Id, Name, Temple_Code__c, ParentId, Parent.Name, Relationship_Type__c, Verification_Status__c
            FROM Account
            WHERE RecordType.DeveloperName = 'Temple'
            WITH USER_MODE
            ORDER BY Name ASC
        ];
        return aggregateTemplesWithUserMode(temples, normalizedPreset, startDate);
    }

    /**
     * @description Strictly controlled aggregate-only helper for Peetham executives.
     *              Validates Peetham scope and returns only temple-level financial totals—never Contacts,
     *              devotee counts, mobile numbers, or individual transaction IDs/rows.
     */
    private without sharing class SummaryAggregator {
        public ConsolidatedAnalytics computePeethamSummary(Id organizationId, String normalizedPreset, Date startDate) {
            if (organizationId != null) {
                List<Account> orgCheck = [
                    SELECT Id
                    FROM Account
                    WHERE Id = :organizationId AND RecordType.DeveloperName = 'Peetham'
                    LIMIT 1
                ];
                if (orgCheck.isEmpty()) {
                    throw new AuraHandledException('Invalid Parent Organization scope specified.');
                }
            }

            List<Account> temples = organizationId != null
                ? [
                    SELECT Id, Name, Temple_Code__c, ParentId, Parent.Name, Relationship_Type__c, Verification_Status__c
                    FROM Account
                    WHERE RecordType.DeveloperName = 'Temple' AND ParentId = :organizationId
                    ORDER BY Name ASC
                ]
                : [
                    SELECT Id, Name, Temple_Code__c, ParentId, Parent.Name, Relationship_Type__c, Verification_Status__c
                    FROM Account
                    WHERE RecordType.DeveloperName = 'Temple'
                    ORDER BY Name ASC
                ];
            return aggregateTemplesWithoutSharing(temples, normalizedPreset, startDate);
        }

        private ConsolidatedAnalytics aggregateTemplesWithoutSharing(
            List<Account> temples,
            String normalizedPreset,
            Date startDate
        ) {
            ConsolidatedAnalytics res = new ConsolidatedAnalytics();
            res.datePreset = normalizedPreset;
            res.isAggregateOnlyView = true;

            Map<Id, TempleComparisonRow> rowByTemple = new Map<Id, TempleComparisonRow>();
            Set<Id> templeIds = new Set<Id>();
            for (Account t : temples) {
                templeIds.add(t.Id);
                TempleComparisonRow row = new TempleComparisonRow();
                row.templeId = t.Id;
                row.templeName = t.Name;
                row.templeCode = t.Temple_Code__c;
                row.parentOrgId = t.ParentId;
                row.parentOrgName = t.Parent != null ? t.Parent.Name : '';
                row.relationshipType = t.Relationship_Type__c;
                row.verificationStatus = t.Verification_Status__c;
                rowByTemple.put(t.Id, row);
            }

            if (!templeIds.isEmpty()) {
                Datetime startDt = startDate != null
                    ? Datetime.newInstance(startDate, Time.newInstance(0, 0, 0, 0))
                    : null;

                String donSoql = 'SELECT Temple__c tId, SUM(Amount__c) amt FROM Donation__c ' +
                    'WHERE Temple__c IN :templeIds AND Status__c IN (\'Recorded\', \'Verified\')' +
                    (startDt != null ? ' AND Donation_Date__c >= :startDt' : '') + ' GROUP BY Temple__c';
                for (AggregateResult ar : (List<AggregateResult>) Database.query(donSoql)) {
                    Id tId = (Id) ar.get('tId');
                    Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                    res.totalDonations += amt;
                    if (rowByTemple.containsKey(tId)) rowByTemple.get(tId).donations = amt;
                }

                String sevaSoql = 'SELECT Temple__c tId, COUNT(Id) cnt, SUM(Total_Amount__c) amt FROM Seva_Booking__c ' +
                    'WHERE Temple__c IN :templeIds AND Status__c IN (\'Confirmed\', \'Completed\')' +
                    (startDate != null ? ' AND Booking_Date__c >= :startDate' : '') + ' GROUP BY Temple__c';
                for (AggregateResult ar : (List<AggregateResult>) Database.query(sevaSoql)) {
                    Id tId = (Id) ar.get('tId');
                    Integer cnt = (Integer) ar.get('cnt');
                    Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                    res.totalSevaBookings += cnt;
                    res.totalSevaRevenue += amt;
                    if (rowByTemple.containsKey(tId)) {
                        rowByTemple.get(tId).sevaBookings = cnt;
                        rowByTemple.get(tId).sevaRevenue = amt;
                    }
                }

                String saleSoql = 'SELECT Temple__c tId, SUM(Sale_Amount__c) amt FROM Stock_Transaction__c ' +
                    'WHERE Temple__c IN :templeIds AND Transaction_Type__c = \'Sale\'' +
                    (startDt != null ? ' AND Transaction_Date__c >= :startDt' : '') + ' GROUP BY Temple__c';
                for (AggregateResult ar : (List<AggregateResult>) Database.query(saleSoql)) {
                    Id tId = (Id) ar.get('tId');
                    Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                    res.totalPrasadamSales += amt;
                    if (rowByTemple.containsKey(tId)) rowByTemple.get(tId).prasadamSales = amt;
                }

                String expSoql = 'SELECT Temple__c tId, SUM(Amount__c) amt FROM Expense__c ' +
                    'WHERE Temple__c IN :templeIds AND Approval_Status__c IN (\'Approved\', \'Paid\')' +
                    (startDate != null ? ' AND Expense_Date__c >= :startDate' : '') + ' GROUP BY Temple__c';
                for (AggregateResult ar : (List<AggregateResult>) Database.query(expSoql)) {
                    Id tId = (Id) ar.get('tId');
                    Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                    res.totalExpenses += amt;
                    if (rowByTemple.containsKey(tId)) rowByTemple.get(tId).expenses = amt;
                }

                res.pendingApprovalsCount = [
                    SELECT COUNT()
                    FROM Expense__c
                    WHERE Temple__c IN :templeIds AND Approval_Status__c = 'Submitted'
                ];

                for (AggregateResult ar : [
                    SELECT Temple__c tId, COUNT(Id) cnt
                    FROM Inventory_Item__c
                    WHERE Temple__c IN :templeIds AND Is_Low_Stock__c = true AND Is_Active__c = true
                    GROUP BY Temple__c
                ]) {
                    Id tId = (Id) ar.get('tId');
                    Integer cnt = (Integer) ar.get('cnt');
                    res.totalLowStockItems += cnt;
                    if (rowByTemple.containsKey(tId)) rowByTemple.get(tId).lowStockItems = cnt;
                }
            }

            res.netBalance = (res.totalDonations + res.totalSevaRevenue + res.totalPrasadamSales) - res.totalExpenses;
            for (TempleComparisonRow row : rowByTemple.values()) {
                row.netBalance = (row.donations + row.sevaRevenue + row.prasadamSales) - row.expenses;
                res.templeBreakdown.add(row);
            }
            return res;
        }

        public DonationService.IncomeExpenditureStatement computeIncomeExpenditureSummary(
            Id organizationId,
            Date startDate,
            Date endDate
        ) {
            if (organizationId != null) {
                List<Account> orgCheck = [
                    SELECT Id
                    FROM Account
                    WHERE Id = :organizationId AND RecordType.DeveloperName = 'Peetham'
                    LIMIT 1
                ];
                if (orgCheck.isEmpty()) {
                    throw new AuraHandledException('Invalid Parent Organization scope specified.');
                }
            }

            List<Account> temples = organizationId != null
                ? [SELECT Id FROM Account WHERE RecordType.DeveloperName = 'Temple' AND ParentId = :organizationId]
                : [SELECT Id FROM Account WHERE RecordType.DeveloperName = 'Temple'];
            Set<Id> templeIds = new Set<Id>();
            for (Account t : temples) {
                templeIds.add(t.Id);
            }

            DonationService.IncomeExpenditureStatement stmt = new DonationService.IncomeExpenditureStatement();
            if (templeIds.isEmpty()) {
                return stmt;
            }

            Date effStart = startDate != null ? startDate : Date.newInstance(Date.today().year(), 1, 1);
            Date effEnd = endDate != null ? endDate : Date.today();
            DateTime startDt = DateTime.newInstance(effStart, Time.newInstance(0, 0, 0, 0));
            DateTime endDt = DateTime.newInstance(effEnd, Time.newInstance(23, 59, 59, 999));

            for (AggregateResult ar : [
                SELECT Donation_Purpose__c label, SUM(Amount__c) amt, COUNT(Id) cnt
                FROM Donation__c
                WHERE Temple__c IN :templeIds
                  AND Status__c IN ('Recorded', 'Verified')
                  AND Donation_Date__c >= :startDt AND Donation_Date__c <= :endDt
                GROUP BY Donation_Purpose__c
            ]) {
                Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                DonationService.BreakdownItem item = new DonationService.BreakdownItem();
                item.label = (String) ar.get('label') != null ? (String) ar.get('label') : 'Other';
                item.amount = amt;
                item.recordCount = (Integer) ar.get('cnt');
                stmt.incomeByPurpose.add(item);
                stmt.totalIncome += amt;
            }

            for (AggregateResult ar : [
                SELECT SUM(Total_Amount__c) amt, COUNT(Id) cnt
                FROM Seva_Booking__c
                WHERE Temple__c IN :templeIds
                  AND Status__c IN ('Confirmed', 'Completed')
                  AND Booking_Date__c >= :effStart AND Booking_Date__c <= :effEnd
            ]) {
                Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                Integer cnt = (Integer) ar.get('cnt');
                if (amt > 0) {
                    DonationService.BreakdownItem item = new DonationService.BreakdownItem();
                    item.label = 'Paid Seva Fees';
                    item.amount = amt;
                    item.recordCount = cnt;
                    stmt.incomeByPurpose.add(item);
                    stmt.totalIncome += amt;
                }
            }

            for (AggregateResult ar : [
                SELECT SUM(Sale_Amount__c) amt, COUNT(Id) cnt
                FROM Stock_Transaction__c
                WHERE Temple__c IN :templeIds
                  AND Transaction_Type__c = 'Sale'
                  AND Transaction_Date__c >= :startDt AND Transaction_Date__c <= :endDt
            ]) {
                Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                Integer cnt = (Integer) ar.get('cnt');
                if (amt > 0) {
                    DonationService.BreakdownItem item = new DonationService.BreakdownItem();
                    item.label = 'Prasadam Sales';
                    item.amount = amt;
                    item.recordCount = cnt;
                    stmt.incomeByPurpose.add(item);
                    stmt.totalIncome += amt;
                }
            }

            for (AggregateResult ar : [
                SELECT Expense_Category__c label, SUM(Amount__c) amt, COUNT(Id) cnt
                FROM Expense__c
                WHERE Temple__c IN :templeIds
                  AND Approval_Status__c IN ('Approved', 'Paid')
                  AND Expense_Date__c >= :effStart AND Expense_Date__c <= :effEnd
                GROUP BY Expense_Category__c
            ]) {
                Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                DonationService.BreakdownItem item = new DonationService.BreakdownItem();
                item.label = (String) ar.get('label') != null ? (String) ar.get('label') : 'Other';
                item.amount = amt;
                item.recordCount = (Integer) ar.get('cnt');
                stmt.expenseByCategory.add(item);
                stmt.totalExpenditure += amt;
            }

            stmt.netSurplus = stmt.totalIncome - stmt.totalExpenditure;
            return stmt;
        }
    }

    private static ConsolidatedAnalytics aggregateTemplesWithUserMode(
        List<Account> temples,
        String normalizedPreset,
        Date startDate
    ) {
        ConsolidatedAnalytics res = new ConsolidatedAnalytics();
        res.datePreset = normalizedPreset;
        res.isAggregateOnlyView = false;

        Map<Id, TempleComparisonRow> rowByTemple = new Map<Id, TempleComparisonRow>();
        Set<Id> templeIds = new Set<Id>();
        for (Account t : temples) {
            templeIds.add(t.Id);
            TempleComparisonRow row = new TempleComparisonRow();
            row.templeId = t.Id;
            row.templeName = t.Name;
            row.templeCode = t.Temple_Code__c;
            row.parentOrgId = t.ParentId;
            row.parentOrgName = t.Parent != null ? t.Parent.Name : '';
            row.relationshipType = t.Relationship_Type__c;
            row.verificationStatus = t.Verification_Status__c;
            rowByTemple.put(t.Id, row);
        }

        if (!templeIds.isEmpty()) {
            Datetime startDt = startDate != null
                ? Datetime.newInstance(startDate, Time.newInstance(0, 0, 0, 0))
                : null;

            String donSoql = 'SELECT Temple__c tId, SUM(Amount__c) amt FROM Donation__c ' +
                'WHERE Temple__c IN :templeIds AND Status__c IN (\'Recorded\', \'Verified\')' +
                (startDt != null ? ' AND Donation_Date__c >= :startDt' : '') +
                ' WITH USER_MODE GROUP BY Temple__c';
            for (AggregateResult ar : (List<AggregateResult>) Database.query(donSoql)) {
                Id tId = (Id) ar.get('tId');
                Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                res.totalDonations += amt;
                if (rowByTemple.containsKey(tId)) rowByTemple.get(tId).donations = amt;
            }

            if (Schema.sObjectType.Seva_Booking__c.isAccessible()) {
                String sevaSoql = 'SELECT Temple__c tId, COUNT(Id) cnt, SUM(Total_Amount__c) amt FROM Seva_Booking__c ' +
                    'WHERE Temple__c IN :templeIds AND Status__c IN (\'Confirmed\', \'Completed\')' +
                    (startDate != null ? ' AND Booking_Date__c >= :startDate' : '') +
                    ' WITH USER_MODE GROUP BY Temple__c';
                for (AggregateResult ar : (List<AggregateResult>) Database.query(sevaSoql)) {
                    Id tId = (Id) ar.get('tId');
                    Integer cnt = (Integer) ar.get('cnt');
                    Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                    res.totalSevaBookings += cnt;
                    res.totalSevaRevenue += amt;
                    if (rowByTemple.containsKey(tId)) {
                        rowByTemple.get(tId).sevaBookings = cnt;
                        rowByTemple.get(tId).sevaRevenue = amt;
                    }
                }
            }

            if (Schema.sObjectType.Stock_Transaction__c.isAccessible()) {
                String saleSoql = 'SELECT Temple__c tId, SUM(Sale_Amount__c) amt FROM Stock_Transaction__c ' +
                    'WHERE Temple__c IN :templeIds AND Transaction_Type__c = \'Sale\'' +
                    (startDt != null ? ' AND Transaction_Date__c >= :startDt' : '') +
                    ' WITH USER_MODE GROUP BY Temple__c';
                for (AggregateResult ar : (List<AggregateResult>) Database.query(saleSoql)) {
                    Id tId = (Id) ar.get('tId');
                    Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                    res.totalPrasadamSales += amt;
                    if (rowByTemple.containsKey(tId)) rowByTemple.get(tId).prasadamSales = amt;
                }
            }

            if (Schema.sObjectType.Expense__c.isAccessible()) {
                String expSoql = 'SELECT Temple__c tId, SUM(Amount__c) amt FROM Expense__c ' +
                    'WHERE Temple__c IN :templeIds AND Approval_Status__c IN (\'Approved\', \'Paid\')' +
                    (startDate != null ? ' AND Expense_Date__c >= :startDate' : '') +
                    ' WITH USER_MODE GROUP BY Temple__c';
                for (AggregateResult ar : (List<AggregateResult>) Database.query(expSoql)) {
                    Id tId = (Id) ar.get('tId');
                    Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                    res.totalExpenses += amt;
                    if (rowByTemple.containsKey(tId)) rowByTemple.get(tId).expenses = amt;
                }

                res.pendingApprovalsCount = [
                    SELECT COUNT()
                    FROM Expense__c
                    WHERE Temple__c IN :templeIds AND Approval_Status__c = 'Submitted'
                    WITH USER_MODE
                ];
            }

            if (Schema.sObjectType.Inventory_Item__c.isAccessible()) {
                for (AggregateResult ar : [
                    SELECT Temple__c tId, COUNT(Id) cnt
                    FROM Inventory_Item__c
                    WHERE Temple__c IN :templeIds AND Is_Low_Stock__c = true AND Is_Active__c = true
                    WITH USER_MODE
                    GROUP BY Temple__c
                ]) {
                    Id tId = (Id) ar.get('tId');
                    Integer cnt = (Integer) ar.get('cnt');
                    res.totalLowStockItems += cnt;
                    if (rowByTemple.containsKey(tId)) rowByTemple.get(tId).lowStockItems = cnt;
                }
            }
        }

        res.netBalance = (res.totalDonations + res.totalSevaRevenue + res.totalPrasadamSales) - res.totalExpenses;
        for (TempleComparisonRow row : rowByTemple.values()) {
            row.netBalance = (row.donations + row.sevaRevenue + row.prasadamSales) - row.expenses;
            res.templeBreakdown.add(row);
        }
        return res;
    }

    private static Date resolveStartDate(String datePreset) {
        if (datePreset == 'TODAY') return Date.today();
        if (datePreset == 'THIS_WEEK') return Date.today().toStartOfWeek();
        if (datePreset == 'THIS_MONTH') return Date.today().toStartOfMonth();
        if (datePreset == 'THIS_FY') {
            Date today = Date.today();
            Integer fyStartYear = today.month() >= 4 ? today.year() : today.year() - 1;
            return Date.newInstance(fyStartYear, 4, 1);
        }
        return null;
    }
}
