/**
 * @description Service class for Temple Events, Devotee Registrations, Attendance, and Volunteer Assignments.
 */
public with sharing class EventService {
    @AuraEnabled(cacheable=true)
    public static List<Temple_Event__c> getEvents(Id templeId) {
        if (templeId != null) {
            return [
                SELECT Id, Name, Temple__c, Temple__r.Name, Event_Type__c, Start_DateTime__c,
                       End_DateTime__c, Venue__c, Max_Capacity__c, Registered_Count__c, Status__c, Description__c
                FROM Temple_Event__c
                WHERE Temple__c = :templeId
                WITH USER_MODE
                ORDER BY Start_DateTime__c DESC
            ];
        }
        return [
            SELECT Id, Name, Temple__c, Temple__r.Name, Event_Type__c, Start_DateTime__c,
                   End_DateTime__c, Venue__c, Max_Capacity__c, Registered_Count__c, Status__c, Description__c
            FROM Temple_Event__c
            WITH USER_MODE
            ORDER BY Start_DateTime__c DESC
            LIMIT 200
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Event_Registration__c> getEventRegistrations(Id eventId) {
        if (eventId != null) {
            return [
                SELECT Id, Name, Temple_Event__c, Temple_Event__r.Name, Devotee__c, Devotee__r.Name,
                       Attendee_Count__c, Registration_Status__c, Attendance_Marked_At__c
                FROM Event_Registration__c
                WHERE Temple_Event__c = :eventId
                WITH USER_MODE
                ORDER BY CreatedDate DESC
            ];
        }
        return [
            SELECT Id, Name, Temple_Event__c, Temple_Event__r.Name, Devotee__c, Devotee__r.Name,
                   Attendee_Count__c, Registration_Status__c, Attendance_Marked_At__c
            FROM Event_Registration__c
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 200
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Volunteer_Assignment__c> getVolunteerAssignments(Id templeId) {
        if (templeId != null) {
            return [
                SELECT Id, Name, Temple__c, Temple__r.Name, Temple_Event__c, Temple_Event__r.Name,
                       Volunteer_User__c, Volunteer_User__r.Name, Volunteer_Contact__c, Volunteer_Contact__r.Name,
                       Role_Responsibility__c, Status__c, Completion_Notes__c
                FROM Volunteer_Assignment__c
                WHERE Temple__c = :templeId
                WITH USER_MODE
                ORDER BY CreatedDate DESC
            ];
        }
        return [
            SELECT Id, Name, Temple__c, Temple__r.Name, Temple_Event__c, Temple_Event__r.Name,
                   Volunteer_User__c, Volunteer_User__r.Name, Volunteer_Contact__c, Volunteer_Contact__r.Name,
                   Role_Responsibility__c, Status__c, Completion_Notes__c
            FROM Volunteer_Assignment__c
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 200
        ];
    }

    @AuraEnabled
    public static Temple_Event__c createEvent(
        Id templeId,
        String name,
        String eventType,
        DateTime startDateTime,
        DateTime endDateTime,
        String venue,
        Integer maxCapacity,
        String description
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Events')) {
            throw new AuraHandledException('You do not have permission to create Temple Events.');
        }
        if (templeId == null || String.isBlank(name) || startDateTime == null || endDateTime == null) {
            throw new AuraHandledException('Temple, Event Name, Start and End Date/Time are required.');
        }
        TempleSharingService.assertTempleAccess(templeId);

        Temple_Event__c ev = new Temple_Event__c(
            Temple__c = templeId,
            Name = name.trim(),
            Event_Type__c = String.isBlank(eventType) ? 'Festival' : eventType,
            Start_DateTime__c = startDateTime,
            End_DateTime__c = endDateTime,
            Venue__c = venue,
            Max_Capacity__c = maxCapacity,
            Registered_Count__c = 0,
            Status__c = 'Published',
            Description__c = description
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Temple_Event__c>{ ev });
        insert dec.getRecords();
        Temple_Event__c inserted = (Temple_Event__c) dec.getRecords()[0];
        TempleSharingService.shareByTemple(new List<SObject>{ inserted }, 'Temple_Event__Share', 'Temple__c');
        return inserted;
    }

    @AuraEnabled
    public static Event_Registration__c registerDevoteeForEvent(Id eventId, Id devoteeId, Integer attendeeCount) {
        if (!FeatureManagement.checkPermission('TC_Manage_Events')) {
            throw new AuraHandledException('You do not have permission to register event attendees.');
        }
        if (eventId == null || devoteeId == null) {
            throw new AuraHandledException('Event and Devotee are required.');
        }

        List<Temple_Event__c> events = [
            SELECT Id, Temple__c, Max_Capacity__c, Registered_Count__c
            FROM Temple_Event__c
            WHERE Id = :eventId
            WITH USER_MODE
            LIMIT 1
        ];
        if (events.isEmpty()) {
            throw new AuraHandledException('Event not found or inaccessible.');
        }
        Temple_Event__c ev = events[0];
        Integer count = (attendeeCount != null && attendeeCount > 0) ? attendeeCount : 1;
        Decimal currentRegistered = ev.Registered_Count__c != null ? ev.Registered_Count__c : 0;

        if (ev.Max_Capacity__c != null && ev.Max_Capacity__c > 0 && currentRegistered + count > ev.Max_Capacity__c) {
            throw new AuraHandledException('Event has reached maximum capacity.');
        }

        String uniqueKey = String.valueOf(ev.Id) + '_' + String.valueOf(devoteeId);
        Event_Registration__c reg = new Event_Registration__c(
            Temple_Event__c = ev.Id,
            Temple__c = ev.Temple__c,
            Devotee__c = devoteeId,
            Attendee_Count__c = count,
            Registration_Status__c = 'Confirmed',
            Unique_Registration_Key__c = uniqueKey
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Event_Registration__c>{ reg });
        insert dec.getRecords();
        return (Event_Registration__c) dec.getRecords()[0];
    }

    @AuraEnabled
    public static void markAttendance(Id registrationId) {
        if (!FeatureManagement.checkPermission('TC_Manage_Events')) {
            throw new AuraHandledException('You do not have permission to mark attendance.');
        }
        Event_Registration__c upd = new Event_Registration__c(
            Id = registrationId,
            Registration_Status__c = 'Attended',
            Attendance_Marked_At__c = System.now()
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.UPDATABLE, new List<Event_Registration__c>{ upd });
        update dec.getRecords();
    }

    @AuraEnabled
    public static Volunteer_Assignment__c assignVolunteer(
        Id templeId,
        Id eventId,
        Id volunteerUserId,
        Id volunteerContactId,
        String roleResponsibility
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Events')) {
            throw new AuraHandledException('You do not have permission to assign volunteers.');
        }
        if (templeId == null || String.isBlank(roleResponsibility)) {
            throw new AuraHandledException('Temple and Role / Responsibility are required.');
        }
        TempleSharingService.assertTempleAccess(templeId);

        Volunteer_Assignment__c assignRec = new Volunteer_Assignment__c(
            Temple__c = templeId,
            Temple_Event__c = eventId,
            Volunteer_User__c = volunteerUserId,
            Volunteer_Contact__c = volunteerContactId,
            Role_Responsibility__c = roleResponsibility.trim(),
            Status__c = 'Assigned'
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Volunteer_Assignment__c>{ assignRec });
        insert dec.getRecords();
        Volunteer_Assignment__c inserted = (Volunteer_Assignment__c) dec.getRecords()[0];
        TempleSharingService.shareByTemple(new List<SObject>{ inserted }, 'Volunteer_Assignment__Share', 'Temple__c');
        return inserted;
    }

    @AuraEnabled
    public static void updateVolunteerStatus(Id assignmentId, String newStatus, String completionNotes) {
        Volunteer_Assignment__c upd = new Volunteer_Assignment__c(
            Id = assignmentId,
            Status__c = newStatus,
            Completion_Notes__c = completionNotes
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.UPDATABLE, new List<Volunteer_Assignment__c>{ upd });
        update dec.getRecords();
    }
}
