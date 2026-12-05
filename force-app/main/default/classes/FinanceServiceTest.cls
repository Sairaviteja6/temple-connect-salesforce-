@IsTest
private class FinanceServiceTest {
    private static User createRoleUser(String suffix, String permSetName, String roleDevName) {
        Profile stdProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        Id roleId = [SELECT Id FROM UserRole WHERE DeveloperName = :roleDevName LIMIT 1].Id;
        String uniq = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            FirstName = 'Finance',
            LastName = 'Test_' + suffix,
            Alias = ('ft' + suffix).left(8),
            Email = 'fintest_' + uniq + '@templeconnect.example.com',
            Username = 'fintest_' + uniq + '@templeconnect.example.com',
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
    static void testDonationReceiptExpenseAndIncomeStatement() {
        User peethamAdmin;
        User templeAdmin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            peethamAdmin = createRoleUser('fpa', 'TC_Peetham_Admin', 'Peetham_Administrator');
            templeAdmin = createRoleUser('fta', 'TC_Temple_Admin', 'Temple_Administrator');
        }

        Id peethamId;
        Id templeId;
        System.runAs(peethamAdmin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Finance Peetham',
                Temple_Code__c = 'PTH-FIN',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            peethamId = peetham.Id;
            Account temple = TempleService.createTemple('Finance Temple', 'TPL-FIN', peetham.Id, 'Shiva', 'Active', null, null, templeAdmin.Id);
            templeId = temple.Id;
            TempleService.ensureTempleSharingGroup(templeId);
        }

        System.runAs(templeAdmin) {
            DevoteeService.DevoteeInput devIn = new DevoteeService.DevoteeInput();
            devIn.firstName = 'Sita';
            devIn.lastName = 'Devi';
            devIn.email = 'sita.devi@example.com';
            devIn.mobilePhone = '9876500111';
            devIn.templeId = templeId;
            DevoteeService.RegistrationResult devRes = DevoteeService.registerOrLinkDevotee(devIn);

            Test.startTest();
            DonationService.DonationInput donIn = new DonationService.DonationInput();
            donIn.templeId = templeId;
            donIn.devoteeId = devRes.contactId;
            donIn.isAnonymous = false;
            donIn.amount = 1000;
            donIn.paymentMode = 'Card';
            donIn.referenceNumber = 'CARD-123456';
            donIn.purpose = 'Annadanam';
            DonationService.DonationRecordResult rec1 = DonationService.recordDonationAndGenerateReceipt(donIn);

            DonationService.DonationInput anonIn = new DonationService.DonationInput();
            anonIn.templeId = templeId;
            anonIn.isAnonymous = true;
            anonIn.amount = 500;
            anonIn.paymentMode = 'Cash';
            anonIn.purpose = 'General Hundi';
            DonationService.DonationRecordResult rec2 = DonationService.recordDonationAndGenerateReceipt(anonIn);

            ExpenseService.ExpenseInput expIn = new ExpenseService.ExpenseInput();
            expIn.templeId = templeId;
            expIn.category = 'Annadanam / Prasadam';
            expIn.amount = 350;
            expIn.paymentMode = 'Cash';
            expIn.vendorName = 'Sri Sai Traders';
            expIn.approvalStatus = 'Submitted';
            Expense__c exp = ExpenseService.recordExpense(expIn);
            ExpenseService.updateExpenseStatus(exp.Id, 'Approved');

            DonationService.DonationInput highValIn = new DonationService.DonationInput();
            highValIn.templeId = templeId;
            highValIn.devoteeId = devRes.contactId;
            highValIn.amount = 25000;
            highValIn.paymentMode = 'Bank Transfer';
            highValIn.referenceNumber = 'NEFT-HV-99';
            highValIn.purpose = 'Temple Construction';
            DonationService.DonationRecordResult rec3 = DonationService.recordDonationAndGenerateReceipt(highValIn);

            DonationService.FinancialSummary finSum = DonationService.getFinancialSummary(templeId);
            DonationService.IncomeExpenditureStatement stmt = DonationService.getIncomeExpenditureStatement(templeId, Date.today().toStartOfMonth(), Date.today());
            List<DonationService.DonationRow> rows = DonationService.getDonations(templeId, Date.today(), Date.today());
            DonationService.ReceiptPrintData printData = DonationService.getReceiptDetails(rec1.receiptId);
            List<Expense__c> expenses = ExpenseService.getExpenses(templeId, 'ALL');

            DonationService.voidReceipt(rec2.receiptId, 'Duplicate entry');
            Test.stopTest();

            System.assertNotEquals(rec1.receiptNumber, rec2.receiptNumber);
            System.assertEquals(26500, finSum.totalDonations);
            System.assertEquals(350, finSum.totalExpenses);
            System.assertEquals(26150, finSum.netBalance);
            System.assertEquals(26500, stmt.totalIncome);
            System.assertEquals(350, stmt.totalExpenditure);
            System.assertEquals(26150, stmt.netSurplus);
            System.assertEquals(3, rows.size());
            System.assertEquals('Sita Devi', printData.donorName);
            System.assertEquals('Card', printData.paymentMode);
            System.assertEquals(1, expenses.size());
            System.assertEquals(1, [SELECT COUNT() FROM Task WHERE WhatId = :rec3.donationId], 'High-value donation Flow must create audit task.');
            System.assertEquals(1, [SELECT COUNT() FROM Task WHERE WhatId = :exp.Id], 'Submitted Expense Flow must create approval task.');

            Test.setCurrentPage(Page.DonationReceiptPDF);
            ApexPages.currentPage().getParameters().put('id', String.valueOf(rec1.receiptId));
            DonationReceiptPDFController pdfCtrl = new DonationReceiptPDFController();
            System.assertEquals(rec1.receiptNumber, pdfCtrl.receipt.receiptNumber);
            System.assertEquals(false, pdfCtrl.getIsVoided());

            ApexPages.currentPage().getParameters().put('id', String.valueOf(rec2.receiptId));
            DonationReceiptPDFController voidPdfCtrl = new DonationReceiptPDFController();
            System.assertEquals(true, voidPdfCtrl.getIsVoided());

            ApexPages.currentPage().getParameters().put('id', '');
            DonationReceiptPDFController errPdfCtrl = new DonationReceiptPDFController();
            System.assertNotEquals(null, errPdfCtrl.errorMessage);
        }
    }
}
