/**
 * @description Service class for Seva catalogue management and simplified employee-operated Seva bookings
 *              (Requested -> Confirmed -> Completed / Cancelled), with optional Seva_Slot__c support.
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
                SELECT Id, Name, Temple__c, Temple__r.Name, Seva__c, Seva__r.Name, Seva_Slot__c, Seva_Slot__r.Slot_Label__c,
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
            SELECT Id, Name, Temple__c, Temple__r.Name, Seva__c, Seva__r.Name, Seva_Slot__c, Seva_Slot__r.Slot_Label__c,
                   Devotee__c, Devotee__r.Name, Booking_Date__c, Slot_Time__c,
                   Quantity__c, Total_Amount__c, Status__c, Assigned_Priest_Name__c,
                   Sankalpam_Notes__c
            FROM Seva_Booking__c
            WITH USER_MODE
            ORDER BY Booking_Date__c DESC, CreatedDate DESC
            LIMIT 200
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Seva_Slot__c> getSevaSlots(Id sevaId, Id templeId, Date fromDate) {
        Date effFrom = fromDate != null ? fromDate : Date.today();
        String q =
            'SELECT Id, Name, Seva__c, Seva__r.Name, Seva__r.Fee__c, Temple__c, Temple__r.Name, ' +
            'Slot_Date__c, Slot_Label__c, Start_Time__c, End_Time__c, Capacity__c, Booked_Quantity__c, ' +
            'Available_Quantity__c, Slot_Status__c ' +
            'FROM Seva_Slot__c WHERE Slot_Date__c >= :effFrom';
        if (sevaId != null) {
            q += ' AND Seva__c = :sevaId';
        }
        if (templeId != null) {
            q += ' AND Temple__c = :templeId';
        }
        q += ' WITH USER_MODE ORDER BY Slot_Date__c ASC, Slot_Label__c ASC LIMIT 200';
        return Database.query(q);
    }

    @AuraEnabled
    public static Seva_Slot__c createSevaSlot(
        Id sevaId,
        Date slotDate,
        String slotLabel,
        Integer capacity
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Sevas')) {
            throw new AuraHandledException('You do not have permission to configure Seva slots.');
        }
        if (sevaId == null || slotDate == null || capacity == null || capacity <= 0) {
            throw new AuraHandledException('Seva, Slot Date, and positive Capacity are required.');
        }
        List<Seva__c> sevas = [
            SELECT Id, Temple__c
            FROM Seva__c
            WHERE Id = :sevaId
            WITH USER_MODE
            LIMIT 1
        ];
        if (sevas.isEmpty()) {
            throw new AuraHandledException('Seva not found or inaccessible.');
        }
        TempleSharingService.assertTempleAccess(sevas[0].Temple__c);

        Seva_Slot__c slot = new Seva_Slot__c(
            Seva__c = sevas[0].Id,
            Temple__c = sevas[0].Temple__c,
            Slot_Date__c = slotDate,
            Slot_Label__c = String.isBlank(slotLabel) ? 'Morning' : slotLabel.trim(),
            Capacity__c = capacity,
            Booked_Quantity__c = 0,
            Slot_Status__c = 'Open'
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Seva_Slot__c>{ slot });
        insert dec.getRecords();
        Seva_Slot__c inserted = (Seva_Slot__c) dec.getRecords()[0];
        TempleSharingService.shareByTemple(new List<SObject>{ inserted }, 'Seva_Slot__Share', 'Temple__c');
        return inserted;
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
        TempleSharingService.assertTempleAccess(templeId);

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
        Seva__c inserted = (Seva__c) dec.getRecords()[0];
        TempleSharingService.shareByTemple(new List<SObject>{ inserted }, 'Seva__Share', 'Temple__c');
        return inserted;
    }

    /**
     * @description Optional slot-linked booking (kept for Seva_Slot__c schedule metadata without expiry timers).
     */
    @AuraEnabled
    public static Seva_Booking__c bookSevaSlot(
        Id slotId,
        Id devoteeId,
        Integer quantity,
        String assignedPriestName,
        String sankalpamNotes,
        String initialStatus
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Sevas')) {
            throw new AuraHandledException('You do not have permission to book Sevas.');
        }
        if (slotId == null || devoteeId == null) {
            throw new AuraHandledException('Seva Slot and Devotee are required.');
        }
        if (quantity == null || quantity <= 0) {
            throw new AuraHandledException('Quantity must be greater than zero.');
        }

        List<Seva_Slot__c> slots = [
            SELECT Id, Seva__c, Temple__c, Slot_Date__c, Slot_Label__c, Capacity__c, Booked_Quantity__c,
                   Slot_Status__c, Seva__r.Fee__c, Seva__r.Is_Active__c
            FROM Seva_Slot__c
            WHERE Id = :slotId
            WITH USER_MODE
            LIMIT 1
            FOR UPDATE
        ];
        if (slots.isEmpty()) {
            throw new AuraHandledException('Seva Slot not found or inaccessible.');
        }
        Seva_Slot__c slot = slots[0];
        TempleSharingService.assertTempleAccess(slot.Temple__c);
        verifyDevoteeBelongsToTemple(devoteeId, slot.Temple__c);

        if (slot.Seva__r.Is_Active__c != true || slot.Slot_Status__c == 'Cancelled' || slot.Slot_Status__c == 'Closed') {
            throw new AuraHandledException('Selected Seva Slot is not open for booking.');
        }

        Decimal cap = slot.Capacity__c != null ? slot.Capacity__c : 0;
        Decimal booked = slot.Booked_Quantity__c != null ? slot.Booked_Quantity__c : 0;
        if (cap > 0 && booked + quantity > cap) {
            throw new AuraHandledException(
                'Insufficient Seva slot capacity. Remaining slots: ' + Integer.valueOf(Math.max(0, cap - booked))
            );
        }

        String effStatus = String.isBlank(initialStatus) ? 'Requested' : initialStatus;
        slot.Booked_Quantity__c = booked + quantity;
        if (cap > 0 && slot.Booked_Quantity__c >= cap) {
            slot.Slot_Status__c = 'Full';
        }
        update slot;

        String mappedTime = normalizeSlotTime(slot.Slot_Label__c);
        Seva_Booking__c booking = new Seva_Booking__c(
            Temple__c = slot.Temple__c,
            Seva__c = slot.Seva__c,
            Seva_Slot__c = slot.Id,
            Devotee__c = devoteeId,
            Booking_Date__c = slot.Slot_Date__c,
            Slot_Time__c = mappedTime,
            Quantity__c = quantity,
            Total_Amount__c = (slot.Seva__r.Fee__c != null ? slot.Seva__r.Fee__c : 0) * quantity,
            Status__c = effStatus,
            Assigned_Coordinator__c = UserInfo.getUserId(),
            Assigned_Priest_Name__c = assignedPriestName,
            Sankalpam_Notes__c = sankalpamNotes
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Seva_Booking__c>{ booking });
        insert dec.getRecords();
        Seva_Booking__c inserted = (Seva_Booking__c) dec.getRecords()[0];
        TempleSharingService.shareByTemple(new List<SObject>{ inserted }, 'Seva_Booking__Share', 'Temple__c');
        return inserted;
    }

    /**
     * @description Simplified employee-operated Seva booking creating a Requested booking directly
     *              for a temple-scoped Devotee without requiring Seva_Slot__c locking/expiry.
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
        if (quantity != null && quantity <= 0) {
            throw new AuraHandledException('Quantity must be greater than zero.');
        }
        Integer qty = quantity != null ? quantity : 1;
        String effSlotTime = String.isBlank(slotTime) ? 'Morning' : slotTime;

        List<Seva__c> sevas = [
            SELECT Id, Temple__c, Fee__c, Is_Active__c
            FROM Seva__c
            WHERE Id = :sevaId
            WITH USER_MODE
            LIMIT 1
        ];
        if (sevas.isEmpty() || sevas[0].Is_Active__c != true) {
            throw new AuraHandledException('Selected Seva is inactive or inaccessible.');
        }
        Seva__c seva = sevas[0];
        TempleSharingService.assertTempleAccess(seva.Temple__c);
        verifyDevoteeBelongsToTemple(devoteeId, seva.Temple__c);

        Seva_Booking__c booking = new Seva_Booking__c(
            Temple__c = seva.Temple__c,
            Seva__c = seva.Id,
            Devotee__c = devoteeId,
            Booking_Date__c = bookingDate,
            Slot_Time__c = effSlotTime,
            Quantity__c = qty,
            Total_Amount__c = (seva.Fee__c != null ? seva.Fee__c : 0) * qty,
            Status__c = 'Requested',
            Assigned_Coordinator__c = UserInfo.getUserId(),
            Assigned_Priest_Name__c = assignedPriestName,
            Sankalpam_Notes__c = sankalpamNotes
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Seva_Booking__c>{ booking });
        insert dec.getRecords();
        Seva_Booking__c inserted = (Seva_Booking__c) dec.getRecords()[0];
        TempleSharingService.shareByTemple(new List<SObject>{ inserted }, 'Seva_Booking__Share', 'Temple__c');
        return inserted;
    }

    /**
     * @description Updates Seva booking lifecycle status (Requested -> Confirmed -> Completed / Cancelled)
     *              and releases any linked Seva_Slot__c capacity on cancellation.
     */
    @AuraEnabled
    public static void updateBookingStatus(Id bookingId, String newStatus) {
        if (!FeatureManagement.checkPermission('TC_Manage_Sevas')) {
            throw new AuraHandledException('You do not have permission to update Seva bookings.');
        }
        if (bookingId == null || String.isBlank(newStatus)) {
            throw new AuraHandledException('Booking ID and target status are required.');
        }
        List<Seva_Booking__c> bookings = [
            SELECT Id, Temple__c, Seva_Slot__c, Quantity__c, Status__c
            FROM Seva_Booking__c
            WHERE Id = :bookingId
            WITH USER_MODE
            LIMIT 1
        ];
        if (bookings.isEmpty()) {
            throw new AuraHandledException('Seva booking not found or inaccessible.');
        }
        Seva_Booking__c b = bookings[0];
        TempleSharingService.assertTempleAccess(b.Temple__c);

        if (b.Seva_Slot__c != null && newStatus == 'Cancelled' && b.Status__c != 'Cancelled') {
            List<Seva_Slot__c> slots = [
                SELECT Id, Capacity__c, Booked_Quantity__c, Slot_Status__c
                FROM Seva_Slot__c
                WHERE Id = :b.Seva_Slot__c
                LIMIT 1
                FOR UPDATE
            ];
            if (!slots.isEmpty()) {
                Seva_Slot__c slot = slots[0];
                Decimal currentBooked = slot.Booked_Quantity__c != null ? slot.Booked_Quantity__c : 0;
                Decimal releaseQty = b.Quantity__c != null ? b.Quantity__c : 0;
                slot.Booked_Quantity__c = Math.max(0, currentBooked - releaseQty);
                if (slot.Booked_Quantity__c < (slot.Capacity__c != null ? slot.Capacity__c : 0)) {
                    slot.Slot_Status__c = 'Open';
                }
                update slot;
            }
        }

        Seva_Booking__c upd = new Seva_Booking__c(Id = bookingId, Status__c = newStatus);
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.UPDATABLE, new List<Seva_Booking__c>{ upd });
        update dec.getRecords();
    }

    private static void verifyDevoteeBelongsToTemple(Id devoteeId, Id templeId) {
        List<Contact> matching = [
            SELECT Id
            FROM Contact
            WHERE Id = :devoteeId AND AccountId = :templeId
            WITH USER_MODE
            LIMIT 1
        ];
        if (matching.isEmpty()) {
            throw new AuraHandledException('Selected Devotee does not belong to the Seva Temple.');
        }
    }

    private static String normalizeSlotTime(String slotLabel) {
        if (String.isBlank(slotLabel)) return 'Morning';
        String lower = slotLabel.toLowerCase();
        if (lower.contains('midday') || lower.contains('noon')) return 'Midday';
        if (lower.contains('evening') || lower.contains('pm')) return 'Evening';
        if (lower.contains('special')) return 'Special';
        return 'Morning';
    }
}
