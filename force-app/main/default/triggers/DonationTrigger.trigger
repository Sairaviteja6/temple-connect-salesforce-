/**
 * @description Shares Donations by Temple__c and updates Temple_Membership__c.Last_Visit_Date__c.
 */
trigger DonationTrigger on Donation__c (after insert) {
    TempleSharingService.shareByTemple(Trigger.new, 'Donation__Share', 'Temple__c');
    Set<String> membershipKeys = new Set<String>();
    for (Donation__c d : Trigger.new) {
        if (d.Is_Anonymous__c == false && d.Devotee__c != null && d.Temple__c != null) {
            membershipKeys.add(String.valueOf(d.Devotee__c) + '_' + String.valueOf(d.Temple__c));
        }
    }
    if (membershipKeys.isEmpty()) {
        return;
    }

    List<Temple_Membership__c> toUpdate = new List<Temple_Membership__c>();
    for (Temple_Membership__c tm : [
        SELECT Id, Last_Visit_Date__c
        FROM Temple_Membership__c
        WHERE Membership_Key__c IN :membershipKeys
    ]) {
        tm.Last_Visit_Date__c = Date.today();
        toUpdate.add(tm);
    }
    if (!toUpdate.isEmpty()) {
        update toUpdate;
    }
}
