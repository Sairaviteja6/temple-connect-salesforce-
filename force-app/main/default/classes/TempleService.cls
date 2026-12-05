/**
 * @description Service class for Peetham and Temple Account hierarchy (using ParentId as primary link),
 *              synchronous Temple sharing group provisioning, and employee access verification.
 */
public with sharing class TempleService {
    private static Id peethamRecordTypeId;
    private static Id templeRecordTypeId;

    public class TempleSummary {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String templeCode;
        @AuraEnabled public String operationalStatus;
        @AuraEnabled public String organizationType;
        @AuraEnabled public String institutionType;
        @AuraEnabled public String relationshipType;
        @AuraEnabled public String verificationStatus;
        @AuraEnabled public String sourceUrl;
        @AuraEnabled public String presidingDeity;
        @AuraEnabled public String dailyDarshanTimings;
        @AuraEnabled public String primaryEmail;
        @AuraEnabled public String primaryPhone;
        @AuraEnabled public String district;
        @AuraEnabled public String city;
        @AuraEnabled public String state;
        @AuraEnabled public Id parentPeethamId;
        @AuraEnabled public String parentPeethamName;
        @AuraEnabled public Id primaryAdminId;
        @AuraEnabled public String primaryAdminName;
        @AuraEnabled public Integer activeMemberCount;
    }

    public class PeethamDashboardData {
        @AuraEnabled public List<Account> peethams;
        @AuraEnabled public List<TempleSummary> temples;
        @AuraEnabled public Integer totalTemples;
        @AuraEnabled public Integer activeTemples;
        @AuraEnabled public Integer managedTemplesCount = 0;
        @AuraEnabled public Integer affiliatedTemplesCount = 0;
        @AuraEnabled public Integer branchCount = 0;
        @AuraEnabled public Integer supportedCount = 0;
        @AuraEnabled public Integer unverifiedInstitutionsCount = 0;
        @AuraEnabled public Integer totalUniqueDevotees = 0;
        @AuraEnabled public Integer totalActiveMemberships = 0;
    }

    public class TempleDashboardData {
        @AuraEnabled public TempleSummary temple;
        @AuraEnabled public Integer activeMembers;
        @AuraEnabled public Integer recentRegistrationsCount;
        @AuraEnabled public List<Contact> recentDevotees;
    }

    public class UserOption {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String email;
    }

    public static Id getPeethamRecordTypeId() {
        if (peethamRecordTypeId == null) {
            peethamRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Peetham')
                .getRecordTypeId();
        }
        return peethamRecordTypeId;
    }

    public static Id getTempleRecordTypeId() {
        if (templeRecordTypeId == null) {
            templeRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Temple')
                .getRecordTypeId();
        }
        return templeRecordTypeId;
    }

    @AuraEnabled(cacheable=true)
    public static List<Account> getPeethams() {
        return [
            SELECT Id, Name, Temple_Code__c, Operational_Status__c, Organization_Type__c,
                   Verification_Status__c, Published_Scale_Note__c, Source_URL__c, Verification_Date__c,
                   Primary_Email__c, Primary_Phone__c, District__c, BillingCity, BillingState, BillingCountry
            FROM Account
            WHERE RecordTypeId = :getPeethamRecordTypeId()
            WITH USER_MODE
            ORDER BY Name ASC
        ];
    }

    /**
     * @description Lists accessible Temple Accounts using Account.ParentId as the primary hierarchy.
     */
    @AuraEnabled(cacheable=true)
    public static List<TempleSummary> getAccessibleTemples(Id peethamId) {
        Id templeRtId = getTempleRecordTypeId();
        List<Account> temples = peethamId != null
            ? [
                SELECT Id, Name, Temple_Code__c, Operational_Status__c, Organization_Type__c, Institution_Type__c,
                       Relationship_Type__c, Verification_Status__c, Source_URL__c, Presiding_Deity__c,
                       Daily_Darshan_Timings__c, Primary_Email__c, Primary_Phone__c, District__c,
                       BillingCity, BillingState, ParentId, Parent.Name, Primary_Admin__c, Primary_Admin__r.Name
                FROM Account
                WHERE RecordTypeId = :templeRtId AND ParentId = :peethamId
                WITH USER_MODE
                ORDER BY Name ASC
            ]
            : [
                SELECT Id, Name, Temple_Code__c, Operational_Status__c, Organization_Type__c, Institution_Type__c,
                       Relationship_Type__c, Verification_Status__c, Source_URL__c, Presiding_Deity__c,
                       Daily_Darshan_Timings__c, Primary_Email__c, Primary_Phone__c, District__c,
                       BillingCity, BillingState, ParentId, Parent.Name, Primary_Admin__c, Primary_Admin__r.Name
                FROM Account
                WHERE RecordTypeId = :templeRtId
                WITH USER_MODE
                ORDER BY Name ASC
            ];

        return buildTempleSummaries(temples);
    }

    @AuraEnabled(cacheable=true)
    public static PeethamDashboardData getPeethamDashboardMetrics() {
        return getOrganizationDashboardMetrics(null);
    }

    /**
     * @description Returns organization/temple directory counts without exposing individual Devotees or counts.
     */
    @AuraEnabled(cacheable=true)
    public static PeethamDashboardData getOrganizationDashboardMetrics(Id organizationId) {
        PeethamDashboardData data = new PeethamDashboardData();
        data.peethams = getPeethams();
        data.temples = getAccessibleTemples(organizationId);
        data.totalTemples = data.temples.size();

        Integer activeCount = 0;
        Integer unverifiedCount = 0;
        Integer managedCount = 0;
        Integer affiliatedCount = 0;
        Integer branchCount = 0;
        Integer supportedCount = 0;

        for (TempleSummary ts : data.temples) {
            if (ts.operationalStatus == 'Active') {
                activeCount++;
            }
            if (ts.verificationStatus != 'Verified') {
                unverifiedCount++;
            }
            if (ts.relationshipType == 'Managed') {
                managedCount++;
            } else if (ts.relationshipType == 'Affiliated') {
                affiliatedCount++;
            } else if (ts.relationshipType == 'Branch / Centre') {
                branchCount++;
            } else if (ts.relationshipType == 'Supported') {
                supportedCount++;
            }
        }
        data.activeTemples = activeCount;
        data.managedTemplesCount = managedCount;
        data.affiliatedTemplesCount = affiliatedCount;
        data.branchCount = branchCount;
        data.supportedCount = supportedCount;
        data.unverifiedInstitutionsCount = unverifiedCount;
        return data;
    }

    /**
     * @description Returns operational metrics and recent devotees for a single accessible Temple.
     */
    @AuraEnabled(cacheable=true)
    public static TempleDashboardData getTempleDashboardMetrics(Id templeId) {
        if (templeId == null) {
            throw new AuraHandledException('Temple ID is required.');
        }

        List<Account> temples = [
            SELECT Id, Name, Temple_Code__c, Operational_Status__c, Organization_Type__c, Institution_Type__c,
                   Relationship_Type__c, Verification_Status__c, Source_URL__c, Presiding_Deity__c,
                   Daily_Darshan_Timings__c, Primary_Email__c, Primary_Phone__c, District__c,
                   BillingCity, BillingState, ParentId, Parent.Name, Primary_Admin__c, Primary_Admin__r.Name
            FROM Account
            WHERE Id = :templeId AND RecordTypeId = :getTempleRecordTypeId()
            WITH USER_MODE
            LIMIT 1
        ];
        if (temples.isEmpty()) {
            throw new AuraHandledException('Temple not found or inaccessible.');
        }

        List<TempleSummary> summaries = buildTempleSummaries(temples);
        TempleDashboardData result = new TempleDashboardData();
        result.temple = summaries[0];
        result.activeMembers = result.temple.activeMemberCount;

        Id devoteeRtId = DevoteeService.getDevoteeRecordTypeId();
        DateTime thirtyDaysAgoDt = DateTime.newInstance(Date.today().addDays(-30), Time.newInstance(0, 0, 0, 0));
        result.recentRegistrationsCount = [
            SELECT COUNT()
            FROM Contact
            WHERE RecordTypeId = :devoteeRtId AND AccountId = :templeId AND CreatedDate >= :thirtyDaysAgoDt
            WITH USER_MODE
        ];

        result.recentDevotees = [
            SELECT Id, Name, Devotee_Code__c, Email, Phone, MobilePhone, Normalized_Mobile__c,
                   Preferred_Language__c, Registration_Source__c, Communication_Consent__c
            FROM Contact
            WHERE RecordTypeId = :devoteeRtId AND AccountId = :templeId
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 10
        ];
        return result;
    }

    @AuraEnabled
    public static Account createTemple(
        String name,
        String templeCode,
        Id parentPeethamId,
        String presidingDeity,
        String operationalStatus,
        String primaryEmail,
        String primaryPhone,
        Id primaryAdminId
    ) {
        return createTempleWithClassification(
            name,
            templeCode,
            parentPeethamId,
            presidingDeity,
            operationalStatus,
            'Temple',
            'Managed',
            'Verified',
            null,
            null,
            null,
            primaryEmail,
            primaryPhone,
            primaryAdminId
        );
    }

    @AuraEnabled
    public static Account createTempleWithClassification(
        String name,
        String templeCode,
        Id parentPeethamId,
        String presidingDeity,
        String operationalStatus,
        String organizationType,
        String relationshipType,
        String verificationStatus,
        String city,
        String state,
        String sourceUrl,
        String primaryEmail,
        String primaryPhone,
        Id primaryAdminId
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Temples')) {
            throw new AuraHandledException('You do not have permission to create or manage Temples.');
        }
        if (String.isBlank(name) || String.isBlank(templeCode) || (parentPeethamId == null && relationshipType != 'Independent')) {
            throw new AuraHandledException('Institution Name, Code, and Managing Organization (unless Independent) are required.');
        }

        String effRel = String.isBlank(relationshipType) ? 'Managed' : relationshipType;
        String effInstType = String.isBlank(organizationType) ? 'Temple' : organizationType;
        Account temple = new Account(
            RecordTypeId = getTempleRecordTypeId(),
            Name = name.trim(),
            Temple_Code__c = templeCode.trim().toUpperCase(),
            ParentId = parentPeethamId,
            Presiding_Deity__c = presidingDeity,
            Operational_Status__c = String.isBlank(operationalStatus) ? 'Active' : operationalStatus,
            Organization_Type__c = effInstType,
            Institution_Type__c = effInstType,
            Relationship_Type__c = effRel,
            Verification_Status__c = String.isBlank(verificationStatus) ? 'Pending Verification' : verificationStatus,
            Verification_Date__c = verificationStatus == 'Verified' ? Date.today() : null,
            Last_Verified_Date__c = verificationStatus == 'Verified' ? Date.today() : null,
            BillingCity = city,
            BillingState = state,
            BillingCountry = 'India',
            Source_URL__c = sourceUrl,
            Primary_Email__c = primaryEmail,
            Primary_Phone__c = primaryPhone,
            Primary_Admin__c = primaryAdminId
        );
        if (primaryAdminId != null) {
            temple.OwnerId = primaryAdminId;
        }

        SObjectAccessDecision decision = Security.stripInaccessible(
            AccessType.CREATABLE,
            new List<Account>{ temple }
        );
        insert decision.getRecords();
        return (Account) decision.getRecords()[0];
    }

    @AuraEnabled
    public static Account createParentOrganization(
        String name,
        String code,
        String organizationType,
        String verificationStatus,
        String city,
        String state,
        String publishedScaleNote,
        String sourceUrl
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Temples')) {
            throw new AuraHandledException('You do not have permission to create Parent Organizations.');
        }
        if (String.isBlank(name) || String.isBlank(code)) {
            throw new AuraHandledException('Organization Name and Code are required.');
        }
        String cleanCode = code.trim().toUpperCase();
        Account orgAcc = new Account(
            RecordTypeId = getPeethamRecordTypeId(),
            Name = name.trim(),
            Temple_Code__c = cleanCode,
            Organization_Code__c = cleanCode,
            Organization_Type__c = String.isBlank(organizationType) ? 'Peetham' : organizationType,
            Relationship_Type__c = 'Headquarters',
            Operational_Status__c = 'Active',
            Verification_Status__c = String.isBlank(verificationStatus) ? 'Pending Verification' : verificationStatus,
            Verification_Date__c = verificationStatus == 'Verified' ? Date.today() : null,
            Last_Verified_Date__c = verificationStatus == 'Verified' ? Date.today() : null,
            BillingCity = city,
            BillingState = state,
            BillingCountry = 'India',
            Published_Scale_Note__c = publishedScaleNote,
            Source_URL__c = sourceUrl
        );
        SObjectAccessDecision decision = Security.stripInaccessible(AccessType.CREATABLE, new List<Account>{ orgAcc });
        insert decision.getRecords();
        return (Account) decision.getRecords()[0];
    }

    /**
     * @description Setup-transaction step 1: synchronously ensures and verifies Public Group creation for a Temple.
     */
    @AuraEnabled
    public static Id ensureTempleSharingGroup(Id templeId) {
        assertAdministerTemple(templeId);
        return TempleSharingService.ensureTempleGroupExists(templeId);
    }

    /**
     * @description Setup-transaction step 2: authorizes caller, creates/verifies group, inserts GroupMember,
     *              assigns requested Temple Permission Sets to a single employee login, and verifies assignment.
     */
    @AuraEnabled
    public static TempleSharingService.ProvisionResult assignEmployeeToTemple(
        Id templeId,
        Id userId,
        List<String> permissionSetNames
    ) {
        assertProvisionEmployee(templeId);
        return TempleSharingService.assignEmployeeToTempleGroup(templeId, userId, permissionSetNames);
    }

    /**
     * @description Non-setup step 3: backfills shares for existing Temple records to the group and verifies access.
     */
    @AuraEnabled
    public static Boolean syncAndVerifyTempleAccess(Id templeId, Id userId) {
        assertProvisionEmployee(templeId);
        return TempleSharingService.syncAndVerifyTempleShares(templeId, userId);
    }

    private static void assertProvisionEmployee(Id templeId) {
        if (templeId == null) {
            throw new AuraHandledException('Temple ID is required.');
        }
        // Only Temple Admins (never Peetham Admins) can provision operational employees within their assigned Temple.
        if (FeatureManagement.checkPermission('TC_Manage_Devotees') && FeatureManagement.checkPermission('TC_Manage_Financials')) {
            TempleSharingService.assertTempleAccess(templeId);
            return;
        }
        throw new AuraHandledException('Only a Temple Administrator can provision employees for an assigned Temple.');
    }

    private static void assertAdministerTemple(Id templeId) {
        if (templeId == null) {
            throw new AuraHandledException('Temple ID is required.');
        }
        if (FeatureManagement.checkPermission('TC_Manage_Temples')) {
            return;
        }
        // Temple Admins can manage employees strictly for their own assigned Temple.
        if (FeatureManagement.checkPermission('TC_Manage_Devotees') && FeatureManagement.checkPermission('TC_Manage_Financials')) {
            TempleSharingService.assertTempleAccess(templeId);
            return;
        }
        throw new AuraHandledException('You do not have permission to provision employees or groups for this Temple.');
    }

    @AuraEnabled(cacheable=true)
    public static List<Organization_Temple_Relationship__c> getOrganizationRelationships(Id organizationId, Id institutionId) {
        String q =
            'SELECT Id, Name, Organization__c, Organization__r.Name, Institution__c, Institution__r.Name, ' +
            'Relationship_Type__c, Verification_Status__c, Effective_From__c, Effective_To__c, Source_URL__c, Is_Active__c ' +
            'FROM Organization_Temple_Relationship__c WHERE Is_Active__c = true';
        if (organizationId != null) {
            q += ' AND Organization__c = :organizationId';
        }
        if (institutionId != null) {
            q += ' AND Institution__c = :institutionId';
        }
        q += ' WITH USER_MODE ORDER BY Organization__r.Name ASC, Institution__r.Name ASC LIMIT 200';
        return Database.query(q);
    }

    @AuraEnabled
    public static Organization_Temple_Relationship__c linkOrganizationRelationship(
        Id organizationId,
        Id institutionId,
        String relationshipType,
        String verificationStatus,
        String sourceUrl
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Temples')) {
            throw new AuraHandledException('You do not have permission to manage Organization-Institution relationships.');
        }
        if (organizationId == null || institutionId == null || String.isBlank(relationshipType)) {
            throw new AuraHandledException('Parent Organization, Institution, and Relationship Type are required.');
        }
        Organization_Temple_Relationship__c rel = new Organization_Temple_Relationship__c(
            Organization__c = organizationId,
            Institution__c = institutionId,
            Relationship_Type__c = relationshipType,
            Verification_Status__c = String.isBlank(verificationStatus) ? 'Pending Verification' : verificationStatus,
            Effective_From__c = Date.today(),
            Source_URL__c = sourceUrl,
            Is_Active__c = true
        );
        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Organization_Temple_Relationship__c>{ rel });
        insert dec.getRecords();
        return (Organization_Temple_Relationship__c) dec.getRecords()[0];
    }

    @AuraEnabled
    public static Account updateTempleDetails(
        Id templeId,
        String operationalStatus,
        String presidingDeity,
        String dailyDarshanTimings,
        Id primaryAdminId
    ) {
        assertAdministerTemple(templeId);

        List<Account> existing = [
            SELECT Id
            FROM Account
            WHERE Id = :templeId AND RecordTypeId = :getTempleRecordTypeId()
            WITH USER_MODE
            LIMIT 1
        ];
        if (existing.isEmpty()) {
            throw new AuraHandledException('Temple not found or inaccessible.');
        }

        Account toUpdate = new Account(Id = templeId);
        if (!String.isBlank(operationalStatus)) {
            toUpdate.Operational_Status__c = operationalStatus;
        }
        if (presidingDeity != null) {
            toUpdate.Presiding_Deity__c = presidingDeity;
        }
        if (dailyDarshanTimings != null) {
            toUpdate.Daily_Darshan_Timings__c = dailyDarshanTimings;
        }
        if (primaryAdminId != null) {
            toUpdate.Primary_Admin__c = primaryAdminId;
        }

        SObjectAccessDecision decision = Security.stripInaccessible(
            AccessType.UPDATABLE,
            new List<Account>{ toUpdate }
        );
        update decision.getRecords();
        return (Account) decision.getRecords()[0];
    }

    @AuraEnabled(cacheable=true)
    public static DevoteeService.UserContext getCurrentUserContext() {
        return DevoteeService.getCurrentUserContext();
    }

    @AuraEnabled(cacheable=true)
    public static List<UserOption> getInternalUsers() {
        if (!FeatureManagement.checkPermission('TC_Manage_Temples')
            && !FeatureManagement.checkPermission('TC_Manage_Devotees')) {
            return new List<UserOption>();
        }
        return new UserDirectory().fetchActiveStandardUsers();
    }

    private without sharing class UserDirectory {
        public List<UserOption> fetchActiveStandardUsers() {
            List<UserOption> options = new List<UserOption>();
            for (User u : [
                SELECT Id, Name, Email
                FROM User
                WHERE IsActive = true AND UserType = 'Standard'
                ORDER BY Name ASC
                LIMIT 50
            ]) {
                UserOption opt = new UserOption();
                opt.id = u.Id;
                opt.name = u.Name;
                opt.email = u.Email;
                options.add(opt);
            }
            return options;
        }
    }

    private static List<TempleSummary> buildTempleSummaries(List<Account> temples) {
        Set<Id> templeIds = new Set<Id>();
        for (Account t : temples) {
            templeIds.add(t.Id);
        }

        Map<Id, Integer> countsByTemple = new Map<Id, Integer>();
        Boolean canReadContacts = Schema.sObjectType.Contact.isAccessible();
        if (!templeIds.isEmpty() && canReadContacts) {
            Id devoteeRtId = DevoteeService.getDevoteeRecordTypeId();
            for (AggregateResult ar : [
                SELECT AccountId templeId, COUNT(Id) memberCount
                FROM Contact
                WHERE RecordTypeId = :devoteeRtId AND AccountId IN :templeIds
                WITH USER_MODE
                GROUP BY AccountId
            ]) {
                countsByTemple.put((Id) ar.get('templeId'), (Integer) ar.get('memberCount'));
            }
        }

        List<TempleSummary> results = new List<TempleSummary>();
        for (Account t : temples) {
            TempleSummary summary = new TempleSummary();
            summary.id = t.Id;
            summary.name = t.Name;
            summary.templeCode = t.Temple_Code__c;
            summary.operationalStatus = t.Operational_Status__c;
            summary.organizationType = t.Organization_Type__c;
            summary.institutionType = t.Institution_Type__c;
            summary.relationshipType = t.Relationship_Type__c;
            summary.verificationStatus = t.Verification_Status__c;
            summary.sourceUrl = t.Source_URL__c;
            summary.presidingDeity = t.Presiding_Deity__c;
            summary.dailyDarshanTimings = t.Daily_Darshan_Timings__c;
            summary.primaryEmail = t.Primary_Email__c;
            summary.primaryPhone = t.Primary_Phone__c;
            summary.district = t.District__c;
            summary.city = t.BillingCity;
            summary.state = t.BillingState;
            summary.parentPeethamId = t.ParentId;
            summary.parentPeethamName = t.Parent != null ? t.Parent.Name : null;
            summary.primaryAdminId = t.Primary_Admin__c;
            summary.primaryAdminName = t.Primary_Admin__r != null ? t.Primary_Admin__r.Name : null;
            summary.activeMemberCount = countsByTemple.containsKey(t.Id) ? countsByTemple.get(t.Id) : 0;
            results.add(summary);
        }
        return results;
    }
}
