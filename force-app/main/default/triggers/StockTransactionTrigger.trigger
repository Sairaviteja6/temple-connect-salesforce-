/**
 * @description Atomically updates Inventory_Item__c.Current_Stock__c on Stock_Transaction__c insert
 *              (once per transaction) across canonical + legacy types, prevents negative stock,
 *              and shares transactions by Temple__c.
 */
trigger StockTransactionTrigger on Stock_Transaction__c (after insert) {
    Set<Id> itemIds = new Set<Id>();
    for (Stock_Transaction__c tx : Trigger.new) {
        if (tx.Inventory_Item__c != null) {
            itemIds.add(tx.Inventory_Item__c);
        }
    }
    if (itemIds.isEmpty()) {
        return;
    }

    Map<Id, Inventory_Item__c> itemsById = new Map<Id, Inventory_Item__c>([
        SELECT Id, Current_Stock__c
        FROM Inventory_Item__c
        WHERE Id IN :itemIds
        FOR UPDATE
    ]);

    Set<String> alwaysDecreaseTypes = new Set<String>{
        'Sale', 'Free Distribution', 'Wastage',
        'Issued / Consumed', 'Issued', 'Consumed', 'Damaged'
    };
    Set<String> directionalTypes = new Set<String>{
        'Adjustment', 'Stock Adjustment', 'Returned'
    };

    for (Stock_Transaction__c tx : Trigger.new) {
        Inventory_Item__c item = itemsById.get(tx.Inventory_Item__c);
        if (item == null) {
            continue;
        }
        Decimal currentVal = item.Current_Stock__c != null ? item.Current_Stock__c : 0;
        Decimal qty = tx.Quantity__c != null ? tx.Quantity__c : 0;

        Boolean isDecrease = alwaysDecreaseTypes.contains(tx.Transaction_Type__c)
            || (directionalTypes.contains(tx.Transaction_Type__c) && tx.Adjustment_Direction__c == 'Decrease');

        if (isDecrease) {
            if (currentVal - qty < 0) {
                tx.addError('Insufficient stock. Current available stock is ' + currentVal);
                continue;
            }
            item.Current_Stock__c = currentVal - qty;
        } else {
            item.Current_Stock__c = currentVal + qty;
        }
    }

    update itemsById.values();
    TempleSharingService.shareByTemple(Trigger.new, 'Stock_Transaction__Share', 'Temple__c');
}
