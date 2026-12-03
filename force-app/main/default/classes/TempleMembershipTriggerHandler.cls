/**
 * @description Trigger handler for Temple_Membership__c enforcing composite uniqueness keys
 *              and invoking temple-scoped record sharing.
 */
public with sharing class TempleMembershipTriggerHandler {
    public static void beforeInsertOrUpdate(List<Temple_Membership__c> newList) {
        for (Temple_Membership__c tm : newList) {
            if (tm.Devotee__c != null && tm.Temple__c != null) {
                tm.Membership_Key__c = String.valueOf(tm.Devotee__c) + '_' + String.valueOf(tm.Temple__c);
            }
            if (tm.Joined_Date__c == null) {
                tm.Joined_Date__c = Date.today();
            }
        }
    }

    public static void afterInsertOrUpdate(List<Temple_Membership__c> newList) {
        TempleSharingService.shareForMemberships(newList);
    }
}
