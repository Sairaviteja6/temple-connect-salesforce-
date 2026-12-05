/**
 * @description Read-only public controller for the TempleConnect Salesforce Site landing & directory page.
 *              Exposes ONLY Account directory info and aggregate Peetham-level totals.
 *              Never exposes individual Contact records, Donations, Receipts, Expenses, or Seva Bookings.
 */
public without sharing class TempleConnectPublicController {
    public class PublicTempleInfo {
        public String name { get; set; }
        public String code { get; set; }
        public String parentName { get; set; }
        public String deity { get; set; }
        public String location { get; set; }
        public String darshanTimings { get; set; }
        public String status { get; set; }
    }

    public String selectedPeethamId { get; set; }
    public Integer peethamCount { get; private set; }
    public Integer templeCount { get; private set; }
    public Decimal totalDonations { get; private set; }
    public Decimal totalSevaRevenue { get; private set; }
    public Decimal totalPrasadamSales { get; private set; }
    public Decimal totalExpenses { get; private set; }
    public Decimal netSurplus { get; private set; }
    public List<PublicTempleInfo> temples { get; private set; }

    public TempleConnectPublicController() {
        selectedPeethamId = ApexPages.currentPage() != null
            ? ApexPages.currentPage().getParameters().get('peetham')
            : null;
        loadPublicData();
    }

    public String getOrgLoginUrl() {
        return 'https://orgfarm-d22f66527b-dev-ed.develop.my.salesforce.com';
    }

    public String getLightningAppUrl() {
        return 'https://orgfarm-d22f66527b-dev-ed.develop.lightning.force.com/lightning/app/c__Temple_Connect';
    }

    public List<SelectOption> getPeethamOptions() {
        List<SelectOption> opts = new List<SelectOption>{
            new SelectOption('', 'All Managing Organizations (Peethams)')
        };
        for (Account p : [
            SELECT Id, Name
            FROM Account
            WHERE RecordType.DeveloperName = 'Peetham'
            ORDER BY Name ASC
        ]) {
            opts.add(new SelectOption(p.Id, p.Name));
        }
        return opts;
    }

    public PageReference applyFilter() {
        loadPublicData();
        return null;
    }

    private void loadPublicData() {
        peethamCount = [SELECT COUNT() FROM Account WHERE RecordType.DeveloperName = 'Peetham'];

        String templeSoql = 'SELECT Id, Name, Temple_Code__c, Parent.Name, Presiding_Deity__c, BillingCity, BillingState, Daily_Darshan_Timings__c, Operational_Status__c '
            + 'FROM Account WHERE RecordType.DeveloperName = \'Temple\'';
        if (String.isNotBlank(selectedPeethamId)) {
            templeSoql += ' AND ParentId = :selectedPeethamId';
        }
        templeSoql += ' ORDER BY Parent.Name ASC, Name ASC';

        List<Account> templeRecs = Database.query(templeSoql);
        temples = new List<PublicTempleInfo>();
        Set<Id> templeIds = new Set<Id>();
        for (Account t : templeRecs) {
            templeIds.add(t.Id);
            PublicTempleInfo info = new PublicTempleInfo();
            info.name = t.Name;
            info.code = t.Temple_Code__c;
            info.parentName = t.Parent != null ? t.Parent.Name : 'Independent';
            info.deity = String.isNotBlank(t.Presiding_Deity__c) ? t.Presiding_Deity__c : '—';
            List<String> locParts = new List<String>();
            if (String.isNotBlank(t.BillingCity)) locParts.add(t.BillingCity);
            if (String.isNotBlank(t.BillingState)) locParts.add(t.BillingState);
            info.location = locParts.isEmpty() ? 'India' : String.join(locParts, ', ');
            info.darshanTimings = String.isNotBlank(t.Daily_Darshan_Timings__c) ? t.Daily_Darshan_Timings__c : 'Daily Darshan';
            info.status = String.isNotBlank(t.Operational_Status__c) ? t.Operational_Status__c : 'Active';
            temples.add(info);
        }
        templeCount = temples.size();

        totalDonations = 0;
        totalSevaRevenue = 0;
        totalPrasadamSales = 0;
        totalExpenses = 0;

        if (!templeIds.isEmpty()) {
            for (AggregateResult ar : [
                SELECT SUM(Amount__c) totalAmt
                FROM Donation__c
                WHERE Temple__c IN :templeIds AND Status__c = 'Recorded'
            ]) {
                totalDonations += (Decimal) (ar.get('totalAmt') == null ? 0 : ar.get('totalAmt'));
            }
            for (AggregateResult ar : [
                SELECT SUM(Total_Amount__c) totalAmt
                FROM Seva_Booking__c
                WHERE Temple__c IN :templeIds AND Status__c IN ('Confirmed', 'Completed')
            ]) {
                totalSevaRevenue += (Decimal) (ar.get('totalAmt') == null ? 0 : ar.get('totalAmt'));
            }
            for (AggregateResult ar : [
                SELECT SUM(Sale_Amount__c) totalAmt
                FROM Stock_Transaction__c
                WHERE Inventory_Item__r.Temple__c IN :templeIds AND Transaction_Type__c = 'Sale'
            ]) {
                totalPrasadamSales += (Decimal) (ar.get('totalAmt') == null ? 0 : ar.get('totalAmt'));
            }
            for (AggregateResult ar : [
                SELECT SUM(Amount__c) totalAmt
                FROM Expense__c
                WHERE Temple__c IN :templeIds AND Approval_Status__c IN ('Approved', 'Paid')
            ]) {
                totalExpenses += (Decimal) (ar.get('totalAmt') == null ? 0 : ar.get('totalAmt'));
            }
        }
        netSurplus = (totalDonations + totalSevaRevenue + totalPrasadamSales) - totalExpenses;
    }
}
