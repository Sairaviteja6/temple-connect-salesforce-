/**
 * @description Shares Temple Account records with their assigned Primary_Admin__c user.
 */
trigger AccountTrigger on Account (after insert, after update) {
    Id templeRtId = TempleService.getTempleRecordTypeId();
    List<Account> templesToShare = new List<Account>();

    for (Account acc : Trigger.new) {
        if (acc.RecordTypeId == templeRtId && acc.Primary_Admin__c != null) {
            if (Trigger.isInsert || acc.Primary_Admin__c != Trigger.oldMap.get(acc.Id).Primary_Admin__c) {
                templesToShare.add(acc);
            }
        }
    }

    if (!templesToShare.isEmpty()) {
        TempleSharingService.shareTemplesWithPrimaryAdmins(templesToShare);
    }
}
