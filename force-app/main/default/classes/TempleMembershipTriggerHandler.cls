/**
 * @description Retired from active cross-temple workflow; preserved passively for legacy compatibility.
 */
public with sharing class TempleMembershipTriggerHandler {
    public static void beforeInsertOrUpdate(List<Temple_Membership__c> newList) {
        for (Temple_Membership__c tm : newList) {
            if (tm.Devotee__c != null && tm.Temple__c != null && String.isBlank(tm.Membership_Key__c)) {
                tm.Membership_Key__c = String.valueOf(tm.Devotee__c) + '_' + String.valueOf(tm.Temple__c);
            }
            if (tm.Joined_Date__c == null) {
                tm.Joined_Date__c = Date.today();
            }
        }
    }

    public static void afterInsertOrUpdate(List<Temple_Membership__c> newList) {
        // Cross-temple membership sharing retired in favor of temple-specific Contact sharing.
    }
}
