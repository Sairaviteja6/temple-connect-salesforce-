@IsTest
private class TempleServiceTest {
    private static User createRoleUser(String aliasSuffix, String permSetName, String roleDevName) {
        Profile stdProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        Id roleId = [SELECT Id FROM UserRole WHERE DeveloperName = :roleDevName LIMIT 1].Id;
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
    static void testCreateUpdateDashboardsAndDynamicGroupProvisioning() {
        User peethamAdmin;
        User templeAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createRoleUser('pa', 'TC_Peetham_Admin', 'Peetham_Administrator');
            templeAdmin = createRoleUser('ta', 'TC_Temple_Admin', 'Temple_Administrator');
        }

        Id peethamId;
        Id templeAId;
        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Sri Sharada Peetham',
                Temple_Code__c = 'PEETH-01',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            peethamId = peetham.Id;

            Account customOrg = TempleService.createParentOrganization(
                'Kanchi Kamakoti Peetham',
                'ORG-KNC-T',
                'Peetham',
                'Verified',
                'Kanchipuram',
                'Tamil Nadu',
                '87 official directory entries',
                'https://www.kamakoti.org/'
            );
            System.assertEquals('Peetham', customOrg.Organization_Type__c);

            Account templeA = TempleService.createTemple(
                'Sri Ganesha Temple',
                'tpl-dyn-a',
                peetham.Id,
                'Lord Ganesha',
                'Active',
                'ganesha@templeconnect.example.com',
                '+919876543210',
                templeAdmin.Id
            );
            templeAId = templeA.Id;
            System.assertEquals('TPL-DYN-A', templeA.Temple_Code__c);
        }

        Test.startTest();
        // Peetham Admin initializes Public Group on new Temple, but is DENIED employee provisioning
        System.runAs(peethamAdmin) {
            Id grpId = TempleService.ensureTempleSharingGroup(templeAId);
            System.assertNotEquals(null, grpId, 'Dynamic Public Group must be created synchronously.');

            Boolean peethamBlocked = false;
            try {
                TempleService.assignEmployeeToTemple(
                    templeAId,
                    templeAdmin.Id,
                    new List<String>{ 'TC_Temple_Admin' }
                );
            } catch (AuraHandledException ex) {
                peethamBlocked = true;
            }
            System.assert(peethamBlocked, 'Peetham Admin must NOT provision temple employees.');

            Account updated = TempleService.updateTempleDetails(
                templeAId,
                'Under Maintenance',
                'Lord Siddhi Vinayaka',
                '06:00 AM - 08:00 PM',
                templeAdmin.Id
            );
            System.assertEquals('Under Maintenance', updated.Operational_Status__c);

            TempleService.PeethamDashboardData pDash = TempleService.getPeethamDashboardMetrics();
            TempleService.PeethamDashboardData orgDash = TempleService.getOrganizationDashboardMetrics(peethamId);
            System.assertEquals(1, orgDash.totalTemples);
            System.assertEquals(0, orgDash.totalUniqueDevotees, 'Peetham metrics must not expose Devotee counts.');
            System.assert(pDash.totalTemples >= 1);
            System.assert(!TempleService.getInternalUsers().isEmpty());
        }

        // Temple Admin provisions employees inside their assigned Temple (setup then non-setup transaction)
        TempleSharingService.ProvisionResult prov;
        System.runAs(templeAdmin) {
            prov = TempleService.assignEmployeeToTemple(
                templeAId,
                templeAdmin.Id,
                new List<String>{ 'TC_Temple_Admin', 'TC_Temple_Accountant' }
            );
            System.assertEquals(true, prov.groupMemberVerified);
            System.assertEquals(2, prov.assignedPermissionSets.size());
        }

        System.runAs(templeAdmin) {
            Boolean verified = TempleService.syncAndVerifyTempleAccess(templeAId, templeAdmin.Id);
            System.assertEquals(true, verified);

            TempleService.TempleDashboardData tDash = TempleService.getTempleDashboardMetrics(templeAId);
            System.assertEquals('Sri Ganesha Temple', tDash.temple.name);
        }
        Test.stopTest();
    }

    @IsTest
    static void testTempleValidationRulesAndPermissionGuard() {
        User staffUser;
        User peethamAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createRoleUser('pa2', 'TC_Peetham_Admin', 'Peetham_Administrator');
            staffUser = createRoleUser('stf', 'TC_Temple_Staff_Volunteer', 'Temple_Operations_Staff');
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
            System.assert(threwException, 'Staff without TC_Manage_Temples must not be allowed to create temples.');
        }
    }
}
