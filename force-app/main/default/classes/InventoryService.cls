/**
 * @description Service class for Temple Inventory Items, canonical Prasadam/Stock movements
 *              (Purchase, Sale, Free Distribution, Wastage, Adjustment), and Low-Stock Alerts.
 */
public with sharing class InventoryService {
    @AuraEnabled(cacheable=true)
    public static List<Inventory_Item__c> getInventoryItems(Id templeId, Boolean lowStockOnly) {
        String query =
            'SELECT Id, Name, Temple__c, Temple__r.Name, Item_Code__c, Category__c, Unit_Of_Measure__c, ' +
            'Opening_Stock__c, Current_Stock__c, Minimum_Stock_Level__c, Is_Low_Stock__c, Is_Active__c ' +
            'FROM Inventory_Item__c WHERE Id != null';

        if (templeId != null) {
            query += ' AND Temple__c = :templeId';
        }
        if (lowStockOnly == true) {
            query += ' AND Is_Low_Stock__c = true';
        }
        query += ' WITH USER_MODE ORDER BY Name ASC LIMIT 200';
        return Database.query(query);
    }

    @AuraEnabled(cacheable=true)
    public static List<Stock_Transaction__c> getStockTransactions(Id templeId) {
        if (templeId != null) {
            return [
                SELECT Id, Name, Inventory_Item__c, Inventory_Item__r.Name, Temple__c, Temple__r.Name,
                       Transaction_Type__c, Adjustment_Direction__c, Quantity__c, Unit_Cost__c, Total_Cost__c,
                       Sale_Amount__c, Related_Expense__c, Transaction_Date__c, Vendor_Name__c, Notes__c
                FROM Stock_Transaction__c
                WHERE Temple__c = :templeId
                WITH USER_MODE
                ORDER BY Transaction_Date__c DESC, CreatedDate DESC
                LIMIT 200
            ];
        }
        return [
            SELECT Id, Name, Inventory_Item__c, Inventory_Item__r.Name, Temple__c, Temple__r.Name,
                   Transaction_Type__c, Adjustment_Direction__c, Quantity__c, Unit_Cost__c, Total_Cost__c,
                   Sale_Amount__c, Related_Expense__c, Transaction_Date__c, Vendor_Name__c, Notes__c
            FROM Stock_Transaction__c
            WITH USER_MODE
            ORDER BY Transaction_Date__c DESC, CreatedDate DESC
            LIMIT 200
        ];
    }

    @AuraEnabled
    public static Inventory_Item__c createInventoryItem(
        Id templeId,
        String name,
        String itemCode,
        String category,
        String unitOfMeasure,
        Decimal openingStock,
        Decimal minimumStockLevel
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Inventory')) {
            throw new AuraHandledException('You do not have permission to create inventory items.');
        }
        if (templeId == null || String.isBlank(name)) {
            throw new AuraHandledException('Temple and Item Name are required.');
        }
        TempleSharingService.assertTempleAccess(templeId);

        Decimal openQty = (openingStock != null && openingStock >= 0) ? openingStock : 0;
        Inventory_Item__c item = new Inventory_Item__c(
            Temple__c = templeId,
            Name = name.trim(),
            Item_Code__c = String.isBlank(itemCode) ? null : itemCode.trim().toUpperCase(),
            Category__c = String.isBlank(category) ? 'Pooja Samagri' : category,
            Unit_Of_Measure__c = String.isBlank(unitOfMeasure) ? 'Kg' : unitOfMeasure,
            Opening_Stock__c = openQty,
            Current_Stock__c = 0,
            Minimum_Stock_Level__c = (minimumStockLevel != null && minimumStockLevel >= 0) ? minimumStockLevel : 0,
            Is_Active__c = true
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Inventory_Item__c>{ item });
        insert dec.getRecords();
        Id itemId = dec.getRecords()[0].Id;
        TempleSharingService.shareByTemple(dec.getRecords(), 'Inventory_Item__Share', 'Temple__c');

        if (openQty > 0) {
            recordStockMovement(itemId, 'Opening', openQty, null, null, null, null, 'Initial opening stock', false);
        }
        return (Inventory_Item__c) dec.getRecords()[0];
    }

    /**
     * @description Compatibility overload for 7-parameter callers.
     */
    public static Stock_Transaction__c recordStockTransaction(
        Id inventoryItemId,
        String transactionType,
        Decimal quantity,
        Decimal unitCost,
        String vendorName,
        String notes,
        Boolean createExpense
    ) {
        return recordStockMovement(
            inventoryItemId, transactionType, quantity, unitCost, null, 'Increase', vendorName, notes, createExpense
        );
    }

    /**
     * @description Records Purchase, Sale, Free Distribution, Wastage, or Adjustment (Increase/Decrease).
     *              Purchase optionally creates a linked Expense__c; Sale records Sale_Amount__c cleanly
     *              without creating a Donation__c; Free Distribution & Wastage record zero revenue.
     */
    @AuraEnabled
    public static Stock_Transaction__c recordStockMovement(
        Id inventoryItemId,
        String transactionType,
        Decimal quantity,
        Decimal unitCost,
        Decimal saleAmount,
        String adjustmentDirection,
        String vendorName,
        String notes,
        Boolean createExpense
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Inventory')) {
            throw new AuraHandledException('You do not have permission to record stock transactions.');
        }
        if (inventoryItemId == null || String.isBlank(transactionType) || quantity == null || quantity <= 0) {
            throw new AuraHandledException('Inventory Item, Transaction Type, and positive Quantity are required.');
        }

        List<Inventory_Item__c> items = [
            SELECT Id, Name, Temple__c
            FROM Inventory_Item__c
            WHERE Id = :inventoryItemId
            WITH USER_MODE
            LIMIT 1
        ];
        if (items.isEmpty()) {
            throw new AuraHandledException('Inventory item not found or inaccessible.');
        }
        TempleSharingService.assertTempleAccess(items[0].Temple__c);

        Set<String> purchaseTypes = new Set<String>{ 'Purchase', 'Purchase / Received', 'Received' };
        Boolean isPurchase = purchaseTypes.contains(transactionType);
        Boolean isSale = (transactionType == 'Sale');
        Boolean isAdjustment = (transactionType == 'Adjustment' || transactionType == 'Stock Adjustment' || transactionType == 'Returned');

        if (isSale && (saleAmount == null || saleAmount <= 0)) {
            throw new AuraHandledException('Positive Sale Amount is required when recording a Prasadam/Inventory Sale.');
        }

        Decimal totalCost = (isPurchase && unitCost != null) ? unitCost * quantity : null;
        Id relatedExpenseId = null;
        if (createExpense == true
            && isPurchase
            && totalCost != null
            && totalCost > 0
            && FeatureManagement.checkPermission('TC_Manage_Financials')) {
            ExpenseService.ExpenseInput expIn = new ExpenseService.ExpenseInput();
            expIn.templeId = items[0].Temple__c;
            expIn.category = 'Inventory Purchase';
            expIn.expenseDate = Date.today();
            expIn.amount = totalCost;
            expIn.paymentMode = 'Bank Transfer';
            expIn.vendorName = vendorName;
            expIn.approvalStatus = 'Submitted';
            expIn.description = 'Inventory purchase: ' + items[0].Name + ' (' + quantity + ')';
            Expense__c exp = ExpenseService.recordExpense(expIn);
            relatedExpenseId = exp.Id;
        }

        String effDirection = null;
        if (isAdjustment) {
            effDirection = (adjustmentDirection == 'Decrease') ? 'Decrease' : 'Increase';
        }

        Decimal effSaleAmount = isSale ? saleAmount : (transactionType == 'Free Distribution' || transactionType == 'Wastage' ? 0 : null);

        Stock_Transaction__c tx = new Stock_Transaction__c(
            Inventory_Item__c = items[0].Id,
            Temple__c = items[0].Temple__c,
            Transaction_Type__c = transactionType,
            Adjustment_Direction__c = effDirection,
            Quantity__c = quantity,
            Unit_Cost__c = isPurchase ? unitCost : null,
            Total_Cost__c = totalCost,
            Sale_Amount__c = effSaleAmount,
            Transaction_Date__c = System.now(),
            Vendor_Name__c = isPurchase ? vendorName : null,
            Related_Expense__c = relatedExpenseId,
            Recorded_By__c = UserInfo.getUserId(),
            Notes__c = notes
        );

        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Stock_Transaction__c>{ tx });
        insert dec.getRecords();
        return (Stock_Transaction__c) dec.getRecords()[0];
    }
}
