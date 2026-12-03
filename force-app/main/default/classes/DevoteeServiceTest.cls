@IsTest
private class DevoteeServiceTest {
    private static User createUserWithPermSet(String aliasSuffix, String permSetName) {
        Profile stdProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        String uniqueSuffix = String.valueOf(DateTime.now().getTime()) + aliasSuffix;
        User u = new User(
            FirstName = 'DevoteeTest',
            LastName = 'User_' + aliasSuffix,
            Alias = ('dt' + aliasSuffix).left(8),
            Email = 'devoteetest_' + uniqueSuffix + '@templeconnect.example.com',
            Username = 'devoteetest_' + uniqueSuffix + '@templeconnect.example.com',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_IN',
            TimeZoneSidKey = 'Asia/Kolkata',
            ProfileId = stdProfile.Id
        );
        insert u;

        if (permSetName != null) {
            PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = :permSetName LIMIT 1];
            insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        }
        return u;
    }

    @IsTest
    static void testCrossTempleDeduplicationAndProfile() {
        User peethamAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createUserWithPermSet('dpa', 'TC_Peetham_Admin');
        }

        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Peetham Central',
                Temple_Code__c = 'PTH-MAIN',
                Operational_Status__c = 'Active'
            );
            insert peetham;

            Account templeA = TempleService.createTemple('Temple A', 'TPL-A1', peetham.Id, 'Shiva', 'Active', null, null, peethamAdmin.Id);
            Account templeB = TempleService.createTemple('Temple B', 'TPL-B1', peetham.Id, 'Vishnu', 'Active', null, null, peethamAdmin.Id);

            DevoteeService.DevoteeInput inputA = new DevoteeService.DevoteeInput();
            inputA.firstName = 'Raghav';
            inputA.lastName = 'Sharma';
            inputA.email = 'raghav.sharma@example.com';
            inputA.phone = '+919900112233';
            inputA.templeId = templeA.Id;
            inputA.gotra = 'Bharadwaja';
            inputA.nakshatra = 'Rohini';
            inputA.rashi = 'Vrishabha';
            inputA.registrationSource = 'QR Code';
            inputA.communicationConsent = true;
            inputA.emailOptIn = true;

            Test.startTest();
            DevoteeService.RegistrationResult resA = DevoteeService.registerOrLinkDevotee(inputA);

            DevoteeService.DevoteeInput inputB = new DevoteeService.DevoteeInput();
            inputB.firstName = 'Raghav';
            inputB.lastName = 'Sharma';
            inputB.email = 'RAGHAV.SHARMA@EXAMPLE.COM';
            inputB.templeId = templeB.Id;
            inputB.registrationSource = 'Walk-In';
            DevoteeService.RegistrationResult resB = DevoteeService.registerOrLinkDevotee(inputB);

            DevoteeService.DevoteeProfile profile = DevoteeService.getDevoteeProfile(resA.contactId);
            DevoteeService.UserContext ctx = DevoteeService.getCurrentUserContext();
            List<Contact> searchA = DevoteeService.searchDevotees('Raghav', templeA.Id);
            Test.stopTest();

            System.assertEquals(false, resA.isExistingDevotee);
            System.assertEquals(true, resB.isExistingDevotee);
            System.assertEquals(resA.contactId, resB.contactId);
            System.assertEquals(2, profile.memberships.size(), 'Devotee 360 profile must show both Temple memberships.');
            System.assertEquals(true, ctx.canAccessPeethamCommand);
            System.assertEquals(1, searchA.size());
        }
    }

    @IsTest
    static void testBulkCsvImportDeduplication() {
        User peethamAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createUserWithPermSet('imp', 'TC_Peetham_Admin');
        }

        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Import Peetham',
                Temple_Code__c = 'PTH-IMP',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            Account templeA = TempleService.createTemple('Import Temple A', 'TPL-IA', peetham.Id, 'Devi', 'Active', null, null, null);
            Account templeB = TempleService.createTemple('Import Temple B', 'TPL-IB', peetham.Id, 'Shiva', 'Active', null, null, null);

            // Pre-existing devotee in Temple A
            DevoteeService.DevoteeInput seed = new DevoteeService.DevoteeInput();
            seed.firstName = 'Meera';
            seed.lastName = 'Nair';
            seed.email = 'meera.nair@example.com';
            seed.phone = '9845011111';
            seed.templeId = templeA.Id;
            DevoteeService.registerOrLinkDevotee(seed);

            // Bulk CSV import into Temple B containing: 1 existing devotee, 1 new devotee, 1 duplicate row in same CSV, 1 invalid row
            List<DevoteeService.DevoteeInput> rows = new List<DevoteeService.DevoteeInput>();
            DevoteeService.DevoteeInput r1 = new DevoteeService.DevoteeInput();
            r1.firstName = 'Meera';
            r1.lastName = 'Nair';
            r1.email = 'meera.nair@example.com';
            rows.add(r1);

            DevoteeService.DevoteeInput r2 = new DevoteeService.DevoteeInput();
            r2.firstName = 'Suresh';
            r2.lastName = 'Reddy';
            r2.phone = '+919845022222';
            r2.communicationConsent = true;
            r2.emailOptIn = true;
            rows.add(r2);

            DevoteeService.DevoteeInput r3DuplicateInBatch = new DevoteeService.DevoteeInput();
            r3DuplicateInBatch.firstName = 'Suresh';
            r3DuplicateInBatch.lastName = 'Reddy';
            r3DuplicateInBatch.phone = '+919845022222';
            rows.add(r3DuplicateInBatch);

            DevoteeService.DevoteeInput r4Invalid = new DevoteeService.DevoteeInput();
            r4Invalid.lastName = '';
            rows.add(r4Invalid);

            Test.startTest();
            DevoteeService.ImportSummary summary = DevoteeService.importDevoteesCsv(templeB.Id, rows);
            Test.stopTest();

            System.assertEquals(3, summary.totalProcessed);
            System.assertEquals(1, summary.createdContacts, 'Only 1 new Contact should be created despite duplicate row in batch.');
            System.assertEquals(2, summary.linkedExistingContacts);
            System.assertEquals(2, summary.newMemberships);
            System.assertEquals(1, summary.failedRows);
        }
    }

    @IsTest
    static void testConsentValidationAndUnauthorizedGuard() {
        User peethamAdmin;
        User inventoryUser;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createUserWithPermSet('dpa2', 'TC_Peetham_Admin');
            inventoryUser = createUserWithPermSet('inv', 'TC_Inventory_Manager');
        }

        Id templeId;
        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Peetham Two',
                Temple_Code__c = 'PTH-2',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            Account t = TempleService.createTemple('Temple Two', 'TPL-2', peetham.Id, 'Devi', 'Active', null, null, null);
            templeId = t.Id;

            Contact badConsent = new Contact(
                RecordTypeId = DevoteeService.getDevoteeRecordTypeId(),
                AccountId = peetham.Id,
                LastName = 'InvalidConsent',
                Email = 'badconsent@example.com',
                Communication_Consent__c = false,
                Email_Opt_In__c = true
            );
            Database.SaveResult sr = Database.insert(badConsent, false);
            System.assert(!sr.isSuccess(), 'Email Opt-In without master Communication Consent must be blocked.');
        }

        System.runAs(inventoryUser) {
            DevoteeService.DevoteeInput input = new DevoteeService.DevoteeInput();
            input.lastName = 'Blocked';
            input.email = 'blocked@example.com';
            input.templeId = templeId;
            Boolean threw = false;
            try {
                DevoteeService.registerOrLinkDevotee(input);
            } catch (AuraHandledException ex) {
                threw = true;
            }
            System.assert(threw, 'Inventory Manager without TC_Manage_Devotees must be denied.');
        }

        // Shared family phone with differing last name without distinct email must raise ambiguous-match guard
        System.runAs(peethamAdmin) {
            DevoteeService.DevoteeInput primaryMember = new DevoteeService.DevoteeInput();
            primaryMember.firstName = 'Suresh';
            primaryMember.lastName = 'Nair';
            primaryMember.phone = '+919811112222';
            primaryMember.templeId = templeId;
            DevoteeService.registerOrLinkDevotee(primaryMember);

            DevoteeService.DevoteeInput familyOther = new DevoteeService.DevoteeInput();
            familyOther.firstName = 'Kavya';
            familyOther.lastName = 'Menon';
            familyOther.phone = '9811112222';
            familyOther.templeId = templeId;
            Boolean blockedAmbiguous = false;
            try {
                DevoteeService.registerOrLinkDevotee(familyOther);
            } catch (AuraHandledException ex) {
                blockedAmbiguous = true;
            }
            System.assert(blockedAmbiguous, 'Differing name on shared phone without distinct email must require admin review.');
        }
    }
}
