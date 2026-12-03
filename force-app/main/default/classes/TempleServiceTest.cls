@IsTest
private class TempleServiceTest {
    private static User createStandardUser(String aliasSuffix, String permSetName) {
        Profile stdProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        String uniqueSuffix = String.valueOf(DateTime.now().getTime()) + aliasSuffix;
        User u = new User(
            FirstName = 'Test',
            LastName = 'User_' + aliasSuffix,
            Alias = ('tu' + aliasSuffix).left(8),
            Email = 'testuser_' + uniqueSuffix + '@templeconnect.example.com',
            Username = 'testuser_' + uniqueSuffix + '@templeconnect.example.com',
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
    static void testCreateUpdateAndDashboards() {
        User peethamAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createStandardUser('pa', 'TC_Peetham_Admin');
        }

        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Sri Sharada Peetham',
                Temple_Code__c = 'PEETH-01',
                Operational_Status__c = 'Active'
            );
            insert peetham;

            Test.startTest();
            Account customOrg = TempleService.createParentOrganization(
                'Kanchi Kamakoti Peetham',
                'ORG-KNC-T',
                'Peetham',
                'Kanchipuram',
                'Tamil Nadu',
                '87 official directory entries',
                'https://www.kamakoti.org/'
            );
            Account templeA = TempleService.createTemple(
                'Sri Ganesha Temple',
                'tpl-a',
                peetham.Id,
                'Lord Ganesha',
                'Active',
                'ganesha@templeconnect.example.com',
                '+919876543210',
                peethamAdmin.Id
            );

            Account updated = TempleService.updateTempleDetails(
                templeA.Id,
                'Under Maintenance',
                'Lord Siddhi Vinayaka',
                '06:00 AM - 08:00 PM',
                peethamAdmin.Id
            );

            Account independentTemple = TempleService.createTempleWithClassification(
                'Independent Shrine',
                'IND-01',
                null,
                'Lord Shiva',
                'Active',
                'Temple',
                'Independent',
                'Unverified',
                'Pune',
                'Maharashtra',
                null,
                null,
                null,
                peethamAdmin.Id
            );
            Organization_Temple_Relationship__c secRel = TempleService.linkOrganizationRelationship(
                customOrg.Id,
                templeA.Id,
                'Affiliated',
                'Verified',
                'https://www.kamakoti.org/'
            );
            List<Organization_Temple_Relationship__c> relList = TempleService.getOrganizationRelationships(null, templeA.Id);

            TempleService.PeethamDashboardData pDash = TempleService.getPeethamDashboardMetrics();
            TempleService.PeethamDashboardData orgDash = TempleService.getOrganizationDashboardMetrics(peetham.Id);
            TempleService.TempleDashboardData tDash = TempleService.getTempleDashboardMetrics(templeA.Id);
            List<TempleService.UserOption> users = TempleService.getInternalUsers();
            Test.stopTest();

            System.assertEquals('Peetham', customOrg.Organization_Type__c);
            System.assertEquals(1, orgDash.totalTemples);
            System.assertEquals(1, orgDash.unverifiedInstitutionsCount);
            System.assertNotEquals(null, independentTemple.Id);
            System.assertNotEquals(null, secRel.Id);
            System.assertEquals(2, relList.size());

            System.assertEquals('TPL-A', templeA.Temple_Code__c);
            System.assertEquals('Under Maintenance', updated.Operational_Status__c);
            System.assertEquals(2, pDash.totalTemples);
            System.assertEquals(1, pDash.activeTemples);
            System.assertEquals(1, pDash.affiliatedTemplesCount);
            System.assertEquals(2, pDash.unverifiedInstitutionsCount);
            System.assertEquals('Sri Ganesha Temple', tDash.temple.name);
            System.assert(!users.isEmpty(), 'Should return active internal users.');
        }
    }

    @IsTest
    static void testTempleValidationRulesAndPermissionGuard() {
        User staffUser;
        User peethamAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createStandardUser('pa2', 'TC_Peetham_Admin');
            staffUser = createStandardUser('stf', 'TC_Temple_Staff_Volunteer');
        }

        Id peethamId;
        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Central Peetham',
                Temple_Code__c = 'PEETH-02',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            peethamId = peetham.Id;

            Account invalidTemple = new Account(
                RecordTypeId = TempleService.getTempleRecordTypeId(),
                Name = 'Orphan Temple',
                Temple_Code__c = 'ORPH-01'
            );
            Database.SaveResult sr = Database.insert(invalidTemple, false);
            System.assert(!sr.isSuccess(), 'Temple without Parent Peetham should fail validation.');
        }

        System.runAs(staffUser) {
            Boolean threwException = false;
            try {
                TempleService.createTemple('Unauthorized Temple', 'UNAUTH', peethamId, null, 'Active', null, null, null);
            } catch (AuraHandledException ex) {
                threwException = true;
            }
            System.assert(threwException, 'Staff without TC_Manage_Temples should not be allowed to create temples.');
        }
    }
}
