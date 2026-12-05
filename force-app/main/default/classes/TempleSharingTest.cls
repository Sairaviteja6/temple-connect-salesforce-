@IsTest
private class TempleSharingTest {
    private static User createRoleUser(String suffix, String permSetName, Id roleId) {
        return createRoleUserWithProfile(suffix, permSetName, roleId, 'Standard User');
    }

    private static User createRoleUserWithProfile(String suffix, String permSetName, Id roleId, String profileName) {
        Profile p = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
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
            ProfileId = p.Id,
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
    static void testMultiTempleAndPeethamIsolationMatrix() {
        User peethamAdmin;
        User peethamFinance;
        User templeAAdmin;
        User templeBAdmin;
        User templeCAdmin;
        User templeCEmployee;
        User staffUser;

        System.runAs(new User(Id = UserInfo.getUserId())) {
            Id peethamRoleId = [SELECT Id FROM UserRole WHERE DeveloperName = 'Peetham_Administrator' LIMIT 1].Id;
            Id peethamFinRoleId = [SELECT Id FROM UserRole WHERE DeveloperName = 'Peetham_Finance_Administrator' LIMIT 1].Id;
            Id templeAdminRoleId = [SELECT Id FROM UserRole WHERE DeveloperName = 'Temple_Administrator' LIMIT 1].Id;
            Id staffRoleId = [SELECT Id FROM UserRole WHERE DeveloperName = 'Temple_Operations_Staff' LIMIT 1].Id;

            peethamAdmin = createRoleUserWithProfile('pa', 'TC_Peetham_Admin', peethamRoleId, 'Minimum Access - Salesforce');
            peethamFinance = createRoleUserWithProfile('pf', 'TC_Peetham_Finance_Admin', peethamFinRoleId, 'Minimum Access - Salesforce');
            templeAAdmin = createRoleUser('ta', 'TC_Temple_Admin', templeAdminRoleId);
            templeBAdmin = createRoleUser('tb', 'TC_Temple_Admin', templeAdminRoleId);
            templeCAdmin = createRoleUser('tcadm', 'TC_Temple_Admin', templeAdminRoleId);
            templeCEmployee = createRoleUser('tc', null, staffRoleId);
            staffUser = createRoleUser('stf', 'TC_Temple_Staff_Volunteer', staffRoleId);
        }

        Id peethamId;
        Id templeAId;
        Id templeBId;
        Id templeCId;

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
            Account templeC = TempleService.createTemple('Dynamic Temple C', 'TPL-ISO-C', peetham.Id, 'Rama', 'Active', null, null, templeCAdmin.Id);
            templeAId = templeA.Id;
            templeBId = templeB.Id;
            templeCId = templeC.Id;

            TempleService.ensureTempleSharingGroup(templeAId);
            TempleService.ensureTempleSharingGroup(templeBId);
            TempleService.ensureTempleSharingGroup(templeCId);
        }

        // Temple C Admin (not Peetham Admin) provisions Temple C employee!
        System.runAs(templeCAdmin) {
            TempleService.assignEmployeeToTemple(
                templeCId,
                templeCEmployee.Id,
                new List<String>{ 'TC_Temple_Accountant', 'TC_Seva_Coordinator', 'TC_Inventory_Manager' }
            );
            TempleService.syncAndVerifyTempleAccess(templeCId, templeCEmployee.Id);
        }

        Id contactAId;
        System.runAs(templeAAdmin) {
            DevoteeService.DevoteeInput devA = new DevoteeService.DevoteeInput();
            devA.firstName = 'Kiran';
            devA.lastName = 'TempleAOnly';
            devA.mobilePhone = '9811100001';
            devA.templeId = templeAId;
            contactAId = DevoteeService.registerOrLinkDevotee(devA).contactId;
        }

        Id contactBId;
        Id receiptBId;
        Id expenseBId;
        System.runAs(templeBAdmin) {
            DevoteeService.DevoteeInput devB = new DevoteeService.DevoteeInput();
            devB.firstName = 'Deepa';
            devB.lastName = 'TempleBOnly';
            devB.mobilePhone = '9811100002';
            devB.templeId = templeBId;
            contactBId = DevoteeService.registerOrLinkDevotee(devB).contactId;

            DonationService.DonationInput donB = new DonationService.DonationInput();
            donB.templeId = templeBId;
            donB.devoteeId = contactBId;
            donB.amount = 28000;
            donB.paymentMode = 'Cash';
            donB.purpose = 'General Hundi';
            receiptBId = DonationService.recordDonationAndGenerateReceipt(donB).receiptId;

            ExpenseService.ExpenseInput expB = new ExpenseService.ExpenseInput();
            expB.templeId = templeBId;
            expB.category = 'Maintenance';
            expB.amount = 5000;
            expB.approvalStatus = 'Submitted';
            expenseBId = ExpenseService.recordExpense(expB).Id;
        }

        Test.startTest();
        // 1. Temple A Admin: sees Temple A, MUST NOT see Temple B Contacts, Donations, Receipts, or Expenses
        System.runAs(templeAAdmin) {
            Set<Id> visibleTempleIds = new Set<Id>();
            for (TempleService.TempleSummary ts : TempleService.getAccessibleTemples(null)) {
                visibleTempleIds.add(ts.id);
            }
            System.assert(visibleTempleIds.contains(templeAId), 'Temple A Admin must see Temple A.');
            System.assert(!visibleTempleIds.contains(templeBId), 'Temple A Admin must NOT see Temple B.');
            System.assert(!visibleTempleIds.contains(templeCId), 'Temple A Admin must NOT see Temple C.');

            System.assertEquals(0, [SELECT COUNT() FROM Contact WHERE Id = :contactBId], 'Temple A Admin must NOT query Temple B Contact.');
            System.assertEquals(0, [SELECT COUNT() FROM Donation__c WHERE Temple__c = :templeBId], 'Temple A Admin must NOT query Temple B Donations.');

            Boolean profileBlocked = false;
            try {
                DevoteeService.getDevoteeProfile(contactBId);
            } catch (AuraHandledException ex) {
                profileBlocked = true;
            }
            System.assert(profileBlocked, 'Direct DevoteeService.getDevoteeProfile against Temple B Contact must be denied.');

            Boolean receiptBlocked = false;
            try {
                DonationService.getReceiptDetails(receiptBId);
            } catch (AuraHandledException ex) {
                receiptBlocked = true;
            }
            System.assert(receiptBlocked, 'Direct DonationService.getReceiptDetails against Temple B Receipt must be denied.');

            Boolean expenseBlocked = false;
            try {
                ExpenseService.updateExpenseStatus(expenseBId, 'Approved');
            } catch (AuraHandledException ex) {
                expenseBlocked = true;
            }
            System.assert(expenseBlocked, 'Direct ExpenseService.updateExpenseStatus against Temple B Expense must be denied.');

            Boolean crossWriteBlocked = false;
            try {
                DonationService.DonationInput badDon = new DonationService.DonationInput();
                badDon.templeId = templeBId;
                badDon.isAnonymous = true;
                badDon.amount = 100;
                DonationService.recordDonationAndGenerateReceipt(badDon);
            } catch (AuraHandledException ex) {
                crossWriteBlocked = true;
            }
            System.assert(crossWriteBlocked, 'Cross-temple donation write must be denied.');

            // Cross-temple basic devotee discovery (Name & Mobile only; zero donations/sevas exposed)
            DevoteeService.MobileLookupResult netLookup = DevoteeService.searchDevoteeByMobile(templeAId, '9811100002');
            System.assertEquals(true, netLookup.found, 'Temple A must discover Temple B devotee basic info by mobile.');
            System.assertEquals(true, netLookup.foundInOtherTemple);
            System.assertEquals(0, netLookup.donations.size(), 'Temple B donations must NOT be returned to Temple A.');
            System.assertEquals(0, netLookup.sevaBookings.size(), 'Temple B seva bookings must NOT be returned to Temple A.');

            List<DevoteeService.NetworkDevoteeSummary> netRows = DevoteeService.searchPeethamDevotees('Deepa', null);
            Boolean sawDeepa = false;
            for (DevoteeService.NetworkDevoteeSummary nd : netRows) {
                if (nd.id == contactBId) {
                    sawDeepa = true;
                    System.assertEquals(false, nd.isLocalTemple);
                }
            }
            System.assert(sawDeepa, 'Temple A Devotee CRM directory must surface Temple B basic devotee row.');
        }

        // 2. Dynamically provisioned Temple C employee (single login + multi-PS) operates on Temple C, blocked on Temple B
        System.runAs(templeCEmployee) {
            DevoteeService.DevoteeInput devC = new DevoteeService.DevoteeInput();
            devC.firstName = 'Surya';
            devC.lastName = 'TempleC';
            devC.mobilePhone = '9811100003';
            devC.templeId = templeCId;
            Id contactCId = DevoteeService.registerOrLinkDevotee(devC).contactId;

            DonationService.DonationInput donC = new DonationService.DonationInput();
            donC.templeId = templeCId;
            donC.devoteeId = contactCId;
            donC.amount = 1500;
            donC.paymentMode = 'UPI';
            DonationService.DonationRecordResult resC = DonationService.recordDonationAndGenerateReceipt(donC);
            System.assertNotEquals(null, resC.receiptId);
            System.assertEquals(0, [SELECT COUNT() FROM Contact WHERE Id = :contactBId]);
        }

        // 3. Peetham Admin & Peetham Finance Admin: see Peetham + Temples directory + aggregates ONLY; 0 Contacts/Donations/Receipts/Expenses/Tasks
        System.runAs(peethamAdmin) {
            System.assertEquals(3, TempleService.getAccessibleTemples(peethamId).size());
            System.assertEquals(0, [SELECT COUNT() FROM Contact WHERE Id IN (:contactAId, :contactBId)], 'Peetham Admin must NOT see individual Devotee Contacts.');
            System.assertEquals(0, [SELECT COUNT() FROM Donation__c], 'Peetham Admin must NOT see individual Donations.');
            System.assertEquals(0, [SELECT COUNT() FROM Donation_Receipt__c], 'Peetham Admin must NOT see individual Receipts.');
            System.assertEquals(0, [SELECT COUNT() FROM Expense__c], 'Peetham Admin must NOT see individual Expenses.');
            System.assertEquals(0, [SELECT COUNT() FROM Task WHERE WhatId = :expenseBId], 'Peetham Admin must NOT see subordinate temple Tasks.');

            AnalyticsController.ConsolidatedAnalytics summary = AnalyticsController.getConsolidatedAnalyticsFiltered(peethamId, 'ALL');
            System.assertEquals(29500, summary.totalDonations, 'Peetham Admin must still receive aggregated totals across Temples B and C.');

            // Verify all Peetham console backend calls succeed with Minimum Access + TC_Peetham_Admin
            System.assertEquals(true, TempleService.getCurrentUserContext().canManageTemples);
            System.assertEquals(3, TempleService.getOrganizationDashboardMetrics(peethamId).totalTemples);
            System.assert(!TempleService.getInternalUsers().isEmpty());
            System.assertEquals(29500, DonationService.getIncomeExpenditureStatementByOrg(peethamId, null, null, null).totalIncome);
            System.assertNotEquals(null, AnnouncementService.getAnnouncements(null));
        }

        System.runAs(peethamFinance) {
            System.assertEquals(0, [SELECT COUNT() FROM Contact], 'Peetham Finance Admin must NOT see Contacts.');
            System.assertEquals(0, [SELECT COUNT() FROM Donation__c], 'Peetham Finance Admin must NOT see individual Donations.');
            AnalyticsController.ConsolidatedAnalytics summary = AnalyticsController.getConsolidatedAnalyticsFiltered(peethamId, 'ALL');
            System.assertEquals(29500, summary.totalDonations);
            System.assertEquals(29500, DonationService.getIncomeExpenditureStatementByOrg(peethamId, null, null, null).totalIncome);
        }

        // 4. Staff volunteer without financial/analytics permissions is blocked from analytics & donations
        System.runAs(staffUser) {
            Boolean analBlocked = false;
            try {
                AnalyticsController.getConsolidatedAnalyticsFiltered(null, 'ALL');
            } catch (AuraHandledException ex) {
                analBlocked = true;
            }
            System.assert(analBlocked, 'Staff volunteer must be denied consolidated analytics.');
        }

        // 5. Moving a Contact between Temples updates ContactShare and revokes old Temple share
        System.runAs(new User(Id = UserInfo.getUserId())) {
            update new Contact(Id = contactAId, AccountId = templeBId, Primary_Temple__c = templeBId);
        }
        System.runAs(templeAAdmin) {
            System.assertEquals(0, [SELECT COUNT() FROM Contact WHERE Id = :contactAId], 'Moved Contact must no longer be visible to Temple A Admin.');
        }
        System.runAs(templeBAdmin) {
            System.assertEquals(1, [SELECT COUNT() FROM Contact WHERE Id = :contactAId], 'Moved Contact must become visible to Temple B Admin.');
        }
        Test.stopTest();
    }
}
