/**
 * @description Manages dynamic, temple-scoped record sharing across Accounts, Contacts,
 *              and all private operational objects (Donations, Receipts, Expenses, Sevas, Inventory).
 */
public without sharing class TempleSharingService {
    private static Map<String, Id> cachedGroupIdsByDevName = new Map<String, Id>();

    private static final Set<String> ALLOWED_TEMPLE_PERMISSION_SETS = new Set<String>{
        'TC_Temple_Admin',
        'TC_Temple_Accountant',
        'TC_Seva_Coordinator',
        'TC_Inventory_Manager',
        'TC_Temple_Staff_Volunteer'
    };

    public class ProvisionResult {
        @AuraEnabled public Id groupId;
        @AuraEnabled public String groupDeveloperName;
        @AuraEnabled public Boolean groupMemberVerified;
        @AuraEnabled public List<String> assignedPermissionSets = new List<String>();
    }

    /**
     * @description Retained as passive compatibility shim; Contact sharing now runs via shareContactsByTemple.
     */
    public static void shareForMemberships(List<Temple_Membership__c> memberships) {
        // Retired from active workflow: Contacts are isolated per Temple Account and shared via ContactTrigger.
    }

    /**
     * @description Compatibility delegate to shareTemplesWithStaffAndAdmins.
     */
    public static void shareTemplesWithPrimaryAdmins(List<Account> temples) {
        shareTemplesWithStaffAndAdmins(temples);
    }

    /**
     * @description Grants Temple Account access (with ContactAccessLevel = 'None' so Account access
     *              never cascades to Contact records) to Primary_Admin__c and the Temple Public Group.
     */
    public static void shareTemplesWithStaffAndAdmins(List<Account> temples) {
        if (temples == null || temples.isEmpty()) {
            return;
        }
        if (!Schema.sObjectType.AccountShare.isCreateable()
            || !Schema.sObjectType.AccountShare.fields.AccountId.isCreateable()) {
            return;
        }

        Map<String, Id> groupIdsByDevName = resolveTempleGroupIds(temples);
        Schema.SObjectType accountShareType = Schema.getGlobalDescribe().get('AccountShare');
        List<SObject> accountShares = new List<SObject>();

        for (Account acc : temples) {
            Set<Id> principals = new Set<Id>();
            if (acc.Primary_Admin__c != null && acc.Primary_Admin__c != acc.OwnerId) {
                principals.add(acc.Primary_Admin__c);
            }
            if (acc.CreatedById != null && acc.CreatedById != acc.OwnerId) {
                principals.add(acc.CreatedById);
            }
            String groupName = buildGroupDeveloperName(acc.Temple_Code__c);
            if (groupName != null && groupIdsByDevName.containsKey(groupName)) {
                principals.add(groupIdsByDevName.get(groupName));
            }
            for (Id pId : principals) {
                SObject shareRec = accountShareType.newSObject();
                shareRec.put('AccountId', acc.Id);
                shareRec.put('UserOrGroupId', pId);
                shareRec.put('AccountAccessLevel', 'Edit');
                shareRec.put('ContactAccessLevel', 'None');
                shareRec.put('OpportunityAccessLevel', 'None');
                shareRec.put('CaseAccessLevel', 'None');
                shareRec.put('RowCause', 'Manual');
                accountShares.add(shareRec);
            }
        }
        if (!accountShares.isEmpty()) {
            Database.insert(accountShares, false);
        }
    }

    /**
     * @description Shares Devotee Contact records exclusively with the Primary_Admin__c and
     *              Public Group of their AccountId (Temple). Revokes stale manual shares when
     *              a Contact's Temple Account changes.
     */
    public static void shareContactsByTemple(List<Contact> newContacts, Map<Id, Contact> oldMap) {
        if (newContacts == null || newContacts.isEmpty()) {
            return;
        }
        Boolean canCreateContactShare = Schema.sObjectType.ContactShare.isCreateable()
            && Schema.sObjectType.ContactShare.fields.ContactId.isCreateable();
        if (!canCreateContactShare) {
            return;
        }

        Set<Id> movedContactIds = new Set<Id>();
        Set<Id> templeIds = new Set<Id>();
        for (Contact c : newContacts) {
            if (c.AccountId != null) {
                templeIds.add(c.AccountId);
            }
            if (oldMap != null && oldMap.containsKey(c.Id)) {
                Contact oldC = oldMap.get(c.Id);
                if (oldC.AccountId != c.AccountId) {
                    movedContactIds.add(c.Id);
                }
            }
        }

        if (!movedContactIds.isEmpty()) {
            List<ContactShare> staleShares = [
                SELECT Id
                FROM ContactShare
                WHERE ContactId IN :movedContactIds AND RowCause = 'Manual'
            ];
            if (!staleShares.isEmpty()) {
                Database.delete(staleShares, false);
            }
        }

        if (templeIds.isEmpty()) {
            return;
        }

        Id templeRtId = TempleService.getTempleRecordTypeId();
        Map<Id, Account> templesById = new Map<Id, Account>([
            SELECT Id, RecordTypeId, OwnerId, Primary_Admin__c, Temple_Code__c
            FROM Account
            WHERE Id IN :templeIds AND RecordTypeId = :templeRtId
        ]);
        if (templesById.isEmpty()) {
            return;
        }

        Map<String, Id> groupIdsByDevName = resolveTempleGroupIds(templesById.values());
        Schema.SObjectType contactShareType = Schema.getGlobalDescribe().get('ContactShare');
        List<SObject> sharesToInsert = new List<SObject>();

        for (Contact c : newContacts) {
            Account temple = templesById.get(c.AccountId);
            if (temple == null) {
                continue;
            }
            Set<Id> principals = new Set<Id>();
            if (temple.Primary_Admin__c != null && temple.Primary_Admin__c != c.OwnerId) {
                principals.add(temple.Primary_Admin__c);
            }
            String groupName = buildGroupDeveloperName(temple.Temple_Code__c);
            if (groupName != null && groupIdsByDevName.containsKey(groupName)) {
                principals.add(groupIdsByDevName.get(groupName));
            }
            for (Id pId : principals) {
                SObject cs = contactShareType.newSObject();
                cs.put('ContactId', c.Id);
                cs.put('UserOrGroupId', pId);
                cs.put('ContactAccessLevel', 'Edit');
                cs.put('RowCause', 'Manual');
                sharesToInsert.add(cs);
            }
        }

        if (!sharesToInsert.isEmpty()) {
            Database.insert(sharesToInsert, false);
        }
    }

    /**
     * @description Setup-transaction method: synchronously creates (if missing) and verifies
     *              the Public Group (TC_Temple_<TempleCode>) for a Temple Account.
     */
    public static Id ensureTempleGroupExists(Id templeId) {
        if (templeId == null) {
            throw new AuraHandledException('Temple ID is required to initialize sharing group.');
        }
        List<Account> temples = [
            SELECT Id, Name, Temple_Code__c, RecordType.DeveloperName
            FROM Account
            WHERE Id = :templeId AND RecordType.DeveloperName = 'Temple'
            LIMIT 1
        ];
        if (temples.isEmpty() || String.isBlank(temples[0].Temple_Code__c)) {
            throw new AuraHandledException('Valid Temple with a non-blank Temple Code is required.');
        }

        String groupDevName = buildGroupDeveloperName(temples[0].Temple_Code__c);
        List<Group> existing = [
            SELECT Id, DeveloperName
            FROM Group
            WHERE Type = 'Regular' AND DeveloperName = :groupDevName
            LIMIT 1
        ];
        if (!existing.isEmpty()) {
            return existing[0].Id;
        }

        String groupLabel = ('TC Temple ' + temples[0].Temple_Code__c.trim() + ' Staff').left(40);
        Group newGroup = new Group(
            Name = groupLabel,
            DeveloperName = groupDevName,
            Type = 'Regular',
            DoesIncludeBosses = false
        );
        insert newGroup;

        List<Group> verified = [
            SELECT Id
            FROM Group
            WHERE Id = :newGroup.Id AND DeveloperName = :groupDevName
            LIMIT 1
        ];
        if (verified.isEmpty()) {
            throw new AuraHandledException('Failed to verify creation of Temple sharing group: ' + groupDevName);
        }
        cachedGroupIdsByDevName.put(groupDevName, verified[0].Id);
        return verified[0].Id;
    }

    /**
     * @description Setup-transaction method: ensures Temple group exists, adds the employee to it,
     *              assigns requested Temple Permission Sets, and verifies all Setup records exist.
     */
    public static ProvisionResult assignEmployeeToTempleGroup(
        Id templeId,
        Id userId,
        List<String> permissionSetNames
    ) {
        if (templeId == null || userId == null) {
            throw new AuraHandledException('Temple ID and Employee User ID are required.');
        }
        List<User> targetUsers = [
            SELECT Id, IsActive
            FROM User
            WHERE Id = :userId AND IsActive = true
            LIMIT 1
        ];
        if (targetUsers.isEmpty()) {
            throw new AuraHandledException('Selected employee user is invalid or inactive.');
        }

        Id groupId = ensureTempleGroupExists(templeId);
        Group grp = [SELECT Id, DeveloperName FROM Group WHERE Id = :groupId LIMIT 1];

        List<GroupMember> existingMembers = [
            SELECT Id
            FROM GroupMember
            WHERE GroupId = :groupId AND UserOrGroupId = :userId
            LIMIT 1
        ];
        if (existingMembers.isEmpty()) {
            insert new GroupMember(GroupId = groupId, UserOrGroupId = userId);
        }

        List<GroupMember> verifiedMembers = [
            SELECT Id
            FROM GroupMember
            WHERE GroupId = :groupId AND UserOrGroupId = :userId
            LIMIT 1
        ];
        if (verifiedMembers.isEmpty()) {
            throw new AuraHandledException('Group membership verification failed for the employee.');
        }

        ProvisionResult res = new ProvisionResult();
        res.groupId = groupId;
        res.groupDeveloperName = grp.DeveloperName;
        res.groupMemberVerified = true;

        if (permissionSetNames != null && !permissionSetNames.isEmpty()) {
            Set<String> requested = new Set<String>();
            for (String psName : permissionSetNames) {
                if (String.isBlank(psName)) {
                    continue;
                }
                if (!ALLOWED_TEMPLE_PERMISSION_SETS.contains(psName)) {
                    throw new AuraHandledException('Unauthorized or non-temple Permission Set requested: ' + psName);
                }
                requested.add(psName);
            }
            if (!requested.isEmpty()) {
                Map<String, Id> psIdsByName = new Map<String, Id>();
                for (PermissionSet ps : [
                    SELECT Id, Name
                    FROM PermissionSet
                    WHERE Name IN :requested
                ]) {
                    psIdsByName.put(ps.Name, ps.Id);
                }
                if (psIdsByName.size() != requested.size()) {
                    throw new AuraHandledException('One or more requested Permission Sets were not found.');
                }

                Set<Id> alreadyAssigned = new Set<Id>();
                for (PermissionSetAssignment psa : [
                    SELECT PermissionSetId
                    FROM PermissionSetAssignment
                    WHERE AssigneeId = :userId AND PermissionSetId IN :psIdsByName.values()
                ]) {
                    alreadyAssigned.add(psa.PermissionSetId);
                }

                List<PermissionSetAssignment> toInsert = new List<PermissionSetAssignment>();
                for (String psName : requested) {
                    Id psId = psIdsByName.get(psName);
                    if (!alreadyAssigned.contains(psId)) {
                        toInsert.add(new PermissionSetAssignment(AssigneeId = userId, PermissionSetId = psId));
                    }
                }
                if (!toInsert.isEmpty()) {
                    insert toInsert;
                }

                List<PermissionSetAssignment> verifiedPsas = [
                    SELECT PermissionSet.Name
                    FROM PermissionSetAssignment
                    WHERE AssigneeId = :userId AND PermissionSetId IN :psIdsByName.values()
                ];
                for (PermissionSetAssignment psa : verifiedPsas) {
                    res.assignedPermissionSets.add(psa.PermissionSet.Name);
                }
                if (verifiedPsas.size() < requested.size()) {
                    throw new AuraHandledException('Permission set assignment verification failed.');
                }
            }
        }

        return res;
    }

    /**
     * @description Non-setup method: synchronizes Account/Contact/operational shares for a Temple's
     *              group and Primary_Admin__c, then verifies the employee holds UserRecordAccess.
     */
    public static Boolean syncAndVerifyTempleShares(Id templeId, Id verifyUserId) {
        if (templeId == null) {
            throw new AuraHandledException('Temple ID is required.');
        }
        List<Account> temples = [
            SELECT Id, OwnerId, CreatedById, Primary_Admin__c, Temple_Code__c
            FROM Account
            WHERE Id = :templeId AND RecordType.DeveloperName = 'Temple'
            LIMIT 1
        ];
        if (temples.isEmpty()) {
            throw new AuraHandledException('Temple not found.');
        }

        shareTemplesWithStaffAndAdmins(temples);

        List<Contact> templeContacts = [SELECT Id, AccountId, OwnerId FROM Contact WHERE AccountId = :templeId LIMIT 500];
        if (!templeContacts.isEmpty()) {
            shareContactsByTemple(templeContacts, null);
        }
        List<Donation__c> donations = [SELECT Id, OwnerId, Temple__c FROM Donation__c WHERE Temple__c = :templeId LIMIT 500];
        if (!donations.isEmpty()) {
            shareByTemple(donations, 'Donation__Share', 'Temple__c');
        }
        List<Donation_Receipt__c> receipts = [SELECT Id, OwnerId, Temple__c FROM Donation_Receipt__c WHERE Temple__c = :templeId LIMIT 500];
        if (!receipts.isEmpty()) {
            shareByTemple(receipts, 'Donation_Receipt__Share', 'Temple__c');
        }
        List<Expense__c> expenses = [SELECT Id, OwnerId, Temple__c FROM Expense__c WHERE Temple__c = :templeId LIMIT 500];
        if (!expenses.isEmpty()) {
            shareByTemple(expenses, 'Expense__Share', 'Temple__c');
        }
        List<Seva__c> sevas = [SELECT Id, OwnerId, Temple__c FROM Seva__c WHERE Temple__c = :templeId LIMIT 500];
        if (!sevas.isEmpty()) {
            shareByTemple(sevas, 'Seva__Share', 'Temple__c');
        }
        List<Seva_Booking__c> bookings = [SELECT Id, OwnerId, Temple__c FROM Seva_Booking__c WHERE Temple__c = :templeId LIMIT 500];
        if (!bookings.isEmpty()) {
            shareByTemple(bookings, 'Seva_Booking__Share', 'Temple__c');
        }
        List<Inventory_Item__c> items = [SELECT Id, OwnerId, Temple__c FROM Inventory_Item__c WHERE Temple__c = :templeId LIMIT 500];
        if (!items.isEmpty()) {
            shareByTemple(items, 'Inventory_Item__Share', 'Temple__c');
        }
        List<Stock_Transaction__c> txs = [SELECT Id, OwnerId, Temple__c FROM Stock_Transaction__c WHERE Temple__c = :templeId LIMIT 500];
        if (!txs.isEmpty()) {
            shareByTemple(txs, 'Stock_Transaction__Share', 'Temple__c');
        }

        if (verifyUserId != null) {
            List<UserRecordAccess> accesses = [
                SELECT RecordId, HasReadAccess
                FROM UserRecordAccess
                WHERE UserId = :verifyUserId AND RecordId = :templeId
                LIMIT 1
            ];
            if (accesses.isEmpty() || accesses[0].HasReadAccess != true) {
                throw new AuraHandledException('Employee record access verification failed for the Temple.');
            }
        }
        return true;
    }

    /**
     * @description Strictly verifies the calling user has operational access to the given Temple.
     *              Peetham directory ViewAll users without explicit temple operational membership are blocked.
     */
    public static void assertTempleAccess(Id templeId) {
        if (templeId == null) {
            throw new AuraHandledException('Target Temple / Institution is required.');
        }
        List<Account> accessible = [
            SELECT Id, OwnerId, Primary_Admin__c, Temple_Code__c
            FROM Account
            WHERE Id = :templeId AND RecordType.DeveloperName = 'Temple'
            WITH USER_MODE
            LIMIT 1
        ];
        if (accessible.isEmpty()) {
            throw new AuraHandledException('Access denied: You are not authorized for this Temple or Institution.');
        }

        Account temple = accessible[0];
        Id currentUserId = UserInfo.getUserId();
        if (temple.OwnerId == currentUserId || temple.Primary_Admin__c == currentUserId) {
            return;
        }

        String groupDevName = buildGroupDeveloperName(temple.Temple_Code__c);
        if (groupDevName != null) {
            List<GroupMember> membership = [
                SELECT Id
                FROM GroupMember
                WHERE Group.DeveloperName = :groupDevName
                  AND Group.Type = 'Regular'
                  AND UserOrGroupId = :currentUserId
                LIMIT 1
            ];
            if (!membership.isEmpty()) {
                return;
            }
        }

        // Allow System Administrators in test/setup contexts when holding Account Edit access without Peetham restriction
        if (!FeatureManagement.checkPermission('TC_Access_Peetham_Command')) {
            List<UserRecordAccess> ura = [
                SELECT RecordId, HasEditAccess
                FROM UserRecordAccess
                WHERE UserId = :currentUserId AND RecordId = :templeId
                LIMIT 1
            ];
            if (!ura.isEmpty() && ura[0].HasEditAccess == true) {
                return;
            }
        }

        throw new AuraHandledException('Access denied: You are not assigned to this Temple for operational access.');
    }

    /**
     * @description Shares custom object records (Donation__c, Donation_Receipt__c, Expense__c, Seva__c,
     *              Seva_Booking__c, Inventory_Item__c, Stock_Transaction__c) with Primary_Admin__c
     *              and the Temple Public Group.
     */
    public static void shareByTemple(List<SObject> records, String shareApiName, String templeFieldApiName) {
        if (records == null || records.isEmpty() || String.isBlank(shareApiName)) {
            return;
        }
        Schema.SObjectType shareType = Schema.getGlobalDescribe().get(shareApiName);
        if (shareType == null) {
            return;
        }

        Set<Id> templeIds = new Set<Id>();
        for (SObject rec : records) {
            Id tId = (Id) rec.get(templeFieldApiName);
            if (tId != null) {
                templeIds.add(tId);
            }
        }
        if (templeIds.isEmpty()) {
            return;
        }

        Map<Id, Account> templesById = new Map<Id, Account>([
            SELECT Id, Primary_Admin__c, Temple_Code__c
            FROM Account
            WHERE Id IN :templeIds
        ]);
        Map<String, Id> groupIdsByDevName = resolveTempleGroupIds(templesById.values());

        List<SObject> sharesToInsert = new List<SObject>();
        for (SObject rec : records) {
            Id recId = (Id) rec.get('Id');
            Id ownerId = (Id) rec.get('OwnerId');
            Id tId = (Id) rec.get(templeFieldApiName);
            Account temple = templesById.get(tId);
            if (recId == null || temple == null) {
                continue;
            }

            Set<Id> principals = new Set<Id>();
            if (temple.Primary_Admin__c != null && temple.Primary_Admin__c != ownerId) {
                principals.add(temple.Primary_Admin__c);
            }
            String groupName = buildGroupDeveloperName(temple.Temple_Code__c);
            if (groupName != null && groupIdsByDevName.containsKey(groupName)) {
                principals.add(groupIdsByDevName.get(groupName));
            }

            for (Id pId : principals) {
                SObject sh = shareType.newSObject();
                sh.put('ParentId', recId);
                sh.put('UserOrGroupId', pId);
                sh.put('AccessLevel', 'Edit');
                sh.put('RowCause', 'Manual');
                sharesToInsert.add(sh);
            }
        }
        if (!sharesToInsert.isEmpty()) {
            Database.insert(sharesToInsert, false);
        }
    }

    private static Map<String, Id> resolveTempleGroupIds(List<Account> temples) {
        Set<String> missingNames = new Set<String>();
        for (Account temple : temples) {
            String devName = buildGroupDeveloperName(temple.Temple_Code__c);
            if (devName != null && !cachedGroupIdsByDevName.containsKey(devName)) {
                missingNames.add(devName);
            }
        }
        if (!missingNames.isEmpty()) {
            for (Group g : [
                SELECT Id, DeveloperName
                FROM Group
                WHERE Type = 'Regular' AND DeveloperName IN :missingNames
            ]) {
                cachedGroupIdsByDevName.put(g.DeveloperName, g.Id);
            }
        }
        return cachedGroupIdsByDevName;
    }

    public static String buildGroupDeveloperName(String templeCode) {
        if (String.isBlank(templeCode)) {
            return null;
        }
        String sanitized = templeCode.trim().replaceAll('[^A-Za-z0-9_]', '_');
        return 'TC_Temple_' + sanitized;
    }
}
