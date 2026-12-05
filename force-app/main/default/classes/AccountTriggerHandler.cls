public without sharing class AccountTriggerHandler extends TriggerHandlerBase {
    protected override String getHandlerName() {
        return 'AccountTriggerHandler';
    }

    protected override void afterInsert() {
        processTempleSharingAndCascade((List<Account>) Trigger.new, null);
    }

    protected override void afterUpdate() {
        processTempleSharingAndCascade(
            (List<Account>) Trigger.new,
            (Map<Id, Account>) Trigger.oldMap
        );
    }

    private void processTempleSharingAndCascade(List<Account> newList, Map<Id, Account> oldMap) {
        Id templeRtId = TempleService.getTempleRecordTypeId();
        List<Account> templesToShare = new List<Account>();
        Map<Id, String> codeChangedTemples = new Map<Id, String>();

        for (Account acc : newList) {
            if (acc.RecordTypeId != templeRtId) {
                continue;
            }
            Account oldAcc = oldMap == null ? null : oldMap.get(acc.Id);
            Boolean adminChanged = oldAcc != null && acc.Primary_Admin__c != oldAcc.Primary_Admin__c;
            Boolean codeChanged = oldAcc != null && acc.Temple_Code__c != oldAcc.Temple_Code__c;

            if (oldAcc == null || adminChanged || codeChanged) {
                templesToShare.add(acc);
            }
            if (codeChanged && !String.isBlank(acc.Temple_Code__c)) {
                codeChangedTemples.put(acc.Id, acc.Temple_Code__c.trim().toUpperCase());
            }
        }

        if (!templesToShare.isEmpty()) {
            TempleSharingService.shareTemplesWithStaffAndAdmins(templesToShare);
        }

        if (!codeChangedTemples.isEmpty()) {
            cascadeTempleMobileKeys(codeChangedTemples);
        }
    }

    private void cascadeTempleMobileKeys(Map<Id, String> codeChangedTemples) {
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
