/**
 * @description Service for recording and querying aggregate anonymous daily darshan visitor statistics.
 */
public with sharing class VisitorStatService {
    @AuraEnabled(cacheable=true)
    public static List<Daily_Darshan_Stat__c> getDarshanStats(Id templeId) {
        if (templeId != null) {
            return [
                SELECT Id, Name, Temple__c, Temple__r.Name, Stat_Date__c, Visitor_Count__c, Darshan_Slot__c, Notes__c
                FROM Daily_Darshan_Stat__c
                WHERE Temple__c = :templeId
                WITH USER_MODE
                ORDER BY Stat_Date__c DESC, CreatedDate DESC
                LIMIT 60
            ];
        }
        return [
            SELECT Id, Name, Temple__c, Temple__r.Name, Stat_Date__c, Visitor_Count__c, Darshan_Slot__c, Notes__c
            FROM Daily_Darshan_Stat__c
            WITH USER_MODE
            ORDER BY Stat_Date__c DESC, CreatedDate DESC
            LIMIT 60
        ];
    }

    @AuraEnabled
    public static Daily_Darshan_Stat__c recordDarshanStats(
        Id templeId,
        Date statDate,
        Integer visitorCount,
        String darshanSlot,
        String notes
    ) {
        if (templeId == null || visitorCount == null || visitorCount < 0) {
            throw new AuraHandledException('Temple and non-negative Visitor Count are required.');
        }

        Daily_Darshan_Stat__c stat = new Daily_Darshan_Stat__c(
            Temple__c = templeId,
            Stat_Date__c = statDate != null ? statDate : Date.today(),
            Visitor_Count__c = visitorCount,
            Darshan_Slot__c = String.isBlank(darshanSlot) ? 'Full Day' : darshanSlot,
            Notes__c = notes
        );
        SObjectAccessDecision dec = Security.stripInaccessible(
            AccessType.CREATABLE,
            new List<Daily_Darshan_Stat__c>{ stat }
        );
        insert dec.getRecords();
        return (Daily_Darshan_Stat__c) dec.getRecords()[0];
    }
}
