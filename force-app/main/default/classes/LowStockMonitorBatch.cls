public with sharing class LowStockMonitorBatch implements Database.Batchable<SObject>, Database.Stateful, Schedulable {
    public Integer itemsScanned = 0;
    public Integer alertsDispatched = 0;

    public void execute(SchedulableContext sc) {
        Integer batchSize = TempleTriggerConfig.getLowStockBatchSize();
        Database.executeBatch(new LowStockMonitorBatch(), batchSize);
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Name, Item_Code__c, Temple__c, Temple__r.Name,
                   Current_Stock__c, Minimum_Stock_Level__c, Low_Stock_Alert_Open__c, OwnerId
            FROM Inventory_Item__c
            WHERE Is_Active__c = true
              AND Is_Low_Stock__c = true
              AND Low_Stock_Alert_Open__c = false
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Inventory_Item__c> scope) {
        if (scope == null || scope.isEmpty()) {
            return;
        }
        itemsScanned += scope.size();

        List<Id> whatIds = new List<Id>();
        List<Id> ownerIds = new List<Id>();
        List<String> subjects = new List<String>();
        List<String> bodies = new List<String>();
        List<Inventory_Item__c> itemsToFlag = new List<Inventory_Item__c>();

        for (Inventory_Item__c item : scope) {
            whatIds.add(item.Id);
            ownerIds.add(item.OwnerId);
            subjects.add('Scheduled Low Stock Alert: ' + item.Name);
            bodies.add(
                'Item ' + item.Name + ' (' + item.Item_Code__c + ') has stock ' +
                item.Current_Stock__c + ' against minimum threshold ' + item.Minimum_Stock_Level__c + '.'
            );
            itemsToFlag.add(new Inventory_Item__c(
                Id = item.Id,
                Low_Stock_Alert_Open__c = true
            ));
        }

        ITempleNotifier notifier = new TaskTempleNotifier();
        alertsDispatched += notifier.sendBatch(whatIds, ownerIds, subjects, bodies);

        if (!itemsToFlag.isEmpty()) {
            Database.update(itemsToFlag, false);
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('LowStockMonitorBatch complete. Scanned=' + itemsScanned + ', Alerts=' + alertsDispatched);
    }
}
