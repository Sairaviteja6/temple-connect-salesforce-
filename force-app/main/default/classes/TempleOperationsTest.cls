@IsTest
private class TempleOperationsTest {
    private static User createRoleUser(String suffix, String permSetName, String roleDevName) {
        Profile stdProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        Id roleId = [SELECT Id FROM UserRole WHERE DeveloperName = :roleDevName LIMIT 1].Id;
        String uniq = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Ops',
            LastName = 'Test_' + suffix,
            Alias = ('op' + suffix).left(8),
            Email = 'opstest_' + uniq + '@templeconnect.example.com',
            Username = 'opstest_' + uniq + '@templeconnect.example.com',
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
    static void testSevasPrasadamAccountingAndPeethamSummary() {
        User peethamAdmin;
        User templeAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createRoleUser('opa', 'TC_Peetham_Admin', 'Peetham_Administrator');
            templeAdmin = createRoleUser('ota', 'TC_Temple_Admin', 'Temple_Administrator');
        }

        Id peethamId;
        Id templeId;
        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Ops Peetham',
                Temple_Code__c = 'PTH-OPS',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            peethamId = peetham.Id;
            Account temple = TempleService.createTemple('Ops Temple', 'TPL-OPS', peetham.Id, 'Vishnu', 'Active', null, null, templeAdmin.Id);
            templeId = temple.Id;
            TempleService.ensureTempleSharingGroup(templeId);
        }

        System.runAs(templeAdmin) {
            DevoteeService.DevoteeInput devIn = new DevoteeService.DevoteeInput();
            devIn.firstName = 'Arjun';
            devIn.lastName = 'Verma';
            devIn.mobilePhone = '9800001122';
            devIn.templeId = templeId;
            devIn.communicationConsent = true;
            DevoteeService.RegistrationResult devRes = DevoteeService.registerOrLinkDevotee(devIn);

            // Donation: Rs 50,000
            DonationService.DonationInput donIn = new DonationService.DonationInput();
            donIn.templeId = templeId;
            donIn.devoteeId = devRes.contactId;
            donIn.amount = 50000;
            donIn.paymentMode = 'UPI';
            donIn.purpose = 'General Hundi';
            DonationService.recordDonationAndGenerateReceipt(donIn);

            // Seva workflow: Requested -> Confirmed -> Completed (Paid Seva Fee: Rs 10,000) + Cancelled (Rs 0)
            Seva__c seva = SevaService.createSeva(templeId, 'Maha Abhishekam', 'Abhishekam', 5000, 10, 'Special Seva');
            Seva_Booking__c bk1 = SevaService.bookSeva(seva.Id, devRes.contactId, Date.today(), 'Morning', 2, 'Sri Acharya', 'Bharadwaja');
            System.assertEquals('Requested', bk1.Status__c, 'Employee-created booking must start as Requested.');
            SevaService.updateBookingStatus(bk1.Id, 'Confirmed');
            SevaService.updateBookingStatus(bk1.Id, 'Completed');

            Seva_Booking__c bkCancelled = SevaService.bookSeva(seva.Id, devRes.contactId, Date.today(), 'Evening', 1, null, null);
            SevaService.updateBookingStatus(bkCancelled.Id, 'Cancelled');
            Seva_Slot__c optSlot = SevaService.createSevaSlot(seva.Id, Date.today().addDays(2), '08:00 AM', 5);
            Seva_Booking__c slotBk = SevaService.bookSevaSlot(optSlot.Id, devRes.contactId, 1, null, 'Morning slot', 'Requested');
            System.assertEquals(1, [SELECT Booked_Quantity__c FROM Seva_Slot__c WHERE Id = :optSlot.Id].Booked_Quantity__c);
            SevaService.updateBookingStatus(slotBk.Id, 'Cancelled');
            System.assert(!SevaService.getSevas(templeId).isEmpty());
            System.assert(!SevaService.getSevaSlots(seva.Id, templeId, Date.today()).isEmpty());
            System.assert(!SevaService.getSevaBookings(templeId).isEmpty());

            // Prasadam Inventory & Accounting:
            // Start 100 -> Purchase 500 (linked Expense Rs 20,000, Approved) -> Free Distribution 200 (Rs 0) -> Sale 100 (Sale_Amount = Rs 5,000) -> Wastage 10 -> Adjustment Decrease 10 -> Adjustment Increase 20 = 300
            Inventory_Item__c laddu = InventoryService.createInventoryItem(templeId, 'Tirupati Laddu', 'LADDU-01', 'Prasadam Ingredients', 'Piece', 100, 150);
            Test.startTest();
            Stock_Transaction__c purTx = InventoryService.recordStockMovement(laddu.Id, 'Purchase', 500, 40, null, null, 'Ghee Corp', 'Prepare prasadam', true);
            System.assertNotEquals(null, purTx.Related_Expense__c);
            ExpenseService.updateExpenseStatus(purTx.Related_Expense__c, 'Approved');

            InventoryService.recordStockMovement(laddu.Id, 'Free Distribution', 200, null, null, null, null, 'Annadanam free distribution', false);
            InventoryService.recordStockMovement(laddu.Id, 'Sale', 100, null, 5000, null, null, 'Counter prasadam sale', false);
            InventoryService.recordStockMovement(laddu.Id, 'Wastage', 10, null, null, null, null, 'Spoilage', false);
            InventoryService.recordStockMovement(laddu.Id, 'Adjustment', 10, null, null, 'Decrease', null, 'Audit correction down', false);
            InventoryService.recordStockMovement(laddu.Id, 'Adjustment', 20, null, null, 'Increase', null, 'Audit correction up', false);

            Inventory_Item__c closingLaddu = [SELECT Current_Stock__c, Is_Low_Stock__c, Low_Stock_Alert_Open__c FROM Inventory_Item__c WHERE Id = :laddu.Id];
            System.assertEquals(300, closingLaddu.Current_Stock__c, 'Closing stock must equal 100 + 500 - 200 - 100 - 10 - 10 + 20 = 300.');
            System.assert(!InventoryService.getInventoryItems(templeId, false).isEmpty());
            System.assert(!InventoryService.getStockTransactions(templeId).isEmpty());

            // Negative stock guard
            Boolean stockBlocked = false;
            try {
                InventoryService.recordStockMovement(laddu.Id, 'Sale', 500, null, 1000, null, null, 'Too high', false);
            } catch (DmlException ex) {
                stockBlocked = true;
            }
            System.assert(stockBlocked, 'Stock below zero must be blocked.');

            // Low-stock trigger + reset Flow verification
            Inventory_Item__c camphor = InventoryService.createInventoryItem(templeId, 'Camphor', 'CAMP-02', 'Pooja Samagri', 'Kg', 5, 2);
            InventoryService.recordStockMovement(camphor.Id, 'Wastage', 4, null, null, null, null, 'Drop below min', false);
            System.assertEquals(true, [SELECT Low_Stock_Alert_Open__c FROM Inventory_Item__c WHERE Id = :camphor.Id].Low_Stock_Alert_Open__c);
            InventoryService.recordStockMovement(camphor.Id, 'Purchase', 5, 100, null, null, 'Vendor', 'Restock', false);
            System.assertEquals(false, [SELECT Low_Stock_Alert_Open__c FROM Inventory_Item__c WHERE Id = :camphor.Id].Low_Stock_Alert_Open__c);

            // Net Operating Surplus = Donations (50,000) + Paid Seva Fees (10,000) + Prasadam Sales (5,000) - Expenses (20,000) = 45,000
            DonationService.FinancialSummary fin = DonationService.getFinancialSummary(templeId);
            System.assertEquals(50000, fin.totalDonations);
            System.assertEquals(10000, fin.totalSevaFees);
            System.assertEquals(5000, fin.totalPrasadamSales);
            System.assertEquals(20000, fin.totalExpenses);
            System.assertEquals(45000, fin.netBalance);

            // Devotee profile preserves Donation + Seva history
            DevoteeService.DevoteeProfile prof = DevoteeService.getDevoteeProfile(devRes.contactId);
            System.assertEquals(1, prof.donations.size());
            System.assertEquals(3, prof.sevaBookings.size());

            AnnouncementService.createAnnouncement('Festival Notice', 'Temple-Specific', templeId, 'Festival', 'Open at 6 AM', true, true);
            System.assertEquals(1, AnnouncementService.getAnnouncements(templeId).size());
            Temple_Membership__c legacyShimmed = new Temple_Membership__c(Devotee__c = devRes.contactId, Temple__c = templeId);
            insert legacyShimmed;
        }

        // Peetham Admin gets aggregate-only totals with exact Net Operating Surplus = 45,000
        System.runAs(peethamAdmin) {
            AnalyticsController.ConsolidatedAnalytics peethamSummary = AnalyticsController.getConsolidatedAnalyticsFiltered(peethamId, 'THIS_FY');
            System.assertEquals(true, peethamSummary.isAggregateOnlyView);
            System.assertEquals(50000, peethamSummary.totalDonations);
            System.assertEquals(10000, peethamSummary.totalSevaRevenue);
            System.assertEquals(5000, peethamSummary.totalPrasadamSales);
            System.assertEquals(20000, peethamSummary.totalExpenses);
            System.assertEquals(45000, peethamSummary.netBalance);
            System.assertEquals(45000, AnalyticsController.getPeethamIncomeExpenditureStatement(peethamId, Date.today().toStartOfMonth(), Date.today()).netSurplus);
            Test.stopTest();
        }
    }

    @IsTest
    static void testAnalyticsPresetsAndAnnouncements() {
        User peethamAdmin;
        User templeAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createRoleUser('apa', 'TC_Peetham_Admin', 'Peetham_Administrator');
            templeAdmin = createRoleUser('ata', 'TC_Temple_Admin', 'Temple_Administrator');
        }

        Id peethamId;
        Id templeId;
        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Preset Peetham',
                Temple_Code__c = 'PTH-PRS',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            peethamId = peetham.Id;
            Account temple = TempleService.createTemple('Preset Temple', 'TPL-PRS', peetham.Id, 'Devi', 'Active', null, null, templeAdmin.Id);
            templeId = temple.Id;
            TempleService.ensureTempleSharingGroup(templeId);
        }

        System.runAs(templeAdmin) {
            DevoteeService.DevoteeInput devIn = new DevoteeService.DevoteeInput();
            devIn.firstName = 'Radha';
            devIn.lastName = 'Krishnan';
            devIn.email = 'radha.k@example.com';
            devIn.mobilePhone = '9844012345';
            devIn.templeId = templeId;
            devIn.communicationConsent = true;
            devIn.emailOptIn = true;
            Id devId = DevoteeService.registerOrLinkDevotee(devIn).contactId;

            DonationService.DonationInput dIn = new DonationService.DonationInput();
            dIn.templeId = templeId;
            dIn.devoteeId = devId;
            dIn.amount = 2000;
            dIn.paymentMode = 'Cash';
            DonationService.recordDonationAndGenerateReceipt(dIn);

            Test.startTest();
            AnnouncementService.createAnnouncement('Temple Notice', 'Temple-Specific', templeId, 'Festival', 'Temple darshan', true, true);
            System.assert(AnalyticsController.getConsolidatedAnalyticsFiltered(null, 'ALL').totalDonations >= 2000);
        }

        System.runAs(peethamAdmin) {
            AnnouncementService.createAnnouncement('Global Notice', 'Peetham-Wide', null, 'General Notice', 'All open', true, false);
            System.assert(!AnnouncementService.getAnnouncements(null).isEmpty());
            System.assertEquals(2000, AnalyticsController.getConsolidatedAnalytics().totalDonations);
            System.assertEquals(2000, AnalyticsController.getConsolidatedAnalyticsByOrg(peethamId).totalDonations);
            System.assertEquals(2000, AnalyticsController.getConsolidatedAnalyticsFiltered(peethamId, 'TODAY').totalDonations);
            System.assertEquals(2000, AnalyticsController.getConsolidatedAnalyticsFiltered(peethamId, 'THIS_WEEK').totalDonations);
            System.assertEquals(2000, AnalyticsController.getConsolidatedAnalyticsFiltered(peethamId, 'THIS_MONTH').totalDonations);
            Test.stopTest();
        }
    }
}
