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

    Map<Id, Decimal> registeredTotals = new Map<Id, Decimal>();
    Map<Id, Decimal> attendedTotals = new Map<Id, Decimal>();
    Map<Id, Decimal> cancelledTotals = new Map<Id, Decimal>();
    for (AggregateResult ar : [
        SELECT Temple_Event__c eventId, Registration_Status__c regStatus, SUM(Attendee_Count__c) totalAttendees
        FROM Event_Registration__c
        WHERE Temple_Event__c IN :eventIds
        GROUP BY Temple_Event__c, Registration_Status__c
    ]) {
        Id evId = (Id) ar.get('eventId');
        String st = (String) ar.get('regStatus');
        Decimal cnt = ar.get('totalAttendees') != null ? (Decimal) ar.get('totalAttendees') : 0;
        if (st == 'Registered' || st == 'Confirmed' || st == 'Attended') {
            registeredTotals.put(evId, (registeredTotals.containsKey(evId) ? registeredTotals.get(evId) : 0) + cnt);
        }
        if (st == 'Attended') {
            attendedTotals.put(evId, (attendedTotals.containsKey(evId) ? attendedTotals.get(evId) : 0) + cnt);
        }
        if (st == 'Cancelled') {
            cancelledTotals.put(evId, (cancelledTotals.containsKey(evId) ? cancelledTotals.get(evId) : 0) + cnt);
        }
    }

    List<Temple_Event__c> eventsToUpdate = new List<Temple_Event__c>();
    for (Id evId : eventIds) {
        eventsToUpdate.add(new Temple_Event__c(
            Id = evId,
            Registered_Count__c = registeredTotals.containsKey(evId) ? registeredTotals.get(evId) : 0,
            Attended_Count__c = attendedTotals.containsKey(evId) ? attendedTotals.get(evId) : 0,
            Cancelled_Count__c = cancelledTotals.containsKey(evId) ? cancelledTotals.get(evId) : 0
        ));
    }
    update eventsToUpdate;
    if (Trigger.isInsert) {
        TempleSharingService.shareByTemple(Trigger.new, 'Event_Registration__Share', 'Temple__c');
    }
}
