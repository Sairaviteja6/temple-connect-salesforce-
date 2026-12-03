/**
 * @description Maintains Unique_Registration_Key__c and updates Temple_Event__c.Registered_Count__c.
 */
trigger EventRegistrationTrigger on Event_Registration__c (before insert, before update, after insert, after update, after delete) {
    if (Trigger.isBefore) {
        for (Event_Registration__c reg : Trigger.new) {
            if (reg.Temple_Event__c != null && reg.Devotee__c != null) {
                reg.Unique_Registration_Key__c = String.valueOf(reg.Temple_Event__c) + '_' + String.valueOf(reg.Devotee__c);
            }
        }
        return;
    }

    Set<Id> eventIds = new Set<Id>();
    if (Trigger.new != null) {
        for (Event_Registration__c reg : Trigger.new) {
            if (reg.Temple_Event__c != null) eventIds.add(reg.Temple_Event__c);
        }
    }
    if (Trigger.old != null) {
        for (Event_Registration__c reg : Trigger.old) {
            if (reg.Temple_Event__c != null) eventIds.add(reg.Temple_Event__c);
        }
    }
    if (eventIds.isEmpty()) {
        return;
    }

    Map<Id, Decimal> totalsByEvent = new Map<Id, Decimal>();
    for (AggregateResult ar : [
        SELECT Temple_Event__c eventId, SUM(Attendee_Count__c) totalAttendees
        FROM Event_Registration__c
        WHERE Temple_Event__c IN :eventIds
          AND Registration_Status__c IN ('Registered', 'Confirmed', 'Attended')
        GROUP BY Temple_Event__c
    ]) {
        totalsByEvent.put((Id) ar.get('eventId'), (Decimal) ar.get('totalAttendees'));
    }

    List<Temple_Event__c> eventsToUpdate = new List<Temple_Event__c>();
    for (Id evId : eventIds) {
        eventsToUpdate.add(new Temple_Event__c(
            Id = evId,
            Registered_Count__c = totalsByEvent.containsKey(evId) ? totalsByEvent.get(evId) : 0
        ));
    }
    update eventsToUpdate;
}
