/**
 * @description Atomically updates Inventory_Item__c.Current_Stock__c on Stock_Transaction__c insert
 *              and blocks transactions that would cause negative stock.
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

    Set<String> outgoingTypes = new Set<String>{ 'Issued / Consumed', 'Issued', 'Consumed', 'Damaged' };
    for (Stock_Transaction__c tx : Trigger.new) {
        Inventory_Item__c item = itemsById.get(tx.Inventory_Item__c);
        if (item == null) {
            continue;
        }
        Decimal currentVal = item.Current_Stock__c != null ? item.Current_Stock__c : 0;
        Decimal qty = tx.Quantity__c != null ? tx.Quantity__c : 0;

        if (outgoingTypes.contains(tx.Transaction_Type__c)) {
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
