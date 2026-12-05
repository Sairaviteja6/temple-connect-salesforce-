/**
 * @description Delegates Account sharing & Contact Temple_Mobile_Key__c cascading to AccountTriggerHandler.
 */
trigger AccountTrigger on Account (after insert, after update) {
    new AccountTriggerHandler().run();
}
