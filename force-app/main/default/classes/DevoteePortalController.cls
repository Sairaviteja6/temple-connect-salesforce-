/**
 * @description Controller supporting the Devotee Self-Service Portal (Phase 6).
 *              Allows devotees to browse active Temples, Sevas, and Events, register/sign in
 *              via email/phone without duplicating Contact records, book Sevas, register for Events,
 *              and view their personal booking, donation, and receipt history.
 */
public with sharing class DevoteePortalController {
    public class PortalCatalog {
        @AuraEnabled public List<Account> temples;
        @AuraEnabled public List<Seva__c> sevas;
        @AuraEnabled public List<Temple_Event__c> events;
        @AuraEnabled public List<Announcement__c> announcements;
    }

    public class DevoteeHistory {
        @AuraEnabled public Contact devotee;
        @AuraEnabled public List<Temple_Membership__c> memberships;
        @AuraEnabled public List<Seva_Booking__c> sevaBookings;
        @AuraEnabled public List<Event_Registration__c> eventRegistrations;
        @AuraEnabled public List<Donation__c> donations;
        @AuraEnabled public List<Donation_Receipt__c> receipts;
    }

    @AuraEnabled(cacheable=true)
    public static PortalCatalog getPortalCatalog(Id templeId) {
        PortalCatalog cat = new PortalCatalog();
        cat.temples = [
            SELECT Id, Name, Temple_Code__c, Presiding_Deity__c, Daily_Darshan_Timings__c,
                   BillingCity, District__c, BillingState, Operational_Status__c,
                   Organization_Type__c, ParentId, Parent.Name
            FROM Account
            WHERE RecordType.DeveloperName = 'Temple' AND Operational_Status__c = 'Active'
            WITH USER_MODE
            ORDER BY Name ASC
        ];

        Id targetTemple = templeId != null ? templeId : (!cat.temples.isEmpty() ? cat.temples[0].Id : null);
        if (targetTemple != null) {
            cat.sevas = [
                SELECT Id, Name, Temple__c, Category__c, Fee__c, Default_Daily_Slots__c, Description__c
                FROM Seva__c
                WHERE Temple__c = :targetTemple AND Is_Active__c = true
                WITH USER_MODE
                ORDER BY Name ASC
            ];
            cat.events = [
                SELECT Id, Name, Temple__c, Event_Type__c, Start_DateTime__c, End_DateTime__c,
                       Venue__c, Max_Capacity__c, Registered_Count__c, Status__c, Description__c
                FROM Temple_Event__c
                WHERE Temple__c = :targetTemple AND Status__c IN ('Published', 'Ongoing')
                WITH USER_MODE
                ORDER BY Start_DateTime__c ASC
            ];
            cat.announcements = [
                SELECT Id, Name, Category__c, Scope__c, Publish_Date__c, Message_Body__c
                FROM Announcement__c
                WHERE Status__c = 'Published' AND (Temple__c = :targetTemple OR Scope__c = 'Peetham-Wide')
                WITH USER_MODE
                ORDER BY Publish_Date__c DESC
                LIMIT 10
            ];
        } else {
            cat.sevas = new List<Seva__c>();
            cat.events = new List<Temple_Event__c>();
            cat.announcements = new List<Announcement__c>();
        }
        return cat;
    }

    @AuraEnabled
    public static DevoteeService.RegistrationResult portalRegisterOrSignIn(
        Id templeId,
        String firstName,
        String lastName,
        String email,
        String phone,
        Boolean communicationConsent
    ) {
        DevoteeService.DevoteeInput input = new DevoteeService.DevoteeInput();
        input.templeId = templeId;
        input.firstName = firstName;
        input.lastName = String.isBlank(lastName) ? 'Devotee' : lastName;
        input.email = email;
        input.phone = phone;
        input.registrationSource = 'Devotee Portal';
        input.communicationConsent = communicationConsent == true;
        input.emailOptIn = communicationConsent == true;
        return DevoteeService.registerOrLinkDevotee(input);
    }

    @AuraEnabled
    public static Seva_Booking__c portalBookSeva(
        Id sevaId,
        Id devoteeId,
        Date bookingDate,
        String slotTime,
        Integer quantity,
        String sankalpamNotes
    ) {
        return SevaService.bookSeva(sevaId, devoteeId, bookingDate, slotTime, quantity, null, sankalpamNotes);
    }

    @AuraEnabled
    public static Event_Registration__c portalRegisterEvent(Id eventId, Id devoteeId, Integer attendeeCount) {
        return EventService.registerDevoteeForEvent(eventId, devoteeId, attendeeCount);
    }

    @AuraEnabled
    public static DonationService.DonationRecordResult portalRecordOffering(
        Id templeId,
        Id devoteeId,
        Decimal amount,
        String paymentMode,
        String purpose,
        String referenceNumber,
        String remarks
    ) {
        DonationService.DonationInput input = new DonationService.DonationInput();
        input.templeId = templeId;
        input.devoteeId = devoteeId;
        input.isAnonymous = (devoteeId == null);
        input.amount = amount;
        input.paymentMode = String.isBlank(paymentMode) ? 'UPI' : paymentMode;
        input.purpose = String.isBlank(purpose) ? 'General Hundi' : purpose;
        input.referenceNumber = referenceNumber;
        input.remarks = String.isBlank(remarks) ? 'Submitted via Devotee Self-Service Portal' : remarks;
        return DonationService.recordDonationAndGenerateReceipt(input);
    }

    @AuraEnabled(cacheable=true)
    public static DonationService.ReceiptPrintData getPortalReceiptDetails(Id receiptId) {
        return DonationService.getReceiptDetails(receiptId);
    }

    @AuraEnabled
    public static DevoteeHistory getDevoteePortalHistory(Id devoteeId) {
        if (devoteeId == null) {
            throw new AuraHandledException('Devotee ID is required.');
        }

        List<Contact> contacts = [
            SELECT Id, Name, Devotee_Code__c, Email, Phone, MobilePhone, Gotra__c, Nakshatra__c, Preferred_Language__c
            FROM Contact
            WHERE Id = :devoteeId
            WITH USER_MODE
            LIMIT 1
        ];
        if (contacts.isEmpty()) {
            throw new AuraHandledException('Devotee profile not found.');
        }

        DevoteeHistory hist = new DevoteeHistory();
        hist.devotee = contacts[0];
        hist.memberships = [
            SELECT Id, Name, Temple__r.Name, Temple__r.Temple_Code__c, Membership_Status__c, Joined_Date__c
            FROM Temple_Membership__c
            WHERE Devotee__c = :devoteeId
            WITH USER_MODE
            ORDER BY Joined_Date__c DESC
        ];
        hist.sevaBookings = [
            SELECT Id, Name, Temple__r.Name, Seva__r.Name, Booking_Date__c, Slot_Time__c, Quantity__c, Total_Amount__c, Status__c
            FROM Seva_Booking__c
            WHERE Devotee__c = :devoteeId
            WITH USER_MODE
            ORDER BY Booking_Date__c DESC
            LIMIT 50
        ];
        hist.eventRegistrations = [
            SELECT Id, Name, Temple__r.Name, Temple_Event__r.Name, Attendee_Count__c, Registration_Status__c
            FROM Event_Registration__c
            WHERE Devotee__c = :devoteeId
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 50
        ];
        hist.donations = [
            SELECT Id, Name, Temple__r.Name, Donation_Date__c, Amount__c, Payment_Mode__c, Donation_Purpose__c, Status__c
            FROM Donation__c
            WHERE Devotee__c = :devoteeId
            WITH USER_MODE
            ORDER BY Donation_Date__c DESC
            LIMIT 50
        ];
        hist.receipts = [
            SELECT Id, Name, Receipt_Number__c, Temple__r.Name, Receipt_Date__c, Amount__c, Status__c
            FROM Donation_Receipt__c
            WHERE Devotee__c = :devoteeId
            WITH USER_MODE
            ORDER BY Receipt_Date__c DESC
            LIMIT 50
        ];
        return hist;
    }
}
