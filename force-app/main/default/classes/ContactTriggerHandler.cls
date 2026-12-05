public without sharing class ContactTriggerHandler extends TriggerHandlerBase {
    protected override String getHandlerName() {
        return 'ContactTriggerHandler';
    }

    protected override void beforeInsert() {
        prepareDevoteeContacts((List<Contact>) Trigger.new, null);
    }

    protected override void beforeUpdate() {
        prepareDevoteeContacts(
            (List<Contact>) Trigger.new,
            (Map<Id, Contact>) Trigger.oldMap
        );
    }

    protected override void afterInsert() {
        TempleSharingService.shareContactsByTemple((List<Contact>) Trigger.new, null);
    }

    protected override void afterUpdate() {
        TempleSharingService.shareContactsByTemple(
            (List<Contact>) Trigger.new,
            (Map<Id, Contact>) Trigger.oldMap
        );
    }

    private void prepareDevoteeContacts(List<Contact> newList, Map<Id, Contact> oldMap) {
        Id devoteeRtId = DevoteeService.getDevoteeRecordTypeId();
        Id templeRtId = TempleService.getTempleRecordTypeId();
        Set<Id> templeIds = new Set<Id>();

        for (Contact c : newList) {
            if (c.Communication_Consent__c == true && c.Consent_Captured_Date__c == null) {
                c.Consent_Captured_Date__c = System.now();
            }
            if (c.RecordTypeId == devoteeRtId) {
                if (c.AccountId == null && c.Primary_Temple__c != null) {
                    c.AccountId = c.Primary_Temple__c;
                }
                if (c.AccountId == null) {
                    c.addError('Devotee Contact must be associated with a Temple Account.');
                    continue;
                }
                c.Primary_Temple__c = c.AccountId;
                templeIds.add(c.AccountId);
            }
        }

        Map<Id, Account> templesById = templeIds.isEmpty()
            ? new Map<Id, Account>()
            : new Map<Id, Account>([
                SELECT Id, RecordTypeId, Temple_Code__c, Primary_Admin__c
                FROM Account
                WHERE Id IN :templeIds
            ]);

        for (Contact c : newList) {
            if (c.RecordTypeId != devoteeRtId || c.AccountId == null) {
                continue;
            }
            Account temple = templesById.get(c.AccountId);
            if (temple == null || temple.RecordTypeId != templeRtId || String.isBlank(temple.Temple_Code__c)) {
                c.addError('Devotee Contact must link directly to a Temple Account with a non-blank Temple Code.');
                continue;
            }
            if (oldMap != null && c.AccountId != oldMap.get(c.Id).AccountId && temple.Primary_Admin__c != null) {
                c.OwnerId = temple.Primary_Admin__c;
            }

            String rawMobile = !String.isBlank(c.MobilePhone) ? c.MobilePhone : c.Phone;
            String normalized = DevoteeService.normalizeMobileDigits(rawMobile);
            if (!String.isBlank(normalized)) {
                c.Normalized_Mobile__c = normalized;
                if (String.isBlank(c.MobilePhone)) {
                    c.MobilePhone = !String.isBlank(c.Phone) ? c.Phone.trim() : normalized;
                }
                c.Temple_Mobile_Key__c = temple.Temple_Code__c.trim().toUpperCase() + '-' + normalized;
            } else {
                c.Normalized_Mobile__c = null;
                c.Temple_Mobile_Key__c = null;
            }
        }
    }
}
