/**
 * @description Service class for recording and approving Temple Expenses.
 */
public with sharing class ExpenseService {
    public class ExpenseInput {
        @AuraEnabled public Id templeId { get; set; }
        @AuraEnabled public Id templeEventId { get; set; }
        @AuraEnabled public String category { get; set; }
        @AuraEnabled public Date expenseDate { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public String paymentMode { get; set; }
        @AuraEnabled public String vendorName { get; set; }
        @AuraEnabled public String invoiceReference { get; set; }
        @AuraEnabled public String approvalStatus { get; set; }
        @AuraEnabled public String description { get; set; }
    }

    /**
     * @description Lists expenses optionally filtered by Temple and Category.
     */
    @AuraEnabled(cacheable=true)
    public static List<Expense__c> getExpenses(Id templeId, String category) {
        String query =
            'SELECT Id, Name, Temple__c, Temple__r.Name, Temple_Event__c, Temple_Event__r.Name, Expense_Category__c, Expense_Date__c, ' +
            'Amount__c, Payment_Mode__c, Vendor_Name__c, Invoice_Reference__c, Approval_Status__c, ' +
            'Approved_By__c, Approved_By__r.Name, Description__c ' +
            'FROM Expense__c WHERE Id != null';

        if (templeId != null) {
            query += ' AND Temple__c = :templeId';
        }
        if (!String.isBlank(category) && category != 'ALL') {
            query += ' AND Expense_Category__c = :category';
        }
        query += ' WITH USER_MODE ORDER BY Expense_Date__c DESC, CreatedDate DESC LIMIT 200';
        return Database.query(query);
    }

    /**
     * @description Creates an Expense record for an accessible Temple.
     */
    @AuraEnabled
    public static Expense__c recordExpense(ExpenseInput input) {
        if (!FeatureManagement.checkPermission('TC_Manage_Financials')) {
            throw new AuraHandledException('You do not have permission to record expenses.');
        }
        if (input == null || input.templeId == null || input.amount == null || input.amount <= 0) {
            throw new AuraHandledException('Temple and positive Expense Amount are required.');
        }

        List<Account> temples = [
            SELECT Id
            FROM Account
            WHERE Id = :input.templeId AND RecordType.DeveloperName = 'Temple'
            WITH USER_MODE
            LIMIT 1
        ];
        if (temples.isEmpty()) {
            throw new AuraHandledException('Target Temple is invalid or inaccessible.');
        }
        TempleSharingService.assertTempleAccess(input.templeId);

        String status = String.isBlank(input.approvalStatus) ? 'Submitted' : input.approvalStatus;
        Expense__c exp = new Expense__c(
            Temple__c = input.templeId,
            Temple_Event__c = input.templeEventId,
            Expense_Category__c = String.isBlank(input.category) ? 'Other' : input.category,
            Expense_Date__c = input.expenseDate != null ? input.expenseDate : Date.today(),
            Amount__c = input.amount,
            Payment_Mode__c = String.isBlank(input.paymentMode) ? 'Cash' : input.paymentMode,
            Vendor_Name__c = input.vendorName,
            Invoice_Reference__c = input.invoiceReference,
            Approval_Status__c = status,
            Approved_By__c = (status == 'Approved' || status == 'Paid') ? UserInfo.getUserId() : null,
            Description__c = input.description
        );

        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Expense__c>{ exp });
        insert dec.getRecords();
        Expense__c inserted = (Expense__c) dec.getRecords()[0];
        TempleSharingService.shareByTemple(new List<SObject>{ inserted }, 'Expense__Share', 'Temple__c');
        return inserted;
    }

    /**
     * @description Updates the approval/payment status of an Expense record.
     */
    @AuraEnabled
    public static Expense__c updateExpenseStatus(Id expenseId, String newStatus) {
        if (!FeatureManagement.checkPermission('TC_Manage_Financials')) {
            throw new AuraHandledException('You do not have permission to update expense statuses.');
        }
        if (expenseId == null || String.isBlank(newStatus)) {
            throw new AuraHandledException('Expense ID and status are required.');
        }

        List<Expense__c> existing = [
            SELECT Id
            FROM Expense__c
            WHERE Id = :expenseId
            WITH USER_MODE
            LIMIT 1
        ];
        if (existing.isEmpty()) {
            throw new AuraHandledException('Expense record not found or inaccessible.');
        }

        Expense__c toUpdate = new Expense__c(
            Id = expenseId,
            Approval_Status__c = newStatus
        );
        if (newStatus == 'Approved' || newStatus == 'Paid') {
            toUpdate.Approved_By__c = UserInfo.getUserId();
        }

        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.UPDATABLE, new List<Expense__c>{ toUpdate });
        update dec.getRecords();
        return (Expense__c) dec.getRecords()[0];
    }
}
