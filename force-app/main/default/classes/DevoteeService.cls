/**
 * @description Centralized Devotee CRM service. Enforces single-Contact deduplication
 *              across multiple affiliated Temples via Temple_Membership__c, supports bulk CSV imports,
 *              and returns role/permission context for UI navigation.
 */
public with sharing class DevoteeService {
    private static Id devoteeRecordTypeId;

    public class DevoteeInput {
        @AuraEnabled public String firstName { get; set; }
        @AuraEnabled public String lastName { get; set; }
        @AuraEnabled public String email { get; set; }
        @AuraEnabled public String phone { get; set; }
        @AuraEnabled public String mobilePhone { get; set; }
        @AuraEnabled public Id templeId { get; set; }
        @AuraEnabled public String gotra { get; set; }
        @AuraEnabled public String nakshatra { get; set; }
        @AuraEnabled public String rashi { get; set; }
        @AuraEnabled public String preferredLanguage { get; set; }
        @AuraEnabled public String registrationSource { get; set; }
        @AuraEnabled public Boolean communicationConsent { get; set; }
        @AuraEnabled public Boolean emailOptIn { get; set; }
        @AuraEnabled public Boolean smsWhatsAppOptIn { get; set; }
        @AuraEnabled public String familyDetails { get; set; }
        @AuraEnabled public String consentChannel { get; set; }
        @AuraEnabled public Id existingContactId { get; set; }
    }

    public class RegistrationResult {
        @AuraEnabled public Id contactId;
        @AuraEnabled public Id membershipId;
        @AuraEnabled public Boolean isExistingDevotee;
        @AuraEnabled public Boolean isNewMembership;
        @AuraEnabled public String devoteeName;
    }

    public class ImportSummary {
        @AuraEnabled public Integer totalProcessed = 0;
        @AuraEnabled public Integer createdContacts = 0;
        @AuraEnabled public Integer linkedExistingContacts = 0;
        @AuraEnabled public Integer newMemberships = 0;
        @AuraEnabled public Integer existingMemberships = 0;
        @AuraEnabled public Integer failedRows = 0;
        @AuraEnabled public List<String> errorMessages = new List<String>();
    }

    public class DevoteeProfile {
        @AuraEnabled public Contact contact;
        @AuraEnabled public List<Temple_Membership__c> memberships;
        @AuraEnabled public List<Donation__c> donations;
        @AuraEnabled public List<Seva_Booking__c> sevaBookings;
        @AuraEnabled public List<Event_Registration__c> eventRegistrations;
    }

    public class UserContext {
        @AuraEnabled public Id userId;
        @AuraEnabled public String userName;
        @AuraEnabled public String roleName;
        @AuraEnabled public Boolean canAccessPeethamCommand;
        @AuraEnabled public Boolean canManageTemples;
        @AuraEnabled public Boolean canManageDevotees;
        @AuraEnabled public Boolean canManageFinancials;
        @AuraEnabled public Boolean canManageSevas;
        @AuraEnabled public Boolean canManageEvents;
        @AuraEnabled public Boolean canManageInventory;
        @AuraEnabled public Boolean canViewConsolidatedReports;
    }

    public static Id getDevoteeRecordTypeId() {
        if (devoteeRecordTypeId == null) {
            devoteeRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Devotee')
                .getRecordTypeId();
        }
        return devoteeRecordTypeId;
    }

    /**
     * @description Returns current user identity and custom permission flags for navigation rendering.
     */
    @AuraEnabled(cacheable=true)
    public static UserContext getCurrentUserContext() {
        User u = [
            SELECT Id, Name, UserRole.Name
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];
        UserContext ctx = new UserContext();
        ctx.userId = u.Id;
        ctx.userName = u.Name;
        ctx.roleName = u.UserRole != null ? u.UserRole.Name : 'Internal User';
        ctx.canAccessPeethamCommand = FeatureManagement.checkPermission('TC_Access_Peetham_Command');
        ctx.canManageTemples = FeatureManagement.checkPermission('TC_Manage_Temples');
        ctx.canManageDevotees = FeatureManagement.checkPermission('TC_Manage_Devotees');
        ctx.canManageFinancials = FeatureManagement.checkPermission('TC_Manage_Financials');
        ctx.canManageSevas = FeatureManagement.checkPermission('TC_Manage_Sevas');
        ctx.canManageEvents = FeatureManagement.checkPermission('TC_Manage_Events');
        ctx.canManageInventory = FeatureManagement.checkPermission('TC_Manage_Inventory');
        ctx.canViewConsolidatedReports = FeatureManagement.checkPermission('TC_View_Consolidated_Reports');
        return ctx;
    }

    /**
     * @description Registers a devotee at a Temple or links an existing centralized Contact
     *              to the Temple without creating duplicate Contact records.
     */
    @AuraEnabled
    public static RegistrationResult registerOrLinkDevotee(DevoteeInput input) {
        if (!FeatureManagement.checkPermission('TC_Manage_Devotees')) {
            throw new AuraHandledException('You do not have permission to register or manage devotees.');
        }
        if (input == null || String.isBlank(input.lastName) || input.templeId == null) {
            throw new AuraHandledException('Devotee Last Name and Temple are required.');
        }
        if (String.isBlank(input.email) && String.isBlank(input.phone) && String.isBlank(input.mobilePhone)) {
            throw new AuraHandledException('Provide at least an Email or Phone number to prevent duplicate devotee profiles.');
        }

        Account targetTemple = verifyAccessibleTemple(input.templeId);
        DeduplicationHelper helper = new DeduplicationHelper();
        return helper.upsertDevoteeAndMembership(input, targetTemple);
    }

    /**
     * @description Bulk-safe import of devotee rows (e.g., parsed from Excel/CSV) for a target Temple.
     *              Deduplicates against existing Contacts and within the import batch itself.
     */
    @AuraEnabled
    public static ImportSummary importDevoteesCsv(Id templeId, List<DevoteeInput> rows) {
        if (!FeatureManagement.checkPermission('TC_Manage_Devotees')) {
            throw new AuraHandledException('You do not have permission to import devotees.');
        }
        if (templeId == null || rows == null || rows.isEmpty()) {
            throw new AuraHandledException('Target Temple and at least one devotee row are required.');
        }
        if (rows.size() > 200) {
            throw new AuraHandledException('Please import up to 200 rows per batch.');
        }

        Account targetTemple = verifyAccessibleTemple(templeId);
        DeduplicationHelper helper = new DeduplicationHelper();
        return helper.bulkImportDevotees(targetTemple, rows);
    }

    /**
     * @description Searches accessible Devotees for the current user, optionally scoped to a Temple.
     */
    @AuraEnabled(cacheable=true)
    public static List<Contact> searchDevotees(String searchTerm, Id templeId) {
        String term = String.isBlank(searchTerm) ? '%' : '%' + String.escapeSingleQuotes(searchTerm.trim()) + '%';

        if (templeId != null) {
            return [
                SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                       Devotee_Code__c, Gotra__c, Nakshatra__c, Rashi__c,
                       Preferred_Language__c, Communication_Consent__c, Email_Opt_In__c,
                       SMS_WhatsApp_Opt_In__c, Registration_Source__c, Primary_Temple__c,
                       Primary_Temple__r.Name, MailingCity, MailingState
                FROM Contact
                WHERE RecordTypeId = :getDevoteeRecordTypeId()
                  AND Id IN (
                      SELECT Devotee__c
                      FROM Temple_Membership__c
                      WHERE Temple__c = :templeId AND Membership_Status__c = 'Active'
                  )
                  AND (Name LIKE :term OR Email LIKE :term OR Phone LIKE :term OR MobilePhone LIKE :term OR Devotee_Code__c LIKE :term)
                WITH USER_MODE
                ORDER BY Name ASC
                LIMIT 100
            ];
        }

        return [
            SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                   Devotee_Code__c, Gotra__c, Nakshatra__c, Rashi__c,
                   Preferred_Language__c, Communication_Consent__c, Email_Opt_In__c,
                   SMS_WhatsApp_Opt_In__c, Registration_Source__c, Primary_Temple__c,
                   Primary_Temple__r.Name, MailingCity, MailingState
            FROM Contact
            WHERE RecordTypeId = :getDevoteeRecordTypeId()
              AND (Name LIKE :term OR Email LIKE :term OR Phone LIKE :term OR MobilePhone LIKE :term OR Devotee_Code__c LIKE :term)
            WITH USER_MODE
            ORDER BY Name ASC
            LIMIT 100
        ];
    }

    /**
     * @description Retrieves full centralized profile and connected Temple Memberships for a Devotee.
     */
    @AuraEnabled(cacheable=true)
    public static DevoteeProfile getDevoteeProfile(Id contactId) {
        if (contactId == null) {
            throw new AuraHandledException('Devotee Contact ID is required.');
        }

        List<Contact> contacts = [
            SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                   Devotee_Code__c, Gotra__c, Nakshatra__c, Rashi__c, Family_Details__c,
                   Preferred_Language__c, Communication_Consent__c, Email_Opt_In__c,
                   SMS_WhatsApp_Opt_In__c, Consent_Captured_Date__c, Registration_Source__c,
                   Primary_Temple__c, Primary_Temple__r.Name, MailingStreet, MailingCity, MailingState, MailingPostalCode
            FROM Contact
            WHERE Id = :contactId AND RecordTypeId = :getDevoteeRecordTypeId()
            WITH USER_MODE
            LIMIT 1
        ];
        if (contacts.isEmpty()) {
            throw new AuraHandledException('Devotee record not found or inaccessible.');
        }

        DevoteeProfile profile = new DevoteeProfile();
        profile.contact = contacts[0];
        profile.memberships = [
            SELECT Id, Name, Temple__c, Temple__r.Name, Temple__r.Temple_Code__c,
                   Membership_Status__c, Joined_Date__c, Last_Visit_Date__c, Communication_Consent__c
            FROM Temple_Membership__c
            WHERE Devotee__c = :contactId
            WITH USER_MODE
            ORDER BY Joined_Date__c DESC
        ];
        profile.donations = [
            SELECT Id, Name, Temple__r.Name, Donation_Date__c, Amount__c, Payment_Mode__c, Donation_Purpose__c, Status__c
            FROM Donation__c
            WHERE Devotee__c = :contactId
            WITH USER_MODE
            ORDER BY Donation_Date__c DESC
            LIMIT 25
        ];
        profile.sevaBookings = [
            SELECT Id, Name, Temple__r.Name, Seva__r.Name, Booking_Date__c, Slot_Time__c, Total_Amount__c, Status__c
            FROM Seva_Booking__c
            WHERE Devotee__c = :contactId
            WITH USER_MODE
            ORDER BY Booking_Date__c DESC
            LIMIT 25
        ];
        profile.eventRegistrations = [
            SELECT Id, Name, Temple__r.Name, Temple_Event__r.Name, Attendee_Count__c, Registration_Status__c
            FROM Event_Registration__c
            WHERE Devotee__c = :contactId
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 25
        ];
        return profile;
    }

    private static Account verifyAccessibleTemple(Id templeId) {
        List<Account> accessibleTemples = [
            SELECT Id, ParentId
            FROM Account
            WHERE Id = :templeId AND RecordType.DeveloperName = 'Temple'
            WITH USER_MODE
            LIMIT 1
        ];
        if (accessibleTemples.isEmpty()) {
            throw new AuraHandledException('Target Temple is invalid or inaccessible.');
        }
        return accessibleTemples[0];
    }

    /**
     * @description Narrow internal helper that performs cross-temple duplicate lookup so a devotee
     *              registered at Temple A is matched and linked at Temple B instead of duplicated.
     */
    private without sharing class DeduplicationHelper {
        public RegistrationResult upsertDevoteeAndMembership(DevoteeInput input, Account targetTemple) {
            String normalizedEmail = String.isBlank(input.email) ? null : input.email.trim().toLowerCase();
            Set<String> phoneCandidates = collectPhoneCandidates(input.phone, input.mobilePhone);

            Contact devotee = resolveConfidentContact(input, normalizedEmail, phoneCandidates);
            Boolean isExisting = false;

            if (devotee != null) {
                isExisting = true;
            } else {
                devotee = buildNewContact(input, normalizedEmail, targetTemple);
                insert devotee;
            }

            String membershipKey = String.valueOf(devotee.Id) + '_' + String.valueOf(targetTemple.Id);
            List<Temple_Membership__c> existingMemberships = [
                SELECT Id, Membership_Status__c
                FROM Temple_Membership__c
                WHERE Membership_Key__c = :membershipKey
                LIMIT 1
            ];

            Temple_Membership__c membership;
            Boolean isNewMembership = false;
            if (existingMemberships.isEmpty()) {
                membership = new Temple_Membership__c(
                    Devotee__c = devotee.Id,
                    Temple__c = targetTemple.Id,
                    Membership_Key__c = membershipKey,
                    Membership_Status__c = 'Active',
                    Joined_Date__c = Date.today(),
                    Last_Visit_Date__c = Date.today(),
                    Communication_Consent__c = input.communicationConsent == true,
                    Consent_Date__c = input.communicationConsent == true ? System.now() : null,
                    Consent_Channel__c = String.isBlank(input.consentChannel) ? 'In-Person' : input.consentChannel,
                    Membership_Source__c = String.isBlank(input.registrationSource) ? 'Admin Entry' : input.registrationSource
                );
                insert membership;
                isNewMembership = true;
            } else {
                membership = existingMemberships[0];
                if (membership.Membership_Status__c != 'Active') {
                    membership.Membership_Status__c = 'Active';
                }
                membership.Last_Visit_Date__c = Date.today();
                update membership;
            }

            RegistrationResult res = new RegistrationResult();
            res.contactId = devotee.Id;
            res.membershipId = membership.Id;
            res.isExistingDevotee = isExisting;
            res.isNewMembership = isNewMembership;
            res.devoteeName = (String.isBlank(devotee.FirstName) ? '' : devotee.FirstName + ' ') + devotee.LastName;
            return res;
        }

        public ImportSummary bulkImportDevotees(Account targetTemple, List<DevoteeInput> rows) {
            ImportSummary summary = new ImportSummary();
            Set<String> allEmails = new Set<String>();
            Set<String> allPhones = new Set<String>();
            List<DevoteeInput> validRows = new List<DevoteeInput>();

            Integer rowIndex = 0;
            for (DevoteeInput row : rows) {
                rowIndex++;
                if (row == null || String.isBlank(row.lastName)
                    || (String.isBlank(row.email) && String.isBlank(row.phone) && String.isBlank(row.mobilePhone))) {
                    summary.failedRows++;
                    summary.errorMessages.add('Row ' + rowIndex + ': Last Name and Email or Phone are required.');
                    continue;
                }
                if (!String.isBlank(row.email)) {
                    allEmails.add(row.email.trim().toLowerCase());
                }
                allPhones.addAll(collectPhoneCandidates(row.phone, row.mobilePhone));
                validRows.add(row);
            }

            Map<String, Contact> byEmail = new Map<String, Contact>();
            Map<String, Contact> byPhone = new Map<String, Contact>();
            Id rtId = getDevoteeRecordTypeId();

            if (!allEmails.isEmpty() || !allPhones.isEmpty()) {
                for (Contact c : [
                    SELECT Id, FirstName, LastName, Email, Phone, MobilePhone
                    FROM Contact
                    WHERE RecordTypeId = :rtId
                      AND (Email IN :allEmails OR Phone IN :allPhones OR MobilePhone IN :allPhones)
                ]) {
                    if (!String.isBlank(c.Email)) {
                        byEmail.put(c.Email.trim().toLowerCase(), c);
                    }
                    if (!String.isBlank(c.Phone)) {
                        byPhone.put(normalizePhone(c.Phone), c);
                        byPhone.put(c.Phone.trim(), c);
                    }
                    if (!String.isBlank(c.MobilePhone)) {
                        byPhone.put(normalizePhone(c.MobilePhone), c);
                        byPhone.put(c.MobilePhone.trim(), c);
                    }
                }
            }

            List<Contact> contactsToInsert = new List<Contact>();
            Map<String, Contact> pendingByKey = new Map<String, Contact>();
            List<DevoteeInput> rowsNeedingNewContact = new List<DevoteeInput>();
            List<Contact> matchedContactsForRows = new List<Contact>();

            for (DevoteeInput row : validRows) {
                summary.totalProcessed++;
                String emailKey = String.isBlank(row.email) ? null : row.email.trim().toLowerCase();
                String phoneKey = normalizePhone(row.phone);
                String mobileKey = normalizePhone(row.mobilePhone);

                Contact matched = null;
                if (emailKey != null && byEmail.containsKey(emailKey)) {
                    matched = byEmail.get(emailKey);
                } else if (phoneKey != null && byPhone.containsKey(phoneKey)) {
                    matched = byPhone.get(phoneKey);
                } else if (mobileKey != null && byPhone.containsKey(mobileKey)) {
                    matched = byPhone.get(mobileKey);
                } else if (emailKey != null && pendingByKey.containsKey('E:' + emailKey)) {
                    matched = pendingByKey.get('E:' + emailKey);
                } else if (phoneKey != null && pendingByKey.containsKey('P:' + phoneKey)) {
                    matched = pendingByKey.get('P:' + phoneKey);
                } else if (mobileKey != null && pendingByKey.containsKey('P:' + mobileKey)) {
                    matched = pendingByKey.get('P:' + mobileKey);
                }

                if (matched != null) {
                    summary.linkedExistingContacts++;
                    matchedContactsForRows.add(matched);
                } else {
                    Contact newCon = buildNewContact(row, emailKey, targetTemple);
                    if (String.isBlank(row.registrationSource)) {
                        newCon.Registration_Source__c = 'Excel Import';
                    }
                    contactsToInsert.add(newCon);
                    rowsNeedingNewContact.add(row);
                    matchedContactsForRows.add(newCon);
                    if (emailKey != null) {
                        pendingByKey.put('E:' + emailKey, newCon);
                    }
                    if (phoneKey != null) {
                        pendingByKey.put('P:' + phoneKey, newCon);
                    }
                    if (mobileKey != null) {
                        pendingByKey.put('P:' + mobileKey, newCon);
                    }
                }
            }

            if (!contactsToInsert.isEmpty()) {
                Database.SaveResult[] contactResults = Database.insert(contactsToInsert, false);
                for (Integer i = 0; i < contactResults.size(); i++) {
                    if (contactResults[i].isSuccess()) {
                        summary.createdContacts++;
                    } else {
                        summary.failedRows++;
                        summary.errorMessages.add(contactResults[i].getErrors()[0].getMessage());
                    }
                }
            }

            Set<Id> allContactIds = new Set<Id>();
            for (Contact c : matchedContactsForRows) {
                if (c.Id != null) {
                    allContactIds.add(c.Id);
                }
            }

            Map<String, Temple_Membership__c> existingMembershipByKey = new Map<String, Temple_Membership__c>();
            if (!allContactIds.isEmpty()) {
                for (Temple_Membership__c tm : [
                    SELECT Id, Membership_Key__c, Membership_Status__c
                    FROM Temple_Membership__c
                    WHERE Devotee__c IN :allContactIds AND Temple__c = :targetTemple.Id
                ]) {
                    existingMembershipByKey.put(tm.Membership_Key__c, tm);
                }
            }

            Map<String, Temple_Membership__c> toInsertByKey = new Map<String, Temple_Membership__c>();
            List<Temple_Membership__c> toUpdate = new List<Temple_Membership__c>();
            Set<Id> updatedMembershipIds = new Set<Id>();

            for (Integer i = 0; i < validRows.size(); i++) {
                Contact c = matchedContactsForRows[i];
                if (c.Id == null) {
                    continue;
                }
                String key = String.valueOf(c.Id) + '_' + String.valueOf(targetTemple.Id);
                if (existingMembershipByKey.containsKey(key)) {
                    Temple_Membership__c existingTm = existingMembershipByKey.get(key);
                    if (!updatedMembershipIds.contains(existingTm.Id)) {
                        existingTm.Last_Visit_Date__c = Date.today();
                        if (existingTm.Membership_Status__c != 'Active') {
                            existingTm.Membership_Status__c = 'Active';
                        }
                        toUpdate.add(existingTm);
                        updatedMembershipIds.add(existingTm.Id);
                        summary.existingMemberships++;
                    }
                } else if (!toInsertByKey.containsKey(key)) {
                    DevoteeInput row = validRows[i];
                    toInsertByKey.put(key, new Temple_Membership__c(
                        Devotee__c = c.Id,
                        Temple__c = targetTemple.Id,
                        Membership_Key__c = key,
                        Membership_Status__c = 'Active',
                        Joined_Date__c = Date.today(),
                        Last_Visit_Date__c = Date.today(),
                        Communication_Consent__c = row.communicationConsent == true,
                        Consent_Date__c = row.communicationConsent == true ? System.now() : null,
                        Consent_Channel__c = String.isBlank(row.consentChannel) ? 'CSV Import' : row.consentChannel,
                        Membership_Source__c = String.isBlank(row.registrationSource) ? 'Excel Import' : row.registrationSource
                    ));
                }
            }

            if (!toInsertByKey.isEmpty()) {
                Database.SaveResult[] tmResults = Database.insert(toInsertByKey.values(), false);
                for (Database.SaveResult sr : tmResults) {
                    if (sr.isSuccess()) {
                        summary.newMemberships++;
                    } else {
                        summary.failedRows++;
                        summary.errorMessages.add(sr.getErrors()[0].getMessage());
                    }
                }
            }
            if (!toUpdate.isEmpty()) {
                Database.update(toUpdate, false);
            }

            return summary;
        }

        private Contact buildNewContact(DevoteeInput input, String normalizedEmail, Account targetTemple) {
            return new Contact(
                RecordTypeId = getDevoteeRecordTypeId(),
                AccountId = targetTemple.ParentId != null ? targetTemple.ParentId : targetTemple.Id,
                Primary_Temple__c = targetTemple.Id,
                FirstName = String.isBlank(input.firstName) ? null : input.firstName.trim(),
                LastName = input.lastName.trim(),
                Email = normalizedEmail,
                Phone = String.isBlank(input.phone) ? null : input.phone.trim(),
                MobilePhone = String.isBlank(input.mobilePhone) ? null : input.mobilePhone.trim(),
                Gotra__c = input.gotra,
                Nakshatra__c = input.nakshatra,
                Rashi__c = input.rashi,
                Preferred_Language__c = String.isBlank(input.preferredLanguage) ? 'English' : input.preferredLanguage,
                Registration_Source__c = String.isBlank(input.registrationSource) ? 'Admin Entry' : input.registrationSource,
                Communication_Consent__c = input.communicationConsent == true,
                Email_Opt_In__c = input.communicationConsent == true && input.emailOptIn == true,
                SMS_WhatsApp_Opt_In__c = input.communicationConsent == true && input.smsWhatsAppOptIn == true,
                Consent_Captured_Date__c = input.communicationConsent == true ? System.now() : null,
                Family_Details__c = input.familyDetails
            );
        }

        private Set<String> collectPhoneCandidates(String phone, String mobilePhone) {
            Set<String> candidates = new Set<String>();
            for (String raw : new List<String>{ phone, mobilePhone }) {
                if (!String.isBlank(raw)) {
                    String norm = normalizePhone(raw);
                    if (norm != null) {
                        candidates.add(norm);
                        if (norm.startsWith('+91') && norm.length() == 13) {
                            candidates.add(norm.substring(3));
                        }
                    }
                    candidates.add(raw.trim());
                }
            }
            return candidates;
        }

        private Contact resolveConfidentContact(DevoteeInput input, String email, Set<String> phoneCandidates) {
            Id rtId = getDevoteeRecordTypeId();
            if (input.existingContactId != null) {
                List<Contact> explicitMatch = [
                    SELECT Id, FirstName, LastName, Email, Phone, MobilePhone
                    FROM Contact
                    WHERE Id = :input.existingContactId AND RecordTypeId = :rtId
                    LIMIT 1
                ];
                if (!explicitMatch.isEmpty()) {
                    return explicitMatch[0];
                }
            }
            if (!String.isBlank(email)) {
                List<Contact> emailMatches = [
                    SELECT Id, FirstName, LastName, Email, Phone, MobilePhone
                    FROM Contact
                    WHERE RecordTypeId = :rtId AND Email = :email
                    LIMIT 2
                ];
                if (emailMatches.size() == 1) {
                    return emailMatches[0];
                }
                if (emailMatches.size() > 1) {
                    throw new AuraHandledException('Ambiguous email match: multiple devotee profiles share this email. Administrator review required.');
                }
            }
            if (!phoneCandidates.isEmpty()) {
                List<Contact> phoneMatches = [
                    SELECT Id, FirstName, LastName, Email, Phone, MobilePhone
                    FROM Contact
                    WHERE RecordTypeId = :rtId
                      AND (Phone IN :phoneCandidates OR MobilePhone IN :phoneCandidates)
                    LIMIT 5
                ];
                if (phoneMatches.size() > 1) {
                    throw new AuraHandledException('Ambiguous phone match: multiple devotee profiles share this phone number. Provide a unique Email or confirm the existing devotee.');
                }
                if (phoneMatches.size() == 1) {
                    Contact candidate = phoneMatches[0];
                    Boolean nameMatches = candidate.LastName != null
                        && input.lastName != null
                        && candidate.LastName.trim().equalsIgnoreCase(input.lastName.trim());
                    if (!nameMatches) {
                        throw new AuraHandledException(
                            'Possible shared family phone with ' + candidate.FirstName + ' ' + candidate.LastName +
                            '. Provide a unique Email to register a separate devotee or select the existing profile.'
                        );
                    }
                    return candidate;
                }
            }
            return null;
        }

        private String normalizePhone(String rawPhone) {
            if (String.isBlank(rawPhone)) {
                return null;
            }
            String digits = rawPhone.replaceAll('[^0-9]', '');
            if (String.isBlank(digits)) {
                return null;
            }
            if (digits.length() == 10) {
                return '+91' + digits;
            }
            if (digits.length() == 12 && digits.startsWith('91')) {
                return '+' + digits;
            }
            return rawPhone.trim().startsWith('+') ? '+' + digits : digits;
        }
    }
}
