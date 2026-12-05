/**
 * @description Delegates atomic inventory balance updates and sharing to StockTransactionTriggerHandler.
 */
trigger StockTransactionTrigger on Stock_Transaction__c (after insert) {
    new StockTransactionTriggerHandler().run();
}
