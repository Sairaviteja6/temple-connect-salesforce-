/**
 * @description Shares Institution Accounts with Primary_Admin__c and creates authoritative
 *              Organization_Temple_Relationship__c links for ParentId hierarchies without
 *              blindly assuming Managed unless explicitly specified.
 */
trigger AccountTrigger on Account (after insert, after update) {
    Id templeRtId = TempleService.getTempleRecordTypeId();
    List<Account> templesToShare = new List<Account>();
    List<Organization_Temple_Relationship__c> relsToInsert = new List<Organization_Temple_Relationship__c>();

    for (Account acc : Trigger.new) {
        if (acc.RecordTypeId == templeRtId) {
            if (acc.Primary_Admin__c != null
                && (Trigger.isInsert || acc.Primary_Admin__c != Trigger.oldMap.get(acc.Id).Primary_Admin__c)) {
                templesToShare.add(acc);
            }
            if (Trigger.isInsert && acc.ParentId != null) {
                String relType = !String.isBlank(acc.Relationship_Type__c)
                    ? acc.Relationship_Type__c
                    : 'Affiliated';
                if (relType == 'Independent' || relType == 'Headquarters') {
                    relType = 'Affiliated';
                }
                relsToInsert.add(new Organization_Temple_Relationship__c(
                    Organization__c = acc.ParentId,
                    Institution__c = acc.Id,
                    Relationship_Type__c = relType,
                    Verification_Status__c = !String.isBlank(acc.Verification_Status__c)
                        ? acc.Verification_Status__c
                        : 'Pending Verification',
                    Effective_From__c = Date.today(),
                    Source_URL__c = acc.Source_URL__c,
                    Is_Active__c = true
                ));
            }
        }
    }

    if (!templesToShare.isEmpty()) {
        TempleSharingService.shareTemplesWithPrimaryAdmins(templesToShare);
    }
    if (!relsToInsert.isEmpty()) {
        Database.insert(relsToInsert, false);
    }
}
