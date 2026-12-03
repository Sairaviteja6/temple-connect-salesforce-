/**
 * @description Service class for managing Multi-Organization (Peetham, Matha, Endowment Department,
 *              Temple Trust) and Temple/Branch Account hierarchy operations.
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
        @AuraEnabled public Integer totalUniqueDevotees;
        @AuraEnabled public Integer totalActiveMemberships;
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

    /**
     * @description Lists all accessible Parent Organizations (Peethams, Mathas, Endowment Boards, Trusts).
     */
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
     * @description Lists all accessible Temple/Branch Accounts with active member counts.
     */
    @AuraEnabled(cacheable=true)
    public static List<TempleSummary> getAccessibleTemples(Id peethamId) {
        Id templeRtId = getTempleRecordTypeId();
        List<Account> temples;
        if (peethamId != null) {
            Set<Id> linkedInstitutionIds = new Set<Id>();
            for (Organization_Temple_Relationship__c rel : [
                SELECT Institution__c
                FROM Organization_Temple_Relationship__c
                WHERE Organization__c = :peethamId AND Is_Active__c = true
                WITH USER_MODE
            ]) {
                if (rel.Institution__c != null) {
                    linkedInstitutionIds.add(rel.Institution__c);
                }
            }
            temples = [
                SELECT Id, Name, Temple_Code__c, Operational_Status__c, Organization_Type__c, Institution_Type__c,
                       Relationship_Type__c, Verification_Status__c, Source_URL__c, Presiding_Deity__c,
                       Daily_Darshan_Timings__c, Primary_Email__c, Primary_Phone__c, District__c,
                       BillingCity, BillingState, ParentId, Parent.Name, Primary_Admin__c, Primary_Admin__r.Name
                FROM Account
                WHERE RecordTypeId = :templeRtId AND (ParentId = :peethamId OR Id IN :linkedInstitutionIds)
                WITH USER_MODE
                ORDER BY Name ASC
            ];
        } else {
            temples = [
                SELECT Id, Name, Temple_Code__c, Operational_Status__c, Organization_Type__c, Institution_Type__c,
                       Relationship_Type__c, Verification_Status__c, Source_URL__c, Presiding_Deity__c,
                       Daily_Darshan_Timings__c, Primary_Email__c, Primary_Phone__c, District__c,
                       BillingCity, BillingState, ParentId, Parent.Name, Primary_Admin__c, Primary_Admin__r.Name
                FROM Account
                WHERE RecordTypeId = :templeRtId
                WITH USER_MODE
                ORDER BY Name ASC
            ];
        }

        return buildTempleSummaries(temples);
    }

    /**
     * @description Returns consolidated metrics for the Executive Command Console.
     */
    @AuraEnabled(cacheable=true)
    public static PeethamDashboardData getPeethamDashboardMetrics() {
        return getOrganizationDashboardMetrics(null);
    }

    /**
     * @description Returns metrics filtered to a specific Managing Organization or all accessible organizations,
     *              accurately separating Verified Managed, Affiliated, Branch, and Unverified institutions.
     */
    @AuraEnabled(cacheable=true)
    public static PeethamDashboardData getOrganizationDashboardMetrics(Id organizationId) {
        PeethamDashboardData data = new PeethamDashboardData();
        data.peethams = getPeethams();
        data.temples = getAccessibleTemples(organizationId);
        data.totalTemples = data.temples.size();

        Integer activeCount = 0;
        Integer totalMemberships = 0;
        Set<Id> unverifiedSet = new Set<Id>();
        Set<Id> templeIdSet = new Set<Id>();
        for (TempleSummary ts : data.temples) {
            templeIdSet.add(ts.id);
            if (ts.operationalStatus == 'Active') {
                activeCount++;
            }
            if (ts.verificationStatus != 'Verified') {
                unverifiedSet.add(ts.id);
            }
            totalMemberships += (ts.activeMemberCount != null ? ts.activeMemberCount : 0);
        }
        data.activeTemples = activeCount;
        data.totalActiveMemberships = totalMemberships;

        Set<Id> managedIds = new Set<Id>();
        Set<Id> affiliatedIds = new Set<Id>();
        Set<Id> branchIds = new Set<Id>();
        Set<Id> supportedIds = new Set<Id>();

        List<Organization_Temple_Relationship__c> rels = organizationId != null
            ? [
                SELECT Institution__c, Relationship_Type__c, Verification_Status__c
                FROM Organization_Temple_Relationship__c
                WHERE Organization__c = :organizationId AND Is_Active__c = true
                WITH USER_MODE
            ]
            : [
                SELECT Institution__c, Relationship_Type__c, Verification_Status__c
                FROM Organization_Temple_Relationship__c
                WHERE Is_Active__c = true AND Institution__c IN :templeIdSet
                WITH USER_MODE
            ];

        for (Organization_Temple_Relationship__c r : rels) {
            if (r.Verification_Status__c != 'Verified') {
                unverifiedSet.add(r.Institution__c);
                continue;
            }
            if (r.Relationship_Type__c == 'Managed') {
                managedIds.add(r.Institution__c);
            } else if (r.Relationship_Type__c == 'Affiliated') {
                affiliatedIds.add(r.Institution__c);
            } else if (r.Relationship_Type__c == 'Branch / Centre') {
                branchIds.add(r.Institution__c);
            } else if (r.Relationship_Type__c == 'Supported') {
                supportedIds.add(r.Institution__c);
            }
        }

        data.managedTemplesCount = managedIds.size();
        data.affiliatedTemplesCount = affiliatedIds.size();
        data.branchCount = branchIds.size();
        data.supportedCount = supportedIds.size();
        data.unverifiedInstitutionsCount = unverifiedSet.size();

        Id devoteeRtId = DevoteeService.getDevoteeRecordTypeId();
        data.totalUniqueDevotees = [
            SELECT COUNT()
            FROM Contact
            WHERE RecordTypeId = :devoteeRtId
            WITH USER_MODE
        ];
        return data;
    }

    /**
     * @description Returns operational metrics and recent devotees for a single Temple Dashboard.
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

        Date thirtyDaysAgo = Date.today().addDays(-30);
        result.recentRegistrationsCount = [
            SELECT COUNT()
            FROM Temple_Membership__c
            WHERE Temple__c = :templeId AND Joined_Date__c >= :thirtyDaysAgo
            WITH USER_MODE
        ];

        result.recentDevotees = [
            SELECT Id, Name, Devotee_Code__c, Email, Phone, MobilePhone,
                   Preferred_Language__c, Registration_Source__c, Communication_Consent__c
            FROM Contact
            WHERE Id IN (
                SELECT Devotee__c
                FROM Temple_Membership__c
                WHERE Temple__c = :templeId AND Membership_Status__c = 'Active'
            )
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 10
        ];
        return result;
    }

    /**
     * @description Creates a new Temple or Branch Account under a specified Parent Organization.
     */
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
            'Pending Verification',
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

        String effRel = String.isBlank(relationshipType) ? 'Affiliated' : relationshipType;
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

        SObjectAccessDecision decision = Security.stripInaccessible(
            AccessType.CREATABLE,
            new List<Account>{ temple }
        );
        insert decision.getRecords();
        return (Account) decision.getRecords()[0];
    }

    /**
     * @description Creates a new Parent Organization (Peetham, Matha, Endowment Department, or Temple Trust).
     */
    @AuraEnabled
    public static Account createParentOrganization(
        String name,
        String orgCode,
        String organizationType,
        String city,
        String state,
        String publishedScaleNote,
        String sourceUrl
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Temples')) {
            throw new AuraHandledException('You do not have permission to register Parent Organizations.');
        }
        if (String.isBlank(name) || String.isBlank(orgCode)) {
            throw new AuraHandledException('Organization Name and Code are required.');
        }

        Account orgAcc = new Account(
            RecordTypeId = getPeethamRecordTypeId(),
            Name = name.trim(),
            Temple_Code__c = orgCode.trim().toUpperCase(),
            Organization_Code__c = orgCode.trim().toUpperCase(),
            Organization_Type__c = String.isBlank(organizationType) ? 'Peetham' : organizationType,
            Relationship_Type__c = 'Headquarters',
            Operational_Status__c = 'Active',
            Verification_Status__c = 'Verified',
            Verification_Date__c = Date.today(),
            Last_Verified_Date__c = Date.today(),
            Published_Scale_Note__c = publishedScaleNote,
            Source_URL__c = sourceUrl,
            BillingCity = city,
            BillingState = state,
            BillingCountry = 'India'
        );

        SObjectAccessDecision decision = Security.stripInaccessible(
            AccessType.CREATABLE,
            new List<Account>{ orgAcc }
        );
        insert decision.getRecords();
        return (Account) decision.getRecords()[0];
    }

    /**
     * @description Queries authoritative Organization_Temple_Relationship__c records.
     */
    @AuraEnabled(cacheable=true)
    public static List<Organization_Temple_Relationship__c> getOrganizationRelationships(Id organizationId, Id institutionId) {
        String q =
            'SELECT Id, Name, Organization__c, Organization__r.Name, Institution__c, Institution__r.Name, ' +
            'Relationship_Type__c, Verification_Status__c, Effective_From__c, Effective_To__c, Source_URL__c, Is_Active__c ' +
            'FROM Organization_Temple_Relationship__c WHERE Id != null';
        if (organizationId != null) {
            q += ' AND Organization__c = :organizationId';
        }
        if (institutionId != null) {
            q += ' AND Institution__c = :institutionId';
        }
        q += ' WITH USER_MODE ORDER BY Organization__r.Name ASC, Institution__r.Name ASC LIMIT 200';
        return Database.query(q);
    }

    /**
     * @description Links a Managing Organization and an Institution via Organization_Temple_Relationship__c.
     */
    @AuraEnabled
    public static Organization_Temple_Relationship__c linkOrganizationRelationship(
        Id organizationId,
        Id institutionId,
        String relationshipType,
        String verificationStatus,
        String sourceUrl
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Temples')) {
            throw new AuraHandledException('You do not have permission to link organization relationships.');
        }
        if (organizationId == null || institutionId == null || String.isBlank(relationshipType)) {
            throw new AuraHandledException('Managing Organization, Institution, and Relationship Type are required.');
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

    /**
     * @description Updates a Temple's operational status and darshan timings.
     */
    @AuraEnabled
    public static Account updateTempleDetails(
        Id templeId,
        String operationalStatus,
        String presidingDeity,
        String dailyDarshanTimings,
        Id primaryAdminId
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Temples')) {
            throw new AuraHandledException('You do not have permission to update Temple details.');
        }
        if (templeId == null) {
            throw new AuraHandledException('Temple ID is required.');
        }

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

    /**
     * @description Returns active internal Salesforce users eligible for Temple Admin assignment.
     */
    @AuraEnabled(cacheable=true)
    public static List<UserOption> getInternalUsers() {
        List<UserOption> options = new List<UserOption>();
        for (User u : [
            SELECT Id, Name, Email
            FROM User
            WHERE IsActive = true AND UserType = 'Standard'
            WITH USER_MODE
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

    private static List<TempleSummary> buildTempleSummaries(List<Account> temples) {
        Set<Id> templeIds = new Set<Id>();
        for (Account t : temples) {
            templeIds.add(t.Id);
        }

        Map<Id, Integer> countsByTemple = new Map<Id, Integer>();
        if (!templeIds.isEmpty()) {
            for (AggregateResult ar : [
                SELECT Temple__c templeId, COUNT(Id) memberCount
                FROM Temple_Membership__c
                WHERE Temple__c IN :templeIds AND Membership_Status__c = 'Active'
                WITH USER_MODE
                GROUP BY Temple__c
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
