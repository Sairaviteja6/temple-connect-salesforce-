/**
 * @description Maintains composite Relationship_Key__c on Organization_Temple_Relationship__c.
 */
trigger OrganizationRelationshipTrigger on Organization_Temple_Relationship__c (before insert, before update) {
    for (Organization_Temple_Relationship__c rel : Trigger.new) {
        if (rel.Organization__c != null && rel.Institution__c != null && !String.isBlank(rel.Relationship_Type__c)) {
            rel.Relationship_Key__c =
                String.valueOf(rel.Organization__c) + '_' +
                String.valueOf(rel.Institution__c) + '_' +
                rel.Relationship_Type__c.trim();
        }
    }
}
