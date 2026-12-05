/**
 * @description Shares Institution (Temple) Accounts with Primary_Admin__c & Temple Group using
 *              Account.ParentId as the primary hierarchy (no duplicate junction insertion) and
 *              cascades Temple_Mobile_Key__c updates if Temple_Code__c changes.
 */
trigger AccountTrigger on Account (after insert, after update) {
    Id templeRtId = TempleService.getTempleRecordTypeId();
    List<Account> templesToShare = new List<Account>();
    Map<Id, String> codeChangedTemples = new Map<Id, String>();

    for (Account acc : Trigger.new) {
        if (acc.RecordTypeId == templeRtId) {
            Boolean adminChanged = Trigger.isUpdate
                && acc.Primary_Admin__c != Trigger.oldMap.get(acc.Id).Primary_Admin__c;
            Boolean codeChanged = Trigger.isUpdate
                && acc.Temple_Code__c != Trigger.oldMap.get(acc.Id).Temple_Code__c;

            if (Trigger.isInsert || adminChanged || codeChanged) {
                templesToShare.add(acc);
            }
            if (codeChanged && !String.isBlank(acc.Temple_Code__c)) {
                codeChangedTemples.put(acc.Id, acc.Temple_Code__c.trim().toUpperCase());
            }
        }
    }

    if (!templesToShare.isEmpty()) {
        TempleSharingService.shareTemplesWithStaffAndAdmins(templesToShare);
    }

    if (!codeChangedTemples.isEmpty()) {
        List<Contact> childContacts = [
            SELECT Id, AccountId, Normalized_Mobile__c, Temple_Mobile_Key__c
            FROM Contact
            WHERE AccountId IN :codeChangedTemples.keySet()
              AND Normalized_Mobile__c != null
        ];
        List<Contact> keysToUpdate = new List<Contact>();
        for (Contact c : childContacts) {
            String code = codeChangedTemples.get(c.AccountId);
            String newKey = code + '-' + c.Normalized_Mobile__c;
            if (c.Temple_Mobile_Key__c != newKey) {
                keysToUpdate.add(new Contact(Id = c.Id, Temple_Mobile_Key__c = newKey));
            }
        }
        if (!keysToUpdate.isEmpty()) {
            update keysToUpdate;
        }
    }
}
