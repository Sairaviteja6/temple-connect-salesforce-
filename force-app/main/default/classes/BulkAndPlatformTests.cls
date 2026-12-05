@IsTest
private class BulkAndPlatformTests {
    @IsTest
    static void testBulk200DevoteeContactsAndGovernorLimits() {
        Account peetham = TempleTestDataFactory.createPeetham('Bulk Peetham', 'BLK-PTH', true);
        Account temple = TempleTestDataFactory.createTemple(
            peetham.Id,
            'Bulk Temple',
            'BLK-TPL',
            UserInfo.getUserId(),
            true
        );

        List<Contact> devotees = TempleTestDataFactory.createDevotees(temple.Id, 200, false);

        Test.startTest();
        insert devotees;
        Integer queriesAfterBulkInsert = Limits.getQueries();
        Integer dmlAfterBulkInsert = Limits.getDmlStatements();
        System.debug(LoggingLevel.INFO, 'BULK_200_PROOF|SOQL=' + queriesAfterBulkInsert + '|DML=' + dmlAfterBulkInsert);
        Test.stopTest();

        List<Contact> persisted = [
            SELECT Id, Normalized_Mobile__c, Temple_Mobile_Key__c
            FROM Contact
            WHERE AccountId = :temple.Id
        ];
        System.assertEquals(200, persisted.size(), 'All 200 devotee contacts must be inserted.');
        for (Contact c : persisted) {
            System.assertNotEquals(null, c.Normalized_Mobile__c, 'Normalized mobile must be populated.');
            System.assert(
                c.Temple_Mobile_Key__c != null && c.Temple_Mobile_Key__c.startsWith('BLK-TPL-'),
                'Composite key must include normalized temple code prefix.'
            );
        }
        System.assert(
            queriesAfterBulkInsert < 25,
            'Bulk insert SOQL queries must stay low and constant, observed: ' + queriesAfterBulkInsert
        );
        System.assert(
            dmlAfterBulkInsert < 15,
            'Bulk insert DML statements must stay low and constant, observed: ' + dmlAfterBulkInsert
        );
    }

    @IsTest
    static void testBulk200DonationsAndTempleCodeCascade() {
        Account peetham = TempleTestDataFactory.createPeetham('Bulk Fin Peetham', 'BFN-PTH', true);
        Account temple = TempleTestDataFactory.createTemple(
            peetham.Id,
            'Bulk Fin Temple',
            'BFN-TPL',
            UserInfo.getUserId(),
            true
        );
        List<Contact> devotees = TempleTestDataFactory.createDevotees(temple.Id, 200, true);
        List<Donation__c> donations = TempleTestDataFactory.createDonations(
            temple.Id,
            devotees[0].Id,
            200,
            1001,
            false
        );

        Test.startTest();
        insert donations;
        temple.Temple_Code__c = 'BFN-NEW';
        update temple;
        Integer queriesUsed = Limits.getQueries();
        Test.stopTest();

        System.assertEquals(
            200,
            [SELECT COUNT() FROM Donation__c WHERE Temple__c = :temple.Id],
            'All 200 donations should be inserted.'
        );
        List<Contact> updatedContacts = [
            SELECT Temple_Mobile_Key__c
            FROM Contact
            WHERE AccountId = :temple.Id
            LIMIT 10
        ];
        for (Contact c : updatedContacts) {
            System.assert(
                c.Temple_Mobile_Key__c.startsWith('BFN-NEW-'),
                'AccountTriggerHandler must cascade Temple_Code__c updates to child contacts.'
            );
        }
        System.assert(queriesUsed < 40, 'Combined bulk operations must stay well below SOQL limit.');
    }

    @IsTest
    static void testTriggerFrameworkSwitchBypassAndConfig() {
        Account peetham = TempleTestDataFactory.createPeetham('Switch Peetham', 'SWT-PTH', true);
        Account temple = TempleTestDataFactory.createTemple(
            peetham.Id,
            'Switch Temple',
            'SWT-TPL',
            UserInfo.getUserId(),
            true
        );

        System.assertEquals(true, TempleTriggerConfig.areTriggersEnabled(), 'Default triggers must be enabled.');
        System.assert(TempleTriggerConfig.getHighValueDonationThreshold() >= 25000, 'Threshold should read from CMT.');
        System.assert(TempleTriggerConfig.getLowStockBatchSize() >= 1, 'Batch size should read from CMT.');

        Test.startTest();
        TempleTriggerConfig.testTriggersEnabledOverride = false;
        Contact skipped = TempleTestDataFactory.createDevotee(temple.Id, 'Skipped', 'Trigger', '9811112222', true);
        Contact checkSkipped = [
            SELECT Normalized_Mobile__c
            FROM Contact
            WHERE Id = :skipped.Id
        ];
        System.assertEquals(
            null,
            checkSkipped.Normalized_Mobile__c,
            'When trigger switch is off, ContactTriggerHandler should skip normalization.'
        );

        TempleTriggerConfig.testTriggersEnabledOverride = null;
        TriggerHandlerBase.bypass('ContactTriggerHandler');
        Contact bypassed = TempleTestDataFactory.createDevotee(temple.Id, 'Bypassed', 'Handler', '9811113333', true);
        Contact checkBypassed = [
            SELECT Normalized_Mobile__c
            FROM Contact
            WHERE Id = :bypassed.Id
        ];
        System.assertEquals(
            null,
            checkBypassed.Normalized_Mobile__c,
            'When handler is bypassed, normalization should skip.'
        );
        TriggerHandlerBase.clearBypass('ContactTriggerHandler');
        TriggerHandlerBase.clearAllBypasses();
        TriggerHandlerBase.resetGuards();

        bypassed.MobilePhone = '9811114444';
        update bypassed;
        Contact afterEnable = [
            SELECT Normalized_Mobile__c, Temple_Mobile_Key__c
            FROM Contact
            WHERE Id = :bypassed.Id
        ];
        System.assertEquals('9811114444', afterEnable.Normalized_Mobile__c);
        Test.stopTest();
    }

    @IsTest
    static void testValidationBypassCustomPermission() {
        User stdUser = TempleTestDataFactory.createTestUserWithPermissionSets(
            'nobp',
            new List<String>{ 'TC_Temple_Admin' }
        );
        User bypassUser = TempleTestDataFactory.createTestUserWithPermissionSets(
            'bpusr',
            new List<String>{ 'TC_Temple_Admin', 'TC_Validation_Bypass' }
        );

        Account peetham;
        Account temple;
        System.runAs(stdUser) {
            peetham = TempleTestDataFactory.createPeetham('Val Peetham', 'VAL-PTH', true);
            temple = TempleTestDataFactory.createTemple(
                peetham.Id,
                'Val Temple',
                'VAL-TPL',
                stdUser.Id,
                true
            );
        }

        Test.startTest();
        Boolean failedWithoutBypass = false;
        System.runAs(stdUser) {
            try {
                TempleTestDataFactory.createExpense(temple.Id, -100, 'Draft', true);
            } catch (DmlException ex) {
                failedWithoutBypass = true;
            }
        }
        System.assertEquals(true, failedWithoutBypass, 'Negative expense must fail validation without bypass.');

        System.runAs(bypassUser) {
            Expense__c bypassedExp = TempleTestDataFactory.createExpense(temple.Id, -100, 'Draft', true);
            System.assertNotEquals(null, bypassedExp.Id, 'User with TC_Bypass_Validation should bypass validation.');
        }
        Test.stopTest();
    }

    @IsTest
    static void testOopNotifiersAndLowStockBatch() {
        Account peetham = TempleTestDataFactory.createPeetham('OOP Peetham', 'OOP-PTH', true);
        Account temple = TempleTestDataFactory.createTemple(
            peetham.Id,
            'OOP Temple',
            'OOP-TPL',
            UserInfo.getUserId(),
            true
        );
        Inventory_Item__c lowItem = TempleTestDataFactory.createInventoryItem(
            temple.Id,
            'Pure Ghee',
            'GHEE-001',
            2,
            10,
            true
        );

        ITempleNotifier taskNotifier = new TaskTempleNotifier();
        ITempleNotifier emailNotifier = new EmailTempleNotifier();

        Test.startTest();
        System.assertEquals('Task', taskNotifier.getChannelName());
        System.assertEquals('Email', emailNotifier.getChannelName());
        System.assertEquals(0, taskNotifier.sendSingle(null, null, '', ''));

        Integer taskSent = taskNotifier.sendSingle(
            lowItem.Id,
            UserInfo.getUserId(),
            'Manual Stock Check',
            'Check ghee stock immediately.'
        );
        System.assertEquals(1, taskSent, 'TaskTempleNotifier should create 1 task.');

        emailNotifier.sendSingle(
            lowItem.Id,
            UserInfo.getUserId(),
            'OOP Email Notice',
            'Scheduled check notice.'
        );

        Database.executeBatch(new LowStockMonitorBatch(), 200);
        new LowStockMonitorBatch().execute((SchedulableContext) null);
        Test.stopTest();

        Inventory_Item__c refreshed = [
            SELECT Low_Stock_Alert_Open__c
            FROM Inventory_Item__c
            WHERE Id = :lowItem.Id
        ];
        System.assertEquals(true, refreshed.Low_Stock_Alert_Open__c, 'Batch must flag Low_Stock_Alert_Open__c.');
        List<Task> createdTasks = [
            SELECT Id, Subject, Description
            FROM Task
            WHERE WhatId = :lowItem.Id
        ];
        System.assert(createdTasks.size() >= 1, 'Expected notifier/batch tasks on low-stock item.');
    }

    @IsTest
    static void testExpenseApprovalProcess() {
        Account peetham = TempleTestDataFactory.createPeetham('Apr Peetham', 'APR-PTH', true);
        Account temple = TempleTestDataFactory.createTemple(
            peetham.Id,
            'Apr Temple',
            'APR-TPL',
            UserInfo.getUserId(),
            true
        );
        Expense__c approveExp = TempleTestDataFactory.createExpense(temple.Id, 4500, 'Draft', true);
        Expense__c rejectExp = TempleTestDataFactory.createExpense(temple.Id, 2500, 'Draft', true);
        insert new List<Expense_Line_Item__c>{
            new Expense_Line_Item__c(Expense__c = approveExp.Id, Item_Description__c = 'Pure Ghee 10L', Line_Amount__c = 3000),
            new Expense_Line_Item__c(Expense__c = approveExp.Id, Item_Description__c = 'Kumkum & Turmeric', Line_Amount__c = 1500)
        };
        Expense__c rolledUpExp = [
            SELECT Line_Item_Total__c, Line_Item_Count__c
            FROM Expense__c
            WHERE Id = :approveExp.Id
        ];
        System.assertEquals(4500, rolledUpExp.Line_Item_Total__c, 'Roll-up SUM must equal line item total.');
        System.assertEquals(2, rolledUpExp.Line_Item_Count__c, 'Roll-up COUNT must equal 2.');

        Test.startTest();
        Approval.ProcessSubmitRequest sub1 = new Approval.ProcessSubmitRequest();
        sub1.setObjectId(approveExp.Id);
        sub1.setNextApproverIds(new List<Id>{ UserInfo.getUserId() });
        Approval.ProcessResult sub1Res = Approval.process(sub1);
        System.assert(sub1Res.isSuccess(), 'First approval submission should succeed.');
        Expense__c pendingExp = [SELECT Approval_Status__c FROM Expense__c WHERE Id = :approveExp.Id];
        System.assertEquals('Submitted', pendingExp.Approval_Status__c, 'Approval entry action must set Submitted.');
        ProcessInstance pi = [
            SELECT Status
            FROM ProcessInstance
            WHERE TargetObjectId = :approveExp.Id
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        System.assertEquals('Pending', pi.Status, 'Submitted expense must be Pending in approval queue.');

        Approval.ProcessWorkitemRequest act1 = new Approval.ProcessWorkitemRequest();
        act1.setWorkitemId(sub1Res.getNewWorkitemIds()[0]);
        act1.setAction('Approve');
        act1.setComments('Verified invoice');
        Approval.ProcessResult act1Res = Approval.process(act1);
        System.assert(act1Res.isSuccess(), 'Approval action should succeed.');

        Approval.ProcessSubmitRequest sub2 = new Approval.ProcessSubmitRequest();
        sub2.setObjectId(rejectExp.Id);
        sub2.setNextApproverIds(new List<Id>{ UserInfo.getUserId() });
        Approval.ProcessResult sub2Res = Approval.process(sub2);
        Approval.ProcessWorkitemRequest act2 = new Approval.ProcessWorkitemRequest();
        act2.setWorkitemId(sub2Res.getNewWorkitemIds()[0]);
        act2.setAction('Reject');
        act2.setComments('Missing GST receipt');
        Approval.ProcessResult act2Res = Approval.process(act2);
        System.assert(act2Res.isSuccess(), 'Reject action should succeed.');
        Test.stopTest();

        Expense__c checkApproved = [SELECT Approval_Status__c FROM Expense__c WHERE Id = :approveExp.Id];
        Expense__c checkRejected = [SELECT Approval_Status__c FROM Expense__c WHERE Id = :rejectExp.Id];
        System.assertEquals('Approved', checkApproved.Approval_Status__c);
        System.assertEquals('Rejected', checkRejected.Approval_Status__c);
    }

    @IsTest
    static void testEventVisitorAndPortalControllers() {
        User coord = TempleTestDataFactory.createTestUserWithPermissionSets(
            'evp',
            new List<String>{ 'TC_Event_Coordinator', 'TC_Temple_Admin' }
        );

        Test.startTest();
        System.runAs(coord) {
            Account peetham = TempleTestDataFactory.createPeetham('Evt Peetham', 'EVT-PTH', true);
            Account temple = TempleTestDataFactory.createTemple(
                peetham.Id,
                'Evt Temple',
                'EVT-TPL',
                coord.Id,
                true
            );
            Seva__c seva = TempleTestDataFactory.createSeva(temple.Id, 'Rudrabhisheka', 501, true);

            Temple_Event__c ev = EventService.createEvent(
                temple.Id,
                'Sharad Navaratri Utsava',
                'Festival',
                System.now().addDays(2),
                System.now().addDays(3),
                'Main Mandapam',
                100,
                'Annual Utsava'
            );
            System.assertNotEquals(null, ev.Id);

            DevoteeService.RegistrationResult regRes = DevoteePortalController.portalRegisterOrSignIn(
                temple.Id,
                'Raghavendra',
                'Bhat',
                'raghavendra.bhat@example.org',
                '9845011223',
                true
            );
            Id devoteeId = regRes.contactId;

            Event_Registration__c evReg = DevoteePortalController.portalRegisterEvent(ev.Id, devoteeId, 2);
            EventService.markAttendance(evReg.Id);

            Volunteer_Assignment__c va = EventService.assignVolunteer(
                temple.Id,
                ev.Id,
                coord.Id,
                devoteeId,
                'Prasadam Counter'
            );
            EventService.updateVolunteerStatus(va.Id, 'Completed', 'Smoothly managed');

            System.assert(EventService.getEvents(temple.Id).size() >= 1);
            System.assert(EventService.getEvents(null).size() >= 1);
            System.assert(EventService.getEventRegistrations(ev.Id).size() >= 1);
            System.assert(EventService.getEventRegistrations(null).size() >= 1);
            System.assert(EventService.getVolunteerAssignments(temple.Id).size() >= 1);
            System.assert(EventService.getVolunteerAssignments(null).size() >= 1);

            Daily_Darshan_Stat__c stat = VisitorStatService.recordDarshanStats(
                temple.Id,
                Date.today(),
                1250,
                'Morning',
                'Peak Ekadashi darshan'
            );
            System.assertNotEquals(null, stat.Id);
            System.assert(VisitorStatService.getDarshanStats(temple.Id).size() >= 1);
            System.assert(VisitorStatService.getDarshanStats(null).size() >= 1);

            DevoteePortalController.PortalCatalog catalog = DevoteePortalController.getPortalCatalog(temple.Id);
            System.assert(catalog.temples.size() >= 1);
            DevoteePortalController.PortalCatalog defaultCat = DevoteePortalController.getPortalCatalog(null);
            System.assert(defaultCat.temples.size() >= 1);

            Seva_Booking__c sb = DevoteePortalController.portalBookSeva(
                seva.Id,
                devoteeId,
                Date.today().addDays(3),
                'Morning',
                1,
                'Kasyapa Gotra'
            );
            System.assertNotEquals(null, sb.Id);

            DonationService.DonationRecordResult donRes = DevoteePortalController.portalRecordOffering(
                temple.Id,
                devoteeId,
                2100,
                'UPI',
                'Annadanam',
                'UPI-PORTAL-01',
                'Portal offering'
            );
            System.assertNotEquals(null, donRes.receiptId);
            System.assertNotEquals(null, DevoteePortalController.getPortalReceiptDetails(donRes.receiptId));

            DevoteePortalController.DevoteeHistory hist = DevoteePortalController.getDevoteePortalHistory(devoteeId);
            System.assertEquals(devoteeId, hist.devotee.Id);

            Boolean threwOnNullStat = false;
            try {
                VisitorStatService.recordDarshanStats(null, Date.today(), -1, null, null);
            } catch (AuraHandledException ex) {
                threwOnNullStat = true;
            }
            System.assertEquals(true, threwOnNullStat);

            Boolean threwOnNullHistory = false;
            try {
                DevoteePortalController.getDevoteePortalHistory(null);
            } catch (AuraHandledException ex) {
                threwOnNullHistory = true;
            }
            System.assertEquals(true, threwOnNullHistory);
        }
        Test.stopTest();
    }
}
