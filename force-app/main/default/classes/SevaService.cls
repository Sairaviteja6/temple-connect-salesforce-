/**
 * @description Service class for Seva catalogue management and slot-checked Seva bookings.
 */
public with sharing class SevaService {
    @AuraEnabled(cacheable=true)
    public static List<Seva__c> getSevas(Id templeId) {
        if (templeId != null) {
            return [
                SELECT Id, Name, Temple__c, Temple__r.Name, Category__c, Fee__c,
                       Default_Daily_Slots__c, Is_Active__c, Description__c
                FROM Seva__c
                WHERE Temple__c = :templeId
                WITH USER_MODE
                ORDER BY Name ASC
            ];
        }
        return [
            SELECT Id, Name, Temple__c, Temple__r.Name, Category__c, Fee__c,
                   Default_Daily_Slots__c, Is_Active__c, Description__c
            FROM Seva__c
            WITH USER_MODE
            ORDER BY Temple__r.Name ASC, Name ASC
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Seva_Booking__c> getSevaBookings(Id templeId) {
        if (templeId != null) {
            return [
                SELECT Id, Name, Temple__c, Temple__r.Name, Seva__c, Seva__r.Name,
                       Devotee__c, Devotee__r.Name, Booking_Date__c, Slot_Time__c,
                       Quantity__c, Total_Amount__c, Status__c, Assigned_Priest_Name__c,
                       Sankalpam_Notes__c
                FROM Seva_Booking__c
                WHERE Temple__c = :templeId
                WITH USER_MODE
                ORDER BY Booking_Date__c DESC, CreatedDate DESC
                LIMIT 200
            ];
        }
        return [
            SELECT Id, Name, Temple__c, Temple__r.Name, Seva__c, Seva__r.Name,
                   Devotee__c, Devotee__r.Name, Booking_Date__c, Slot_Time__c,
                   Quantity__c, Total_Amount__c, Status__c, Assigned_Priest_Name__c,
                   Sankalpam_Notes__c
            FROM Seva_Booking__c
            WITH USER_MODE
            ORDER BY Booking_Date__c DESC, CreatedDate DESC
            LIMIT 200
        ];
    }

    @AuraEnabled
    public static Seva__c createSeva(
        Id templeId,
        String name,
        String category,
        Decimal fee,
        Integer defaultDailySlots,
        String description
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Sevas')) {
            throw new AuraHandledException('You do not have permission to configure Sevas.');
        }
        if (templeId == null || String.isBlank(name) || fee == null || fee < 0) {
            throw new AuraHandledException('Temple, Seva Name, and non-negative Fee are required.');
        }

        Seva__c seva = new Seva__c(
            Temple__c = templeId,
            Name = name.trim(),
            Category__c = String.isBlank(category) ? 'Archana' : category,
            Fee__c = fee,
            Default_Daily_Slots__c = (defaultDailySlots != null && defaultDailySlots > 0) ? defaultDailySlots : 25,
            Is_Active__c = true,
            Description__c = description
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Seva__c>{ seva });
        insert dec.getRecords();
        return (Seva__c) dec.getRecords()[0];
    }

    /**
     * @description Books a Seva for a Devotee after validating remaining daily slot capacity.
     */
    @AuraEnabled
    public static Seva_Booking__c bookSeva(
        Id sevaId,
        Id devoteeId,
        Date bookingDate,
        String slotTime,
        Integer quantity,
        String assignedPriestName,
        String sankalpamNotes
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Sevas')) {
            throw new AuraHandledException('You do not have permission to book Sevas.');
        }
        if (sevaId == null || devoteeId == null || bookingDate == null) {
            throw new AuraHandledException('Seva, Devotee, and Booking Date are required.');
        }

        Integer qty = (quantity != null && quantity > 0) ? quantity : 1;

        List<Seva__c> sevas = [
            SELECT Id, Temple__c, Fee__c, Default_Daily_Slots__c, Is_Active__c
            FROM Seva__c
            WHERE Id = :sevaId
            WITH USER_MODE
            LIMIT 1
        ];
        if (sevas.isEmpty() || sevas[0].Is_Active__c != true) {
            throw new AuraHandledException('Selected Seva is inactive or inaccessible.');
        }
        Seva__c seva = sevas[0];

        // Check booked slot count for the date
        List<AggregateResult> bookedAgg = [
            SELECT SUM(Quantity__c) bookedQty
            FROM Seva_Booking__c
            WHERE Seva__c = :seva.Id
              AND Booking_Date__c = :bookingDate
              AND Status__c IN ('Pending', 'Confirmed', 'Completed')
            WITH USER_MODE
        ];
        Decimal bookedSoFar = (!bookedAgg.isEmpty() && bookedAgg[0].get('bookedQty') != null)
            ? (Decimal) bookedAgg[0].get('bookedQty')
            : 0;
        Decimal maxSlots = seva.Default_Daily_Slots__c != null ? seva.Default_Daily_Slots__c : 25;

        if (bookedSoFar + qty > maxSlots) {
            throw new AuraHandledException(
                'Insufficient Seva slots for ' + String.valueOf(bookingDate) +
                '. Remaining slots: ' + Integer.valueOf(Math.max(0, maxSlots - bookedSoFar))
            );
        }

        Seva_Booking__c booking = new Seva_Booking__c(
            Temple__c = seva.Temple__c,
            Seva__c = seva.Id,
            Devotee__c = devoteeId,
            Booking_Date__c = bookingDate,
            Slot_Time__c = String.isBlank(slotTime) ? 'Morning' : slotTime,
            Quantity__c = qty,
            Total_Amount__c = (seva.Fee__c != null ? seva.Fee__c : 0) * qty,
            Status__c = 'Confirmed',
            Assigned_Coordinator__c = UserInfo.getUserId(),
            Assigned_Priest_Name__c = assignedPriestName,
            Sankalpam_Notes__c = sankalpamNotes
        );

        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Seva_Booking__c>{ booking });
        insert dec.getRecords();
        return (Seva_Booking__c) dec.getRecords()[0];
    }

    @AuraEnabled
    public static void updateBookingStatus(Id bookingId, String newStatus) {
        if (!FeatureManagement.checkPermission('TC_Manage_Sevas')) {
            throw new AuraHandledException('You do not have permission to update Seva bookings.');
        }
        Seva_Booking__c upd = new Seva_Booking__c(Id = bookingId, Status__c = newStatus);
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.UPDATABLE, new List<Seva_Booking__c>{ upd });
        update dec.getRecords();
    }
}
