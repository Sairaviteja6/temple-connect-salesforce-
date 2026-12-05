@IsTest
private class DevoteeServiceTest {
    private static User createRoleUser(String aliasSuffix, String permSetName, String roleDevName) {
        Profile stdProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        Id roleId = [SELECT Id FROM UserRole WHERE DeveloperName = :roleDevName LIMIT 1].Id;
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
            ProfileId = stdProfile.Id,
            UserRoleId = roleId
        );
        insert u;
        if (permSetName != null) {
            PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = :permSetName LIMIT 1];
            insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        }
        return u;
    }

    @IsTest
    static void testTempleSpecificDevoteesSameMobileAcrossTemples() {
        User peethamAdmin;
        User templeAAdmin;
        User templeBAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createRoleUser('dpa', 'TC_Peetham_Admin', 'Peetham_Administrator');
            templeAAdmin = createRoleUser('dta', 'TC_Temple_Admin', 'Temple_Administrator');
            templeBAdmin = createRoleUser('dtb', 'TC_Temple_Admin', 'Temple_Administrator');
        }

        Id templeAId;
        Id templeBId;
        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Peetham Central',
                Temple_Code__c = 'PTH-DEV',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            Account templeA = TempleService.createTemple('Temple A', 'TPL-DA', peetham.Id, 'Shiva', 'Active', null, null, templeAAdmin.Id);
            Account templeB = TempleService.createTemple('Temple B', 'TPL-DB', peetham.Id, 'Vishnu', 'Active', null, null, templeBAdmin.Id);
            templeAId = templeA.Id;
            templeBId = templeB.Id;
            TempleService.ensureTempleSharingGroup(templeAId);
            TempleService.ensureTempleSharingGroup(templeBId);
        }

        Test.startTest();
        Id contactAId;
        System.runAs(templeAAdmin) {
            DevoteeService.DevoteeInput inputA = new DevoteeService.DevoteeInput();
            inputA.firstName = 'Ravi';
            inputA.lastName = 'Kumar';
            inputA.email = 'ravi.kumar@example.com';
            inputA.mobilePhone = '+919876543210';
            inputA.templeId = templeAId;
            inputA.gotra = 'Bharadwaja';
            inputA.communicationConsent = true;
            inputA.emailOptIn = true;

            DevoteeService.RegistrationResult resA = DevoteeService.registerOrLinkDevotee(inputA);
            contactAId = resA.contactId;
            System.assertEquals(false, resA.isExistingDevotee);
            System.assertEquals('TPL-DA-9876543210', resA.templeMobileKey);

            // Search again in Temple A by mobile -> finds existing Ravi
            DevoteeService.MobileLookupResult lookupA = DevoteeService.searchDevoteeByMobile(templeAId, '9876543210');
            System.assertEquals(true, lookupA.found);
            System.assertEquals(contactAId, lookupA.contact.Id);

            // Re-registering same mobile in Temple A via service returns existing (no duplicate)
            DevoteeService.RegistrationResult resA2 = DevoteeService.registerOrLinkDevotee(inputA);
            System.assertEquals(true, resA2.isExistingDevotee);
            System.assertEquals(contactAId, resA2.contactId);

            // Database-level unique key prevents direct duplicate Contact in same Temple A
            Contact dbDup = new Contact(
                RecordTypeId = DevoteeService.getDevoteeRecordTypeId(),
                AccountId = templeAId,
                LastName = 'Duplicate',
                MobilePhone = '9876543210'
            );
            Database.SaveResult dupSr = Database.insert(dbDup, false);
            System.assert(!dupSr.isSuccess(), 'Temple_Mobile_Key__c unique constraint must block duplicate in same temple.');
        }

        // Temple B registers same mobile 9876543210 -> creates separate Contact record!
        Id contactBId;
        System.runAs(templeBAdmin) {
            DevoteeService.DevoteeInput inputB = new DevoteeService.DevoteeInput();
            inputB.firstName = 'Ravi';
            inputB.lastName = 'Kumar';
            inputB.email = 'ravi.kumar@example.com';
            inputB.mobilePhone = '9876543210';
            inputB.templeId = templeBId;
            DevoteeService.RegistrationResult resB = DevoteeService.registerOrLinkDevotee(inputB);
            contactBId = resB.contactId;

            System.assertEquals(false, resB.isExistingDevotee, 'Same mobile in Temple B must create a separate Contact.');
            System.assertNotEquals(contactAId, contactBId, 'Temple A and Temple B must hold distinct Contact records.');
            System.assertEquals('TPL-DB-9876543210', resB.templeMobileKey);
        }

        // Updating Temple Code cascades Temple_Mobile_Key__c recalculation
        System.runAs(peethamAdmin) {
            update new Account(Id = templeAId, Temple_Code__c = 'TPL-DA-NEW');
        }
        System.runAs(templeAAdmin) {
            Contact updatedC = [SELECT Temple_Mobile_Key__c FROM Contact WHERE Id = :contactAId];
            System.assertEquals('TPL-DA-NEW-9876543210', updatedC.Temple_Mobile_Key__c);
        }
        Test.stopTest();
    }

    @IsTest
    static void testBulkCsvImportAndGuards() {
        User peethamAdmin;
        User templeAdmin;
        User inventoryUser;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createRoleUser('dpa2', 'TC_Peetham_Admin', 'Peetham_Administrator');
            templeAdmin = createRoleUser('dta2', 'TC_Temple_Admin', 'Temple_Administrator');
            inventoryUser = createRoleUser('inv', 'TC_Inventory_Manager', 'Temple_Operations_Staff');
        }

        Id templeId;
        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Import Peetham',
                Temple_Code__c = 'PTH-IMP',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            Account t = TempleService.createTemple('Import Temple', 'TPL-IMP', peetham.Id, 'Devi', 'Active', null, null, templeAdmin.Id);
            templeId = t.Id;
        }

        Test.startTest();
        System.runAs(templeAdmin) {
            DevoteeService.DevoteeInput seed = new DevoteeService.DevoteeInput();
            seed.firstName = 'Meera';
            seed.lastName = 'Nair';
            seed.mobilePhone = '9845011111';
            seed.templeId = templeId;
            DevoteeService.registerOrLinkDevotee(seed);

            List<DevoteeService.DevoteeInput> rows = new List<DevoteeService.DevoteeInput>();
            DevoteeService.DevoteeInput r1 = new DevoteeService.DevoteeInput();
            r1.firstName = 'Meera';
            r1.lastName = 'Nair';
            r1.mobilePhone = '9845011111';
            rows.add(r1);

            DevoteeService.DevoteeInput r2 = new DevoteeService.DevoteeInput();
            r2.firstName = 'Suresh';
            r2.lastName = 'Reddy';
            r2.mobilePhone = '+919845022222';
            r2.communicationConsent = true;
            r2.emailOptIn = true;
            rows.add(r2);

            DevoteeService.DevoteeInput r3Dup = new DevoteeService.DevoteeInput();
            r3Dup.firstName = 'Suresh';
            r3Dup.lastName = 'Reddy';
            r3Dup.mobilePhone = '9845022222';
            rows.add(r3Dup);

            DevoteeService.DevoteeInput r4Invalid = new DevoteeService.DevoteeInput();
            r4Invalid.lastName = '';
            rows.add(r4Invalid);

            DevoteeService.ImportSummary summary = DevoteeService.importDevoteesCsv(templeId, rows);
            System.assertEquals(3, summary.totalProcessed);
            System.assertEquals(1, summary.createdContacts);
            System.assertEquals(2, summary.linkedExistingContacts);
            System.assertEquals(1, summary.failedRows);
            System.assertEquals(2, DevoteeService.searchDevotees('', templeId).size());

            Contact badConsent = new Contact(
                RecordTypeId = DevoteeService.getDevoteeRecordTypeId(),
                AccountId = templeId,
                LastName = 'InvalidConsent',
                MobilePhone = '9800000001',
                Communication_Consent__c = false,
                Email_Opt_In__c = true
            );
            Database.SaveResult sr = Database.insert(badConsent, false);
            System.assert(!sr.isSuccess(), 'Email Opt-In without master Communication Consent must be blocked.');

            Contact noAccount = new Contact(
                RecordTypeId = DevoteeService.getDevoteeRecordTypeId(),
                LastName = 'MissingTemple',
                Phone = '9800000099'
            );
            System.assert(!Database.insert(noAccount, false).isSuccess(), 'Devotee without Temple Account must fail.');

            Contact phoneOnly = new Contact(
                RecordTypeId = DevoteeService.getDevoteeRecordTypeId(),
                Primary_Temple__c = templeId,
                LastName = 'PhoneFallback',
                Phone = '09800000088'
            );
            insert phoneOnly;
            Contact insertedPhoneOnly = [SELECT AccountId, Normalized_Mobile__c, Temple_Mobile_Key__c FROM Contact WHERE Id = :phoneOnly.Id];
            System.assertEquals(templeId, insertedPhoneOnly.AccountId);
            System.assertEquals('9800000088', insertedPhoneOnly.Normalized_Mobile__c);
        }

        System.runAs(inventoryUser) {
            DevoteeService.DevoteeInput input = new DevoteeService.DevoteeInput();
            input.lastName = 'Blocked';
            input.mobilePhone = '9800000002';
            input.templeId = templeId;
            Boolean threw = false;
            try {
                DevoteeService.registerOrLinkDevotee(input);
            } catch (AuraHandledException ex) {
                threw = true;
            }
            System.assert(threw, 'Inventory Manager without TC_Manage_Devotees must be denied.');
        }
        Test.stopTest();
    }
}
