public without sharing class StockTransactionTriggerHandler extends TriggerHandlerBase {
    private static final Set<String> ALWAYS_DECREASE_TYPES = new Set<String>{
        'Sale', 'Free Distribution', 'Wastage',
        'Issued / Consumed', 'Issued', 'Consumed', 'Damaged'
    };
    private static final Set<String> DIRECTIONAL_TYPES = new Set<String>{
        'Adjustment', 'Stock Adjustment', 'Returned'
    };

    protected override String getHandlerName() {
        return 'StockTransactionTriggerHandler';
    }

    protected override void afterInsert() {
        List<Stock_Transaction__c> newTx = (List<Stock_Transaction__c>) Trigger.new;
        Set<Id> itemIds = new Set<Id>();
        for (Stock_Transaction__c tx : newTx) {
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

        for (Stock_Transaction__c tx : newTx) {
            Inventory_Item__c item = itemsById.get(tx.Inventory_Item__c);
            if (item == null) {
                continue;
            }
            Decimal currentVal = item.Current_Stock__c != null ? item.Current_Stock__c : 0;
            Decimal qty = tx.Quantity__c != null ? tx.Quantity__c : 0;

            Boolean isDecrease = ALWAYS_DECREASE_TYPES.contains(tx.Transaction_Type__c)
                || (DIRECTIONAL_TYPES.contains(tx.Transaction_Type__c) && tx.Adjustment_Direction__c == 'Decrease');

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
        TempleSharingService.shareByTemple(newTx, 'Stock_Transaction__Share', 'Temple__c');
    }
}
