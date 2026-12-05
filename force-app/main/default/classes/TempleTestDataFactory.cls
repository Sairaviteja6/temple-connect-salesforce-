@IsTest
public class TempleTestDataFactory {
    private static Integer seq = 1000;

    private static Integer nextSeq() {
        seq++;
        return seq;
    }

    public static Account createPeetham(String name, String orgCode, Boolean doInsert) {
        Id peethamRt = TempleService.getPeethamRecordTypeId();
        Account peetham = new Account(
            Name = name,
            RecordTypeId = peethamRt,
            Organization_Code__c = orgCode,
            Organization_Type__c = 'Peetham',
            BillingCity = 'Sringeri',
            BillingState = 'Karnataka',
            BillingCountry = 'India'
        );
        if (doInsert) {
            insert peetham;
        }
        return peetham;
    }

    public static Account createTemple(
        Id peethamId,
        String name,
        String templeCode,
        Id primaryAdminId,
        Boolean doInsert
    ) {
        Id templeRt = TempleService.getTempleRecordTypeId();
        Account temple = new Account(
            Name = name,
            RecordTypeId = templeRt,
            ParentId = peethamId,
            Relationship_Type__c = peethamId == null ? 'Independent' : 'Affiliated',
            Temple_Code__c = templeCode,
            Primary_Admin__c = primaryAdminId,
            Presiding_Deity__c = 'Sri Sharadamba',
            Operational_Status__c = 'Active',
            BillingCity = 'Bengaluru',
            BillingState = 'Karnataka',
            BillingCountry = 'India'
        );
        if (doInsert) {
            insert temple;
        }
        return temple;
    }

    public static Contact createDevotee(
        Id templeId,
        String firstName,
        String lastName,
        String mobileDigits,
        Boolean doInsert
    ) {
        Id devoteeRt = DevoteeService.getDevoteeRecordTypeId();
        Contact c = new Contact(
            RecordTypeId = devoteeRt,
            AccountId = templeId,
            Primary_Temple__c = templeId,
            FirstName = firstName,
            LastName = lastName,
            MobilePhone = mobileDigits,
            Email = (firstName + '.' + lastName + nextSeq() + '@example.org').toLowerCase(),
            Communication_Consent__c = true,
            Email_Opt_In__c = true,
            Registration_Source__c = 'Admin Entry',
            MailingCity = 'Bengaluru',
            MailingState = 'Karnataka',
            MailingCountry = 'India'
        );
        if (doInsert) {
            insert c;
        }
        return c;
    }

    public static List<Contact> createDevotees(Id templeId, Integer count, Boolean doInsert) {
        Id devoteeRt = DevoteeService.getDevoteeRecordTypeId();
        List<Contact> results = new List<Contact>();
        for (Integer i = 0; i < count; i++) {
            Integer suffix = 10000000 + i + nextSeq();
            String mobile = '98' + String.valueOf(suffix).right(8);
            results.add(new Contact(
                RecordTypeId = devoteeRt,
                AccountId = templeId,
                Primary_Temple__c = templeId,
                FirstName = 'BulkDevotee',
                LastName = 'Record' + i,
                MobilePhone = mobile,
                Email = 'bulk.' + i + '.' + suffix + '@example.org',
                Communication_Consent__c = true,
                Registration_Source__c = 'Admin Entry',
                MailingCountry = 'India'
            ));
        }
        if (doInsert && !results.isEmpty()) {
            insert results;
        }
        return results;
    }

    public static Seva__c createSeva(Id templeId, String name, Decimal fee, Boolean doInsert) {
        Seva__c seva = new Seva__c(
            Name = name,
            Temple__c = templeId,
            Category__c = 'Archana',
            Fee__c = fee,
            Default_Daily_Slots__c = 20,
            Is_Active__c = true,
            Description__c = 'Test seva ' + name
        );
        if (doInsert) {
            insert seva;
        }
        return seva;
    }

    public static Inventory_Item__c createInventoryItem(
        Id templeId,
        String name,
        String code,
        Decimal openingStock,
        Decimal minLevel,
        Boolean doInsert
    ) {
        Inventory_Item__c item = new Inventory_Item__c(
            Name = name,
            Temple__c = templeId,
            Item_Code__c = code,
            Category__c = 'Oil & Ghee',
            Unit_Of_Measure__c = 'Packet',
            Opening_Stock__c = openingStock,
            Current_Stock__c = openingStock,
            Minimum_Stock_Level__c = minLevel,
            Is_Active__c = true,
            Low_Stock_Alert_Open__c = false
        );
        if (doInsert) {
            insert item;
        }
        return item;
    }

    public static Expense__c createExpense(Id templeId, Decimal amount, String status, Boolean doInsert) {
        Expense__c exp = new Expense__c(
            Temple__c = templeId,
            Amount__c = amount,
            Expense_Category__c = 'Pooja Samagri',
            Expense_Date__c = Date.today(),
            Payment_Mode__c = 'Bank Transfer',
            Vendor_Name__c = 'Sri Lakshmi Traders',
            Invoice_Reference__c = 'INV-' + nextSeq(),
            Approval_Status__c = status,
            Description__c = 'Test expense entry'
        );
        if (doInsert) {
            insert exp;
        }
        return exp;
    }

    public static List<Donation__c> createDonations(
        Id templeId,
        Id devoteeId,
        Integer count,
        Decimal amount,
        Boolean doInsert
    ) {
        List<Donation__c> donations = new List<Donation__c>();
        for (Integer i = 0; i < count; i++) {
            donations.add(new Donation__c(
                Temple__c = templeId,
                Devotee__c = devoteeId,
                Is_Anonymous__c = (devoteeId == null),
                Amount__c = amount,
                Donation_Date__c = Date.today(),
                Payment_Mode__c = 'UPI',
                Donation_Purpose__c = 'Annadanam',
                Status__c = 'Recorded',
                Reference_Number__c = 'BULK-DON-' + i + '-' + nextSeq()
            ));
        }
        if (doInsert && !donations.isEmpty()) {
            insert donations;
        }
        return donations;
    }

    public static User createTestUserWithPermissionSets(String aliasPrefix, List<String> permSetNames) {
        Profile sysAdmin = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        Integer token = nextSeq();
        User u = new User(
            FirstName = 'TC',
            LastName = 'Tester' + token,
            Alias = (aliasPrefix + token).left(8),
            Email = 'tctester.' + token + '@templeconnect.test',
            Username = 'tctester.' + token + '.' + System.currentTimeMillis() + '@templeconnect.test',
            ProfileId = sysAdmin.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_IN',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert u;

        if (permSetNames != null && !permSetNames.isEmpty()) {
            List<PermissionSet> psList = [
                SELECT Id, Name
                FROM PermissionSet
                WHERE Name IN :permSetNames
            ];
            List<PermissionSetAssignment> assignments = new List<PermissionSetAssignment>();
            for (PermissionSet ps : psList) {
                assignments.add(new PermissionSetAssignment(
                    AssigneeId = u.Id,
                    PermissionSetId = ps.Id
                ));
            }
            if (!assignments.isEmpty()) {
                insert assignments;
            }
        }
        return u;
    }
}
