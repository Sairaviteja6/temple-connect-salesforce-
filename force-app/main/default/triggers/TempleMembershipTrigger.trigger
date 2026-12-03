/**
 * @description Maintains composite Membership_Key__c and temple-scoped sharing for Temple_Membership__c.
 */
trigger TempleMembershipTrigger on Temple_Membership__c (before insert, before update, after insert, after update) {
    if (Trigger.isBefore) {
        TempleMembershipTriggerHandler.beforeInsertOrUpdate(Trigger.new);
    } else if (Trigger.isAfter) {
        TempleMembershipTriggerHandler.afterInsertOrUpdate(Trigger.new);
    }
}
