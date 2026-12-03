@IsTest
private class TempleSharingTest {
    private static User createRoleUser(String suffix, String permSetName, Id roleId) {
        Profile stdProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        String uniq = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Share',
            LastName = 'Test_' + suffix,
            Alias = ('sh' + suffix).left(8),
            Email = 'share_' + uniq + '@templeconnect.example.com',
            Username = 'share_' + uniq + '@templeconnect.example.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_IN',
            TimeZoneSidKey = 'Asia/Kolkata',
            ProfileId = stdProfile.Id,
            UserRoleId = roleId
        );
        insert u;

        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = :permSetName LIMIT 1];
        insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        return u;
    }

    @IsTest
    static void testMultiTempleRecordIsolationAndSharing() {
        User peethamAdmin;
        User templeAAdmin;
        User templeBAdmin;

        System.runAs(new User(Id = UserInfo.getUserId())) {
            Id peethamRoleId = [SELECT Id FROM UserRole WHERE DeveloperName = 'Peetham_Administrator' LIMIT 1].Id;
            Id templeRoleId = [SELECT Id FROM UserRole WHERE DeveloperName = 'Temple_Administrator' LIMIT 1].Id;

            peethamAdmin = createRoleUser('pa', 'TC_Peetham_Admin', peethamRoleId);
            templeAAdmin = createRoleUser('ta', 'TC_Temple_Admin', templeRoleId);
            templeBAdmin = createRoleUser('tb', 'TC_Temple_Admin', templeRoleId);
        }

        Id peethamId;
        Id templeAId;
        Id templeBId;
        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Isolation Peetham',
                Temple_Code__c = 'PTH-ISO',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            peethamId = peetham.Id;

            Account templeA = TempleService.createTemple('Isolated Temple A', 'TPL-ISO-A', peetham.Id, 'Shiva', 'Active', null, null, templeAAdmin.Id);
            Account templeB = TempleService.createTemple('Isolated Temple B', 'TPL-ISO-B', peetham.Id, 'Devi', 'Active', null, null, templeBAdmin.Id);
            templeAId = templeA.Id;
            templeBId = templeB.Id;

            DevoteeService.DevoteeInput devA = new DevoteeService.DevoteeInput();
            devA.firstName = 'Kiran';
            devA.lastName = 'TempleAOnly';
            devA.email = 'kiran.a@example.com';
            devA.templeId = templeAId;
            DevoteeService.registerOrLinkDevotee(devA);
        }

        // Temple B Admin records a restricted Temple B Donation & Expense
        System.runAs(templeBAdmin) {
            DevoteeService.DevoteeInput devB = new DevoteeService.DevoteeInput();
            devB.firstName = 'Deepa';
            devB.lastName = 'TempleBOnly';
            devB.email = 'deepa.b@example.com';
            devB.templeId = templeBId;
            DevoteeService.RegistrationResult resB = DevoteeService.registerOrLinkDevotee(devB);

            DonationService.DonationInput donB = new DonationService.DonationInput();
            donB.templeId = templeBId;
            donB.devoteeId = resB.contactId;
            donB.amount = 2500;
            donB.paymentMode = 'Cash';
            donB.purpose = 'General Hundi';
            DonationService.recordDonationAndGenerateReceipt(donB);
        }

        Test.startTest();
        // Temple A Admin should see Temple A (shared via Primary_Admin__c) and its membership,
        // and MUST NOT see Temple B's Account or Donation__c.
        System.runAs(templeAAdmin) {
            List<TempleService.TempleSummary> visibleTemples = TempleService.getAccessibleTemples(null);
            Set<Id> visibleTempleIds = new Set<Id>();
            for (TempleService.TempleSummary ts : visibleTemples) {
                visibleTempleIds.add(ts.id);
            }
            System.assert(visibleTempleIds.contains(templeAId), 'Temple A Admin must see Temple A.');
            System.assert(!visibleTempleIds.contains(templeBId), 'Temple A Admin must NOT see Temple B.');

            List<DonationService.DonationRow> visibleDonations = DonationService.getDonations(null, null, null);
            for (DonationService.DonationRow dr : visibleDonations) {
                System.assertNotEquals(templeBId, dr.templeId, 'Temple A Admin must NOT access Temple B donations.');
            }
        }
        Test.stopTest();
    }
}
