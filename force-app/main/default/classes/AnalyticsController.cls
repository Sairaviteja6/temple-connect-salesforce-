/**
 * @description Consolidated analytics controller aggregating Donations, Expenses, Net Balance,
 *              Devotees, Seva Bookings, Event Registrations, and Low-Stock items across Organizations/Temples.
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
        @AuraEnabled public Decimal expenses = 0;
        @AuraEnabled public Decimal netBalance = 0;
        @AuraEnabled public Integer devotees = 0;
        @AuraEnabled public Integer sevaBookings = 0;
        @AuraEnabled public Integer lowStockItems = 0;
    }

    public class ConsolidatedAnalytics {
        @AuraEnabled public Decimal totalDonations = 0;
        @AuraEnabled public Decimal totalExpenses = 0;
        @AuraEnabled public Decimal netBalance = 0;
        @AuraEnabled public Integer totalUniqueDevotees = 0;
        @AuraEnabled public Integer totalSevaBookings = 0;
        @AuraEnabled public Integer totalEventRegistrations = 0;
        @AuraEnabled public Integer totalLowStockItems = 0;
        @AuraEnabled public List<TempleComparisonRow> templeBreakdown = new List<TempleComparisonRow>();
    }

    @AuraEnabled(cacheable=true)
    public static ConsolidatedAnalytics getConsolidatedAnalytics() {
        return getConsolidatedAnalyticsByOrg(null);
    }

    @AuraEnabled(cacheable=true)
    public static ConsolidatedAnalytics getConsolidatedAnalyticsByOrg(Id organizationId) {
        ConsolidatedAnalytics res = new ConsolidatedAnalytics();

        List<Account> temples = organizationId != null
            ? [
                SELECT Id, Name, Temple_Code__c, ParentId, Parent.Name, Relationship_Type__c, Verification_Status__c
                FROM Account
                WHERE RecordType.DeveloperName = 'Temple' AND ParentId = :organizationId
                WITH USER_MODE
                ORDER BY Name ASC
            ]
            : [
                SELECT Id, Name, Temple_Code__c, ParentId, Parent.Name, Relationship_Type__c, Verification_Status__c
                FROM Account
                WHERE RecordType.DeveloperName = 'Temple'
                WITH USER_MODE
                ORDER BY Name ASC
            ];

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
            for (AggregateResult ar : [
                SELECT Temple__c tId, SUM(Amount__c) amt
                FROM Donation__c
                WHERE Temple__c IN :templeIds AND Status__c IN ('Recorded', 'Verified')
                WITH USER_MODE
                GROUP BY Temple__c
            ]) {
                Id tId = (Id) ar.get('tId');
                Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                res.totalDonations += amt;
                if (rowByTemple.containsKey(tId)) {
                    rowByTemple.get(tId).donations = amt;
                }
            }

            for (AggregateResult ar : [
                SELECT Temple__c tId, SUM(Amount__c) amt
                FROM Expense__c
                WHERE Temple__c IN :templeIds AND Approval_Status__c IN ('Approved', 'Paid')
                WITH USER_MODE
                GROUP BY Temple__c
            ]) {
                Id tId = (Id) ar.get('tId');
                Decimal amt = ar.get('amt') != null ? (Decimal) ar.get('amt') : 0;
                res.totalExpenses += amt;
                if (rowByTemple.containsKey(tId)) {
                    rowByTemple.get(tId).expenses = amt;
                }
            }

            for (AggregateResult ar : [
                SELECT Temple__c tId, COUNT(Id) cnt
                FROM Temple_Membership__c
                WHERE Temple__c IN :templeIds AND Membership_Status__c = 'Active'
                WITH USER_MODE
                GROUP BY Temple__c
            ]) {
                Id tId = (Id) ar.get('tId');
                Integer cnt = (Integer) ar.get('cnt');
                if (rowByTemple.containsKey(tId)) {
                    rowByTemple.get(tId).devotees = cnt;
                }
            }

            for (AggregateResult ar : [
                SELECT Temple__c tId, COUNT(Id) cnt
                FROM Seva_Booking__c
                WHERE Temple__c IN :templeIds AND Status__c != 'Cancelled'
                WITH USER_MODE
                GROUP BY Temple__c
            ]) {
                Id tId = (Id) ar.get('tId');
                Integer cnt = (Integer) ar.get('cnt');
                res.totalSevaBookings += cnt;
                if (rowByTemple.containsKey(tId)) {
                    rowByTemple.get(tId).sevaBookings = cnt;
                }
            }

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
                if (rowByTemple.containsKey(tId)) {
                    rowByTemple.get(tId).lowStockItems = cnt;
                }
            }

            res.totalEventRegistrations = [
                SELECT COUNT()
                FROM Event_Registration__c
                WHERE Temple__c IN :templeIds AND Registration_Status__c != 'Cancelled'
                WITH USER_MODE
            ];
        }

        res.totalUniqueDevotees = [
            SELECT COUNT()
            FROM Contact
            WHERE RecordType.DeveloperName = 'Devotee'
            WITH USER_MODE
        ];
        res.netBalance = res.totalDonations - res.totalExpenses;

        for (TempleComparisonRow row : rowByTemple.values()) {
            row.netBalance = row.donations - row.expenses;
            res.templeBreakdown.add(row);
        }
        return res;
    }
}
