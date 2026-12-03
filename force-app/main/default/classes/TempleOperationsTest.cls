@IsTest
private class TempleOperationsTest {
    private static User createPeethamAdmin(String suffix) {
        Profile stdProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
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
            ProfileId = stdProfile.Id
        );
        insert u;
        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'TC_Peetham_Admin' LIMIT 1];
        insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        return u;
    }

    @IsTest
    static void testAllOperationsPortalStatsAndAnalytics() {
        User admin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            admin = createPeethamAdmin('ops1');
        }

        System.runAs(admin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Ops Peetham',
                Temple_Code__c = 'PTH-OPS',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            Account temple = TempleService.createTemple('Ops Temple', 'TPL-OPS', peetham.Id, 'Vishnu', 'Active', null, null, admin.Id);

            DevoteeService.DevoteeInput devIn = new DevoteeService.DevoteeInput();
            devIn.firstName = 'Arjun';
            devIn.lastName = 'Verma';
            devIn.email = 'arjun.verma@example.com';
            devIn.templeId = temple.Id;
            devIn.communicationConsent = true;
            devIn.emailOptIn = true;
            DevoteeService.RegistrationResult devRes = DevoteeService.registerOrLinkDevotee(devIn);

            Test.startTest();
            // Phase 4: Sevas
            Seva__c seva = SevaService.createSeva(temple.Id, 'Special Archana', 'Archana', 501, 5, 'Festival Archana');
            Seva_Booking__c booking = SevaService.bookSeva(seva.Id, devRes.contactId, Date.today().addDays(2), 'Morning', 2, 'Sri Acharya', 'Bharadwaja');
            System.assertEquals(1002, booking.Total_Amount__c);
            SevaService.updateBookingStatus(booking.Id, 'Completed');

            // Phase 4: Events, Event Expense & Volunteers
            Temple_Event__c ev = EventService.createEvent(
                temple.Id,
                'Maha Shivaratri',
                'Festival',
                System.now().addDays(5),
                System.now().addDays(5).addHours(6),
                'Main Mandapam',
                100,
                'Night-long prayers'
            );
            Event_Registration__c reg = EventService.registerDevoteeForEvent(ev.Id, devRes.contactId, 3);
            EventService.markAttendance(reg.Id);

            ExpenseService.ExpenseInput evExp = new ExpenseService.ExpenseInput();
            evExp.templeId = temple.Id;
            evExp.templeEventId = ev.Id;
            evExp.category = 'Event Expenses';
            evExp.amount = 1500;
            evExp.approvalStatus = 'Approved';
            ExpenseService.recordExpense(evExp);

            Volunteer_Assignment__c vol = EventService.assignVolunteer(temple.Id, ev.Id, admin.Id, null, 'Prasadam Counter');
            EventService.updateVolunteerStatus(vol.Id, 'Completed', 'Done smoothly');

            // Phase 5: Inventory, Linked Purchase Expense & Stock
            Inventory_Item__c item = InventoryService.createInventoryItem(temple.Id, 'Cow Ghee', 'GHEE-01', 'Oil & Ghee', 'Litre', 10, 5);
            Stock_Transaction__c purchaseTx = InventoryService.recordStockTransaction(item.Id, 'Purchase / Received', 5, 600, 'Dairy Corp', 'Festival purchase', true);
            System.assertNotEquals(null, purchaseTx.Related_Expense__c, 'Purchase with createExpense=true must link an Expense__c.');

            InventoryService.recordStockTransaction(item.Id, 'Issued / Consumed', 11, null, null, 'Homam use', false);
            Inventory_Item__c updatedItem = [SELECT Current_Stock__c, Is_Low_Stock__c FROM Inventory_Item__c WHERE Id = :item.Id];
            System.assertEquals(4, updatedItem.Current_Stock__c);
            System.assertEquals(true, updatedItem.Is_Low_Stock__c);

            // Anonymous Darshan Stats
            Daily_Darshan_Stat__c stat = VisitorStatService.recordDarshanStats(temple.Id, Date.today(), 1200, 'Full Day', 'Ekadashi');
            System.assertEquals(1200, stat.Visitor_Count__c);
            System.assert(!VisitorStatService.getDarshanStats(temple.Id).isEmpty());

            // Phase 5: Announcements
            AnnouncementService.createAnnouncement('Festival Schedule', 'Temple-Specific', temple.Id, 'Festival', 'Join us at 6 PM', true, true);

            // Phase 6: Devotee Portal
            DevoteePortalController.PortalCatalog cat = DevoteePortalController.getPortalCatalog(temple.Id);
            System.assert(!cat.temples.isEmpty());
            DevoteeService.RegistrationResult portalUser = DevoteePortalController.portalRegisterOrSignIn(
                temple.Id, 'Lakshmi', 'Narayanan', 'lakshmi.n@example.com', '+919800001122', true
            );
            DevoteePortalController.portalBookSeva(seva.Id, portalUser.contactId, Date.today().addDays(2), 'Evening', 1, 'Portal Sankalpam');
            DevoteePortalController.portalRegisterEvent(ev.Id, portalUser.contactId, 2);
            DevoteePortalController.DevoteeHistory portalHist = DevoteePortalController.getDevoteePortalHistory(portalUser.contactId);
            System.assertEquals(1, portalHist.sevaBookings.size());
            System.assertEquals(1, portalHist.eventRegistrations.size());

            // Devotee 360 & Consolidated Analytics
            DevoteeService.DevoteeProfile fullProfile = DevoteeService.getDevoteeProfile(devRes.contactId);
            AnalyticsController.ConsolidatedAnalytics analytics = AnalyticsController.getConsolidatedAnalytics();
            Test.stopTest();

            System.assertEquals(1, fullProfile.sevaBookings.size());
            System.assertEquals(1, fullProfile.eventRegistrations.size());
            System.assertEquals(2, analytics.totalSevaBookings);
            System.assertEquals(2, analytics.totalEventRegistrations);
            System.assertEquals(1, analytics.totalLowStockItems);
            System.assertEquals(1, [SELECT COUNT() FROM Task WHERE WhatId = :item.Id], 'Low-stock Flow must create replenishment task.');
            System.assertEquals(1, [SELECT COUNT() FROM Task WHERE WhatId = :purchaseTx.Related_Expense__c], 'Submitted Expense Flow must create approval task.');
            System.assertEquals(peetham.Name, cat.temples[0].Parent.Name);
        }
    }

    @IsTest
    static void testPortalOfferingGettersAndGuards() {
        User admin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            admin = createPeethamAdmin('ops2');
        }

        System.runAs(admin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Ops Peetham 2',
                Temple_Code__c = 'PTH-OPS2',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            Account temple = TempleService.createTemple('Ops Temple 2', 'TPL-OPS2', peetham.Id, 'Devi', 'Active', null, null, admin.Id);

            DevoteeService.DevoteeInput devIn = new DevoteeService.DevoteeInput();
            devIn.firstName = 'Radha';
            devIn.lastName = 'Krishnan';
            devIn.email = 'radha.k@example.com';
            devIn.templeId = temple.Id;
            devIn.communicationConsent = true;
            devIn.emailOptIn = true;
            DevoteeService.RegistrationResult devRes = DevoteeService.registerOrLinkDevotee(devIn);

            Seva__c seva = SevaService.createSeva(temple.Id, 'Limited Archana', 'Archana', 251, 2, 'Strict slot cap');
            Temple_Event__c ev = EventService.createEvent(
                temple.Id, 'Small Satsang', 'Pravachanam',
                System.now().addDays(3), System.now().addDays(3).addHours(2),
                'Hall 1', 2, 'Limited seats'
            );
            Inventory_Item__c item = InventoryService.createInventoryItem(temple.Id, 'Camphor', 'CAMP-02', 'Pooja Samagri', 'Kg', 5, 2);
            AnnouncementService.createAnnouncement('Global Notice', 'Peetham-Wide', null, 'General Notice', 'All branches open', true, true);
            EventService.assignVolunteer(temple.Id, ev.Id, admin.Id, devRes.contactId, 'Stage Support');

            Test.startTest();
            DonationService.DonationRecordResult offering = DevoteePortalController.portalRecordOffering(
                temple.Id, devRes.contactId, 1116, 'UPI', 'Annadanam', 'UPI-PORTAL-01', 'Family welfare'
            );
            DevoteePortalController.DevoteeHistory hist = DevoteePortalController.getDevoteePortalHistory(devRes.contactId);

            System.assertEquals(1, SevaService.getSevas(temple.Id).size());
            System.assertEquals(1, SevaService.getSevas(null).size());
            System.assertEquals(0, SevaService.getSevaBookings(temple.Id).size());
            System.assertEquals(0, SevaService.getSevaBookings(null).size());
            System.assertEquals(1, EventService.getEvents(temple.Id).size());
            System.assertEquals(1, EventService.getEvents(null).size());
            System.assertEquals(0, EventService.getEventRegistrations(ev.Id).size());
            System.assertEquals(0, EventService.getEventRegistrations(null).size());
            System.assertEquals(1, EventService.getVolunteerAssignments(temple.Id).size());
            System.assertEquals(1, EventService.getVolunteerAssignments(null).size());
            System.assertEquals(0, InventoryService.getInventoryItems(temple.Id, true).size());
            System.assertEquals(1, InventoryService.getInventoryItems(null, false).size());
            System.assertEquals(1, InventoryService.getStockTransactions(temple.Id).size());
            System.assertEquals(1, InventoryService.getStockTransactions(null).size());
            System.assertEquals(1, AnnouncementService.getAnnouncements(temple.Id).size());
            System.assertEquals(1, AnnouncementService.getAnnouncements(null).size());
            System.assertEquals(1, hist.receipts.size());
            System.assertEquals(offering.receiptNumber, hist.receipts[0].Receipt_Number__c);

            // Guard assertions: Seva capacity overflow, slot release on cancellation, Event capacity overflow, Negative stock guard
            Seva_Slot__c customSlot = SevaService.createSevaSlot(seva.Id, Date.today().addDays(4), '07:00 AM', 3);
            Seva_Booking__c slotBk = SevaService.bookSevaSlot(customSlot.Id, devRes.contactId, 2, null, 'Morning', 'Pending');
            System.assertEquals(2, [SELECT Booked_Quantity__c FROM Seva_Slot__c WHERE Id = :customSlot.Id].Booked_Quantity__c);
            SevaService.updateBookingStatus(slotBk.Id, 'Cancelled');
            System.assertEquals(0, [SELECT Booked_Quantity__c FROM Seva_Slot__c WHERE Id = :customSlot.Id].Booked_Quantity__c, 'Cancellation must release Seva_Slot__c capacity.');

            Boolean sevaBlocked = false;
            try {
                SevaService.bookSeva(seva.Id, devRes.contactId, Date.today().addDays(1), 'Morning', 5, null, null);
            } catch (AuraHandledException ex) {
                sevaBlocked = true;
            }
            System.assert(sevaBlocked, 'Seva over-capacity booking must throw AuraHandledException.');

            Boolean eventBlocked = false;
            try {
                EventService.registerDevoteeForEvent(ev.Id, devRes.contactId, 5);
            } catch (AuraHandledException ex) {
                eventBlocked = true;
            }
            System.assert(eventBlocked, 'Event over-capacity registration must throw AuraHandledException.');

            Boolean stockBlocked = false;
            try {
                InventoryService.recordStockTransaction(item.Id, 'Issued / Consumed', 50, null, null, 'Too much', false);
            } catch (DmlException ex) {
                stockBlocked = true;
            }
            System.assert(stockBlocked, 'Negative stock transaction must be blocked by StockTransactionTrigger.');

            // Low-stock alert flag set & reset upon replenishment + filtered analytics check
            InventoryService.recordStockTransaction(item.Id, 'Issued / Consumed', 4, null, null, 'Drop below min', false);
            Inventory_Item__c lowItem = [SELECT Current_Stock__c, Is_Low_Stock__c, Low_Stock_Alert_Open__c FROM Inventory_Item__c WHERE Id = :item.Id];
            System.assertEquals(1, lowItem.Current_Stock__c);
            System.assertEquals(true, lowItem.Is_Low_Stock__c);
            System.assertEquals(true, lowItem.Low_Stock_Alert_Open__c, 'Flow must open low-stock alert flag.');

            InventoryService.recordStockTransaction(item.Id, 'Purchase / Received', 5, 200, 'Supplier', 'Replenish stock', true);
            Inventory_Item__c restockedItem = [SELECT Current_Stock__c, Is_Low_Stock__c, Low_Stock_Alert_Open__c FROM Inventory_Item__c WHERE Id = :item.Id];
            System.assertEquals(6, restockedItem.Current_Stock__c);
            System.assertEquals(false, restockedItem.Is_Low_Stock__c);
            System.assertEquals(false, restockedItem.Low_Stock_Alert_Open__c, 'Reset flow must clear low-stock alert flag on replenishment.');

            AnalyticsController.ConsolidatedAnalytics fyAnalytics = AnalyticsController.getConsolidatedAnalyticsFiltered(peetham.Id, 'THIS_FY');
            AnalyticsController.ConsolidatedAnalytics todayAnalytics = AnalyticsController.getConsolidatedAnalyticsFiltered(peetham.Id, 'TODAY');
            System.assertEquals('THIS_FY', fyAnalytics.datePreset);
            System.assertEquals(1116, todayAnalytics.totalDonations, 'TODAY preset must include offering recorded today.');
            System.assertEquals(1, fyAnalytics.pendingApprovalsCount, 'Pending expense approval count must reflect submitted purchase expense.');
            Test.stopTest();
        }
    }
}
