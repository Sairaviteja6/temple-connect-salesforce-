@IsTest
private class FinanceServiceTest {
    private static User createPeethamAdmin(String suffix) {
        Profile stdProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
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
            ProfileId = stdProfile.Id
        );
        insert u;
        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'TC_Peetham_Admin' LIMIT 1];
        insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        return u;
    }

    @IsTest
    static void testDonationReceiptExpenseAndIncomeStatement() {
        User admin;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            admin = createPeethamAdmin('fin1');
        }

        System.runAs(admin) {
            Account peetham = new Account(
                RecordTypeId = TempleService.getPeethamRecordTypeId(),
                Name = 'Finance Peetham',
                Temple_Code__c = 'PTH-FIN',
                Operational_Status__c = 'Active'
            );
            insert peetham;
            Account temple = TempleService.createTemple('Finance Temple', 'TPL-FIN', peetham.Id, 'Shiva', 'Active', null, null, admin.Id);

            DevoteeService.DevoteeInput devIn = new DevoteeService.DevoteeInput();
            devIn.firstName = 'Sita';
            devIn.lastName = 'Devi';
            devIn.email = 'sita.devi@example.com';
            devIn.templeId = temple.Id;
            DevoteeService.RegistrationResult devRes = DevoteeService.registerOrLinkDevotee(devIn);

            Test.startTest();
            DonationService.DonationInput donIn = new DonationService.DonationInput();
            donIn.templeId = temple.Id;
            donIn.devoteeId = devRes.contactId;
            donIn.isAnonymous = false;
            donIn.amount = 1000;
            donIn.paymentMode = 'UPI';
            donIn.referenceNumber = 'UPI-123456';
            donIn.purpose = 'Annadanam';
            DonationService.DonationRecordResult rec1 = DonationService.recordDonationAndGenerateReceipt(donIn);

            DonationService.DonationInput anonIn = new DonationService.DonationInput();
            anonIn.templeId = temple.Id;
            anonIn.isAnonymous = true;
            anonIn.amount = 500;
            anonIn.paymentMode = 'Cash';
            anonIn.purpose = 'General Hundi';
            DonationService.DonationRecordResult rec2 = DonationService.recordDonationAndGenerateReceipt(anonIn);

            ExpenseService.ExpenseInput expIn = new ExpenseService.ExpenseInput();
            expIn.templeId = temple.Id;
            expIn.category = 'Annadanam / Prasadam';
            expIn.amount = 350;
            expIn.paymentMode = 'Cash';
            expIn.vendorName = 'Sri Sai Traders';
            expIn.approvalStatus = 'Submitted';
            Expense__c exp = ExpenseService.recordExpense(expIn);
            ExpenseService.updateExpenseStatus(exp.Id, 'Paid');

            DonationService.DonationInput highValIn = new DonationService.DonationInput();
            highValIn.templeId = temple.Id;
            highValIn.devoteeId = devRes.contactId;
            highValIn.amount = 25000;
            highValIn.paymentMode = 'Bank Transfer';
            highValIn.referenceNumber = 'NEFT-HV-99';
            highValIn.purpose = 'Temple Construction';
            DonationService.DonationRecordResult rec3 = DonationService.recordDonationAndGenerateReceipt(highValIn);

            // Pending online donation -> confirm payment -> issues sequential receipt and triggers audit task once
            DonationService.DonationInput pendingIn = new DonationService.DonationInput();
            pendingIn.templeId = temple.Id;
            pendingIn.devoteeId = devRes.contactId;
            pendingIn.amount = 30000;
            pendingIn.paymentMode = 'UPI';
            pendingIn.initialStatus = 'Pending';
            pendingIn.gatewayName = 'Razorpay-UPI';
            pendingIn.purpose = 'Festival';
            DonationService.DonationRecordResult pendingRes = DonationService.recordDonationAndGenerateReceipt(pendingIn);
            System.assertEquals(null, pendingRes.receiptId, 'Pending donation must not issue a receipt before confirmation.');

            DonationService.DonationRecordResult confirmedRes = DonationService.confirmPaymentAndIssueReceipt(
                pendingRes.donationId, 'Razorpay-UPI', 'pay_998877', 'UTR-998877'
            );
            System.assertNotEquals(null, confirmedRes.receiptId, 'Confirmed payment must issue an official receipt.');

            DonationService.FinancialSummary finSum = DonationService.getFinancialSummary(temple.Id);
            DonationService.IncomeExpenditureStatement stmt = DonationService.getIncomeExpenditureStatement(temple.Id, Date.today().toStartOfMonth(), Date.today());
            DonationService.IncomeExpenditureStatement orgStmt = DonationService.getIncomeExpenditureStatementByOrg(peetham.Id, null, Date.today().toStartOfMonth(), Date.today());
            List<DonationService.DonationRow> rows = DonationService.getDonations(temple.Id, Date.today(), Date.today());
            DonationService.ReceiptPrintData printData = DonationService.getReceiptDetails(rec1.receiptId);
            DonationService.ReceiptPrintData portalPrint = DevoteePortalController.getPortalReceiptDetails(rec1.receiptId);
            List<Expense__c> expenses = ExpenseService.getExpenses(temple.Id, 'ALL');

            DonationService.voidReceipt(rec2.receiptId, 'Duplicate entry');
            Test.stopTest();

            System.assertNotEquals(rec1.receiptNumber, rec2.receiptNumber);
            System.assertEquals(56500, finSum.totalDonations);
            System.assertEquals(350, finSum.totalExpenses);
            System.assertEquals(56150, finSum.netBalance);
            System.assertEquals(56500, stmt.totalIncome);
            System.assertEquals(56500, orgStmt.totalIncome);
            System.assertEquals(350, stmt.totalExpenditure);
            System.assertEquals(56150, stmt.netSurplus);
            System.assertEquals(4, rows.size());
            System.assertEquals('Sita Devi', printData.donorName);
            System.assertEquals(rec1.receiptNumber, portalPrint.receiptNumber);
            System.assertEquals(1, expenses.size());
            System.assertEquals(1, [SELECT COUNT() FROM Task WHERE WhatId = :rec3.donationId], 'High-value donation Flow must create audit task.');
            System.assertEquals(1, [SELECT COUNT() FROM Task WHERE WhatId = :pendingRes.donationId], 'Confirmed high-value donation must trigger audit task once.');
            System.assertEquals(true, [SELECT High_Value_Audit_Task_Created__c FROM Donation__c WHERE Id = :rec3.donationId].High_Value_Audit_Task_Created__c);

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
