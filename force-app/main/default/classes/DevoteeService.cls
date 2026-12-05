/**
 * @description Temple-isolated Devotee CRM service. Maintains separate Contact profiles per Temple
 *              (AccountId = TempleId) with database-enforced mobile uniqueness inside each temple
 *              via Normalized_Mobile__c and Temple_Mobile_Key__c, without creating Temple_Membership__c.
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
        @AuraEnabled public Boolean isNewMembership = false;
        @AuraEnabled public String devoteeName;
        @AuraEnabled public String templeMobileKey;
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
        @AuraEnabled public List<Temple_Membership__c> memberships = new List<Temple_Membership__c>();
        @AuraEnabled public List<Donation__c> donations = new List<Donation__c>();
        @AuraEnabled public List<Seva_Booking__c> sevaBookings = new List<Seva_Booking__c>();
        @AuraEnabled public List<Event_Registration__c> eventRegistrations = new List<Event_Registration__c>();
    }

    public class MobileLookupResult {
        @AuraEnabled public Boolean found = false;
        @AuraEnabled public Boolean foundInOtherTemple = false;
        @AuraEnabled public String registeredTempleName;
        @AuraEnabled public Contact contact;
        @AuraEnabled public List<Donation__c> donations = new List<Donation__c>();
        @AuraEnabled public List<Seva_Booking__c> sevaBookings = new List<Seva_Booking__c>();
    }

    public class NetworkDevoteeSummary {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String firstName;
        @AuraEnabled public String lastName;
        @AuraEnabled public String devoteeCode;
        @AuraEnabled public String email;
        @AuraEnabled public String phone;
        @AuraEnabled public String mobilePhone;
        @AuraEnabled public String normalizedMobile;
        @AuraEnabled public String gotra;
        @AuraEnabled public String nakshatra;
        @AuraEnabled public String rashi;
        @AuraEnabled public String preferredLanguage;
        @AuraEnabled public String registrationSource;
        @AuraEnabled public Boolean communicationConsent;
        @AuraEnabled public Id accountId;
        @AuraEnabled public String registeredTempleName;
        @AuraEnabled public Boolean isLocalTemple;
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
     * @description Normalizes Indian and general phone inputs to canonical 10-digit mobile string
     *              (e.g., +91 98765-43210 or 09876543210 -> 9876543210).
     */
    public static String normalizeMobileDigits(String rawPhone) {
        if (String.isBlank(rawPhone)) {
            return null;
        }
        String digits = rawPhone.replaceAll('[^0-9]', '');
        if (String.isBlank(digits)) {
            return null;
        }
        if (digits.length() == 12 && digits.startsWith('91')) {
            return digits.substring(2);
        }
        if (digits.length() == 11 && digits.startsWith('0')) {
            return digits.substring(1);
        }
        return digits;
    }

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
     * @description Employee search-first flow: searches for an existing Devotee within the
     *              selected Temple by normalized mobile number and returns preserved Donation/Seva history.
     */
    @AuraEnabled
    public static MobileLookupResult searchDevoteeByMobile(Id templeId, String mobileNumber) {
        if (templeId == null || String.isBlank(mobileNumber)) {
            throw new AuraHandledException('Temple and Mobile Number are required.');
        }
        verifyAccessibleTemple(templeId);

        String norm = normalizeMobileDigits(mobileNumber);
        if (String.isBlank(norm)) {
            throw new AuraHandledException('Enter a valid Mobile Number.');
        }
        Set<String> candidates = collectPhoneCandidates(mobileNumber, null);

        List<Contact> matches = [
            SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                   Normalized_Mobile__c, Temple_Mobile_Key__c, Devotee_Code__c,
                   AccountId, Account.Name, Primary_Temple__c, Primary_Temple__r.Name,
                   Gotra__c, Nakshatra__c, Rashi__c, Preferred_Language__c,
                   Communication_Consent__c, Registration_Source__c
            FROM Contact
            WHERE RecordTypeId = :getDevoteeRecordTypeId()
              AND AccountId = :templeId
              AND (Normalized_Mobile__c = :norm OR MobilePhone IN :candidates OR Phone IN :candidates)
            WITH USER_MODE
            LIMIT 1
        ];

        MobileLookupResult res = new MobileLookupResult();
        if (matches.isEmpty()) {
            if (FeatureManagement.checkPermission('TC_Manage_Devotees')) {
                Contact networkMatch = new NetworkDirectoryLookup().findBasicByMobile(
                    getDevoteeRecordTypeId(), templeId, norm, candidates
                );
                if (networkMatch != null) {
                    res.found = true;
                    res.foundInOtherTemple = true;
                    res.registeredTempleName = networkMatch.Account != null ? networkMatch.Account.Name : 'Other Peetham Temple';
                    res.contact = networkMatch;
                }
            }
            return res;
        }
        res.found = true;
        res.foundInOtherTemple = false;
        res.registeredTempleName = matches[0].Account != null ? matches[0].Account.Name : '';
        res.contact = matches[0];
        res.donations = [
            SELECT Id, Name, Temple__c, Temple__r.Name, Donation_Date__c, Amount__c, Payment_Mode__c, Donation_Purpose__c, Status__c
            FROM Donation__c
            WHERE Devotee__c = :matches[0].Id AND Temple__c = :templeId
            WITH USER_MODE
            ORDER BY Donation_Date__c DESC
            LIMIT 25
        ];
        res.sevaBookings = [
            SELECT Id, Name, Temple__c, Temple__r.Name, Seva__c, Seva__r.Name, Booking_Date__c, Slot_Time__c, Total_Amount__c, Status__c
            FROM Seva_Booking__c
            WHERE Devotee__c = :matches[0].Id AND Temple__c = :templeId
            WITH USER_MODE
            ORDER BY Booking_Date__c DESC
            LIMIT 25
        ];
        return res;
    }

    /**
     * @description Registers a temple-specific Devotee Contact (AccountId = templeId) or returns
     *              the existing Contact inside that same Temple without cross-temple sharing.
     */
    @AuraEnabled
    public static RegistrationResult registerOrLinkDevotee(DevoteeInput input) {
        if (!FeatureManagement.checkPermission('TC_Manage_Devotees')) {
            throw new AuraHandledException('You do not have permission to register or manage devotees.');
        }
        if (input == null || String.isBlank(input.lastName) || input.templeId == null) {
            throw new AuraHandledException('Devotee Last Name and Temple are required.');
        }
        String rawMobile = !String.isBlank(input.mobilePhone) ? input.mobilePhone : input.phone;
        if (String.isBlank(rawMobile)) {
            throw new AuraHandledException('Mobile Number is required for temple devotee registration.');
        }

        Account targetTemple = verifyAccessibleTemple(input.templeId);
        TempleSharingService.assertTempleAccess(targetTemple.Id);
        return upsertTempleDevotee(input, targetTemple);
    }

    /**
     * @description Bulk-safe import of devotee rows scoped to a single target Temple.
     *              Deduplicates within that Temple only using Normalized_Mobile__c.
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
        TempleSharingService.assertTempleAccess(targetTemple.Id);
        return bulkImportTempleDevotees(targetTemple, rows);
    }

    /**
     * @description Searches accessible Devotees strictly within the selected Temple (AccountId)
     *              or across temples accessible to the logged-in user via ContactShare.
     */
    @AuraEnabled(cacheable=true)
    public static List<Contact> searchDevotees(String searchTerm, Id templeId) {
        String term = String.isBlank(searchTerm) ? '%' : '%' + String.escapeSingleQuotes(searchTerm.trim()) + '%';
        String normDigits = normalizeMobileDigits(searchTerm);
        String normTerm = !String.isBlank(normDigits) ? '%' + normDigits + '%' : term;

        if (templeId != null) {
            return [
                SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                       Normalized_Mobile__c, Temple_Mobile_Key__c, Devotee_Code__c,
                       Gotra__c, Nakshatra__c, Rashi__c, Preferred_Language__c,
                       Communication_Consent__c, Email_Opt_In__c, SMS_WhatsApp_Opt_In__c,
                       Registration_Source__c, AccountId, Account.Name, Primary_Temple__c,
                       Primary_Temple__r.Name, MailingCity, MailingState
                FROM Contact
                WHERE RecordTypeId = :getDevoteeRecordTypeId()
                  AND AccountId = :templeId
                  AND (Name LIKE :term OR Email LIKE :term OR Phone LIKE :term OR MobilePhone LIKE :term
                       OR Normalized_Mobile__c LIKE :normTerm OR Devotee_Code__c LIKE :term)
                WITH USER_MODE
                ORDER BY Name ASC
                LIMIT 100
            ];
        }

        return [
            SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                   Normalized_Mobile__c, Temple_Mobile_Key__c, Devotee_Code__c,
                   Gotra__c, Nakshatra__c, Rashi__c, Preferred_Language__c,
                   Communication_Consent__c, Email_Opt_In__c, SMS_WhatsApp_Opt_In__c,
                   Registration_Source__c, AccountId, Account.Name, Primary_Temple__c,
                   Primary_Temple__r.Name, MailingCity, MailingState
            FROM Contact
            WHERE RecordTypeId = :getDevoteeRecordTypeId()
              AND (Name LIKE :term OR Email LIKE :term OR Phone LIKE :term OR MobilePhone LIKE :term
                   OR Normalized_Mobile__c LIKE :normTerm OR Devotee_Code__c LIKE :term)
            WITH USER_MODE
            ORDER BY Name ASC
            LIMIT 100
        ];
    }

    /**
     * @description Retrieves temple-scoped Devotee profile and direct Donation/Seva history.
     */
    @AuraEnabled(cacheable=true)
    public static DevoteeProfile getDevoteeProfile(Id contactId) {
        if (contactId == null) {
            throw new AuraHandledException('Devotee Contact ID is required.');
        }

        List<Contact> contacts = [
            SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                   Normalized_Mobile__c, Temple_Mobile_Key__c, Devotee_Code__c,
                   Gotra__c, Nakshatra__c, Rashi__c, Family_Details__c,
                   Preferred_Language__c, Communication_Consent__c, Email_Opt_In__c,
                   SMS_WhatsApp_Opt_In__c, Consent_Captured_Date__c, Registration_Source__c,
                   AccountId, Account.Name, Primary_Temple__c, Primary_Temple__r.Name,
                   MailingStreet, MailingCity, MailingState, MailingPostalCode
            FROM Contact
            WHERE Id = :contactId AND RecordTypeId = :getDevoteeRecordTypeId()
            WITH USER_MODE
            LIMIT 1
        ];
        if (contacts.isEmpty()) {
            throw new AuraHandledException('Devotee record not found or inaccessible.');
        }

        Contact c = contacts[0];
        DevoteeProfile profile = new DevoteeProfile();
        profile.contact = c;
        profile.donations = [
            SELECT Id, Name, Temple__r.Name, Donation_Date__c, Amount__c, Payment_Mode__c, Donation_Purpose__c, Status__c
            FROM Donation__c
            WHERE Devotee__c = :contactId AND Temple__c = :c.AccountId
            WITH USER_MODE
            ORDER BY Donation_Date__c DESC
            LIMIT 25
        ];
        profile.sevaBookings = [
            SELECT Id, Name, Temple__r.Name, Seva__r.Name, Booking_Date__c, Slot_Time__c, Total_Amount__c, Status__c
            FROM Seva_Booking__c
            WHERE Devotee__c = :contactId AND Temple__c = :c.AccountId
            WITH USER_MODE
            ORDER BY Booking_Date__c DESC
            LIMIT 25
        ];
        return profile;
    }

    private static Account verifyAccessibleTemple(Id templeId) {
        List<Account> accessibleTemples = [
            SELECT Id, ParentId, Temple_Code__c
            FROM Account
            WHERE Id = :templeId AND RecordType.DeveloperName = 'Temple'
            WITH USER_MODE
            LIMIT 1
        ];
        if (accessibleTemples.isEmpty() || String.isBlank(accessibleTemples[0].Temple_Code__c)) {
            throw new AuraHandledException('Target Temple is invalid, inaccessible, or missing a Temple Code.');
        }
        return accessibleTemples[0];
    }

    private static RegistrationResult upsertTempleDevotee(DevoteeInput input, Account targetTemple) {
        String rawMobile = !String.isBlank(input.mobilePhone) ? input.mobilePhone : input.phone;
        String normMobile = normalizeMobileDigits(rawMobile);
        if (String.isBlank(normMobile)) {
            throw new AuraHandledException('A valid numeric Mobile Number is required.');
        }
        String compositeKey = targetTemple.Temple_Code__c.trim().toUpperCase() + '-' + normMobile;
        String normalizedEmail = String.isBlank(input.email) ? null : input.email.trim().toLowerCase();
        Set<String> phoneCandidates = collectPhoneCandidates(input.phone, input.mobilePhone);

        Id rtId = getDevoteeRecordTypeId();
        List<Contact> existingInTemple = new List<Contact>();
        if (input.existingContactId != null) {
            existingInTemple = [
                SELECT Id, FirstName, LastName, Temple_Mobile_Key__c
                FROM Contact
                WHERE Id = :input.existingContactId AND AccountId = :targetTemple.Id AND RecordTypeId = :rtId
                WITH USER_MODE
                LIMIT 1
            ];
        }
        if (existingInTemple.isEmpty()) {
            existingInTemple = [
                SELECT Id, FirstName, LastName, Temple_Mobile_Key__c
                FROM Contact
                WHERE RecordTypeId = :rtId
                  AND AccountId = :targetTemple.Id
                  AND (Temple_Mobile_Key__c = :compositeKey
                       OR Normalized_Mobile__c = :normMobile
                       OR MobilePhone IN :phoneCandidates
                       OR Phone IN :phoneCandidates)
                WITH USER_MODE
                LIMIT 1
            ];
        }

        RegistrationResult res = new RegistrationResult();
        if (!existingInTemple.isEmpty()) {
            Contact existing = existingInTemple[0];
            res.contactId = existing.Id;
            res.isExistingDevotee = true;
            res.devoteeName = (String.isBlank(existing.FirstName) ? '' : existing.FirstName + ' ') + existing.LastName;
            res.templeMobileKey = existing.Temple_Mobile_Key__c != null ? existing.Temple_Mobile_Key__c : compositeKey;
            return res;
        }

        Contact newCon = buildNewContact(input, normalizedEmail, rawMobile, normMobile, compositeKey, targetTemple);
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Contact>{ newCon });
        Database.DMLOptions allowDupOpts = new Database.DMLOptions();
        allowDupOpts.DuplicateRuleHeader.allowSave = true;
        try {
            Database.SaveResult[] insRes = Database.insert(dec.getRecords(), allowDupOpts);
            if (!insRes[0].isSuccess()) {
                String msg = insRes[0].getErrors()[0].getMessage();
                if (msg != null && msg.containsIgnoreCase('DUPLICATE')) {
                    throw new AuraHandledException('A devotee with this mobile number already exists in this Temple.');
                }
                throw new AuraHandledException(msg);
            }
        } catch (DmlException ex) {
            if (ex.getMessage() != null && ex.getMessage().containsIgnoreCase('DUPLICATE')) {
                throw new AuraHandledException('A devotee with this mobile number already exists in this Temple.');
            }
            throw new AuraHandledException(ex.getDmlMessage(0));
        }

        Contact created = (Contact) dec.getRecords()[0];
        res.contactId = created.Id;
        res.isExistingDevotee = false;
        res.devoteeName = (String.isBlank(newCon.FirstName) ? '' : newCon.FirstName + ' ') + newCon.LastName;
        res.templeMobileKey = compositeKey;
        return res;
    }

    private static ImportSummary bulkImportTempleDevotees(Account targetTemple, List<DevoteeInput> rows) {
        ImportSummary summary = new ImportSummary();
        Set<String> normMobiles = new Set<String>();
        List<DevoteeInput> validRows = new List<DevoteeInput>();
        String templePrefix = targetTemple.Temple_Code__c.trim().toUpperCase();

        Integer rowIndex = 0;
        for (DevoteeInput row : rows) {
            rowIndex++;
            String rawMobile = row != null ? (!String.isBlank(row.mobilePhone) ? row.mobilePhone : row.phone) : null;
            String normMobile = normalizeMobileDigits(rawMobile);
            if (row == null || String.isBlank(row.lastName) || String.isBlank(normMobile)) {
                summary.failedRows++;
                summary.errorMessages.add('Row ' + rowIndex + ': Last Name and valid Mobile Number are required.');
                continue;
            }
            normMobiles.add(normMobile);
            validRows.add(row);
        }

        Id rtId = getDevoteeRecordTypeId();
        Map<String, Contact> byTempleMobile = new Map<String, Contact>();
        if (!normMobiles.isEmpty()) {
            for (Contact c : [
                SELECT Id, Normalized_Mobile__c
                FROM Contact
                WHERE RecordTypeId = :rtId
                  AND AccountId = :targetTemple.Id
                  AND Normalized_Mobile__c IN :normMobiles
                WITH USER_MODE
            ]) {
                byTempleMobile.put(c.Normalized_Mobile__c, c);
            }
        }

        List<Contact> toInsert = new List<Contact>();
        Set<String> pendingMobiles = new Set<String>();
        for (DevoteeInput row : validRows) {
            summary.totalProcessed++;
            String rawMobile = !String.isBlank(row.mobilePhone) ? row.mobilePhone : row.phone;
            String normMobile = normalizeMobileDigits(rawMobile);

            if (byTempleMobile.containsKey(normMobile) || pendingMobiles.contains(normMobile)) {
                summary.linkedExistingContacts++;
                continue;
            }
            pendingMobiles.add(normMobile);
            String emailKey = String.isBlank(row.email) ? null : row.email.trim().toLowerCase();
            Contact newCon = buildNewContact(
                row, emailKey, rawMobile, normMobile, templePrefix + '-' + normMobile, targetTemple
            );
            if (String.isBlank(row.registrationSource)) {
                newCon.Registration_Source__c = 'Excel Import';
            }
            toInsert.add(newCon);
        }

        if (!toInsert.isEmpty()) {
            SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, toInsert);
            Database.DMLOptions allowDupOpts = new Database.DMLOptions();
            allowDupOpts.DuplicateRuleHeader.allowSave = true;
            allowDupOpts.optAllOrNone = false;
            Database.SaveResult[] results = Database.insert(dec.getRecords(), allowDupOpts);
            for (Database.SaveResult sr : results) {
                if (sr.isSuccess()) {
                    summary.createdContacts++;
                } else {
                    summary.failedRows++;
                    summary.errorMessages.add(sr.getErrors()[0].getMessage());
                }
            }
        }
        return summary;
    }

    private static Contact buildNewContact(
        DevoteeInput input,
        String normalizedEmail,
        String rawMobile,
        String normMobile,
        String compositeKey,
        Account targetTemple
    ) {
        return new Contact(
            RecordTypeId = getDevoteeRecordTypeId(),
            AccountId = targetTemple.Id,
            Primary_Temple__c = targetTemple.Id,
            FirstName = String.isBlank(input.firstName) ? null : input.firstName.trim(),
            LastName = input.lastName.trim(),
            Email = normalizedEmail,
            Phone = String.isBlank(input.phone) ? rawMobile.trim() : input.phone.trim(),
            MobilePhone = rawMobile.trim(),
            Normalized_Mobile__c = normMobile,
            Temple_Mobile_Key__c = compositeKey,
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

    /**
     * @description Lists devotees in the employee's accessible temple(s) PLUS basic identity info
     *              (Name, Mobile, Email, Gotra/Nakshatra, Registered Temple) for devotees across
     *              other temples in the Peetham so any temple can discover a visiting devotee
     *              without ever accessing donations, receipts, or sevas of other temples.
     */
    @AuraEnabled(cacheable=true)
    public static List<NetworkDevoteeSummary> searchPeethamDevotees(String searchTerm, Id templeId) {
        if (!FeatureManagement.checkPermission('TC_Manage_Devotees')) {
            return new List<NetworkDevoteeSummary>();
        }
        Set<Id> accessibleTempleIds = new Set<Id>();
        for (Account a : [SELECT Id FROM Account WHERE RecordType.DeveloperName = 'Temple' WITH USER_MODE]) {
            accessibleTempleIds.add(a.Id);
        }
        List<Contact> rows = new NetworkDirectoryLookup().searchNetworkContacts(
            getDevoteeRecordTypeId(), searchTerm, templeId, normalizeMobileDigits(searchTerm)
        );
        List<NetworkDevoteeSummary> out = new List<NetworkDevoteeSummary>();
        for (Contact c : rows) {
            NetworkDevoteeSummary s = new NetworkDevoteeSummary();
            s.id = c.Id;
            s.name = c.Name;
            s.firstName = c.FirstName;
            s.lastName = c.LastName;
            s.devoteeCode = c.Devotee_Code__c;
            s.email = c.Email;
            s.phone = c.Phone;
            s.mobilePhone = c.MobilePhone;
            s.normalizedMobile = c.Normalized_Mobile__c;
            s.gotra = c.Gotra__c;
            s.nakshatra = c.Nakshatra__c;
            s.rashi = c.Rashi__c;
            s.preferredLanguage = c.Preferred_Language__c;
            s.registrationSource = c.Registration_Source__c;
            s.communicationConsent = c.Communication_Consent__c;
            s.accountId = c.AccountId;
            s.registeredTempleName = c.Account != null ? c.Account.Name : '';
            s.isLocalTemple = c.AccountId != null && accessibleTempleIds.contains(c.AccountId);
            out.add(s);
        }
        return out;
    }

    private without sharing class NetworkDirectoryLookup {
        public Contact findBasicByMobile(Id rtId, Id excludeTempleId, String norm, Set<String> candidates) {
            List<Contact> others = [
                SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                       Normalized_Mobile__c, Devotee_Code__c, AccountId, Account.Name,
                       Gotra__c, Nakshatra__c, Rashi__c, Preferred_Language__c,
                       Communication_Consent__c
                FROM Contact
                WHERE RecordTypeId = :rtId
                  AND AccountId != :excludeTempleId
                  AND (Normalized_Mobile__c = :norm OR MobilePhone IN :candidates OR Phone IN :candidates)
                ORDER BY CreatedDate ASC
                LIMIT 1
            ];
            return others.isEmpty() ? null : others[0];
        }

        public List<Contact> searchNetworkContacts(Id rtId, String searchTerm, Id templeId, String normDigits) {
            String term = String.isBlank(searchTerm) ? '%' : '%' + String.escapeSingleQuotes(searchTerm.trim()) + '%';
            String normTerm = !String.isBlank(normDigits) ? '%' + normDigits + '%' : term;
            if (templeId != null) {
                return [
                    SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                           Normalized_Mobile__c, Devotee_Code__c, Gotra__c, Nakshatra__c, Rashi__c,
                           Preferred_Language__c, Communication_Consent__c, Registration_Source__c,
                           AccountId, Account.Name
                    FROM Contact
                    WHERE RecordTypeId = :rtId
                      AND AccountId = :templeId
                      AND (Name LIKE :term OR Email LIKE :term OR Phone LIKE :term OR MobilePhone LIKE :term
                           OR Normalized_Mobile__c LIKE :normTerm OR Devotee_Code__c LIKE :term)
                    ORDER BY Name ASC
                    LIMIT 100
                ];
            }
            return [
                SELECT Id, Name, FirstName, LastName, Email, Phone, MobilePhone,
                       Normalized_Mobile__c, Devotee_Code__c, Gotra__c, Nakshatra__c, Rashi__c,
                       Preferred_Language__c, Communication_Consent__c, Registration_Source__c,
                       AccountId, Account.Name
                FROM Contact
                WHERE RecordTypeId = :rtId
                  AND (Name LIKE :term OR Email LIKE :term OR Phone LIKE :term OR MobilePhone LIKE :term
                       OR Normalized_Mobile__c LIKE :normTerm OR Devotee_Code__c LIKE :term)
                ORDER BY Name ASC
                LIMIT 100
            ];
        }
    }

    private static Set<String> collectPhoneCandidates(String phone, String mobilePhone) {
        Set<String> candidates = new Set<String>();
        for (String raw : new List<String>{ phone, mobilePhone }) {
            if (!String.isBlank(raw)) {
                String norm = normalizeMobileDigits(raw);
                if (!String.isBlank(norm)) {
                    candidates.add(norm);
                    if (norm.length() == 10) {
                        candidates.add('+91' + norm);
                        candidates.add('0' + norm);
                    }
                }
                candidates.add(raw.trim());
            }
        }
        return candidates;
    }
}
