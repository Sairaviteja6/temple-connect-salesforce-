/**
 * @description Manages temple-scoped record sharing for Accounts, Contacts, and Temple Memberships.
 *              Uses describe-guarded dynamic shares for standard objects (AccountShare, ContactShare)
 *              so deployment succeeds regardless of current OWD, and activates automatically once OWD
 *              is set to Private.
 */
public without sharing class TempleSharingService {
    /**
     * @description Grants Contact and Temple_Membership__c access to the Temple's Primary_Admin__c
     *              and matching Public Group (TC_Temple_<TempleCode>) when memberships are created/updated.
     */
    public static void shareForMemberships(List<Temple_Membership__c> memberships) {
        if (memberships == null || memberships.isEmpty()) {
            return;
        }

        Set<Id> templeIds = new Set<Id>();
        for (Temple_Membership__c tm : memberships) {
            if (tm.Temple__c != null) {
                templeIds.add(tm.Temple__c);
            }
        }
        if (templeIds.isEmpty()) {
            return;
        }

        Map<Id, Account> templesById = new Map<Id, Account>([
            SELECT Id, OwnerId, Primary_Admin__c, Temple_Code__c
            FROM Account
            WHERE Id IN :templeIds
        ]);

        Map<String, Id> groupIdsByDevName = resolveTempleGroupIds(templesById.values());
        Boolean canCreateContactShare = Schema.sObjectType.ContactShare.isCreateable()
            && Schema.sObjectType.ContactShare.fields.ContactId.isCreateable();
        Schema.SObjectType contactShareType = canCreateContactShare
            ? Schema.getGlobalDescribe().get('ContactShare')
            : null;

        List<SObject> sharesToInsert = new List<SObject>();

        for (Temple_Membership__c tm : memberships) {
            Account temple = templesById.get(tm.Temple__c);
            if (temple == null) {
                continue;
            }

            Set<Id> targetPrincipals = new Set<Id>();
            if (temple.Primary_Admin__c != null) {
                targetPrincipals.add(temple.Primary_Admin__c);
            }
            String expectedGroupName = buildGroupDeveloperName(temple.Temple_Code__c);
            if (expectedGroupName != null && groupIdsByDevName.containsKey(expectedGroupName)) {
                targetPrincipals.add(groupIdsByDevName.get(expectedGroupName));
            }

            for (Id principalId : targetPrincipals) {
                if (canCreateContactShare && contactShareType != null && tm.Devotee__c != null) {
                    SObject cs = contactShareType.newSObject();
                    cs.put('ContactId', tm.Devotee__c);
                    cs.put('UserOrGroupId', principalId);
                    cs.put('ContactAccessLevel', 'Edit');
                    cs.put('RowCause', 'Manual');
                    sharesToInsert.add(cs);
                }
                if (principalId != tm.OwnerId) {
                    sharesToInsert.add(new Temple_Membership__Share(
                        ParentId = tm.Id,
                        UserOrGroupId = principalId,
                        AccessLevel = 'Edit',
                        RowCause = Schema.Temple_Membership__Share.RowCause.Manual
                    ));
                }
            }
        }

        if (!sharesToInsert.isEmpty()) {
            Database.insert(sharesToInsert, false);
        }
    }

    /**
     * @description Ensures Primary_Admin__c receives Edit access to their assigned Temple Account
     *              when Account OWD is Private or Public Read Only.
     */
    public static void shareTemplesWithPrimaryAdmins(List<Account> temples) {
        if (temples == null || temples.isEmpty()) {
            return;
        }
        if (!Schema.sObjectType.AccountShare.isCreateable()
            || !Schema.sObjectType.AccountShare.fields.AccountId.isCreateable()) {
            return;
        }

        Schema.SObjectType accountShareType = Schema.getGlobalDescribe().get('AccountShare');
        List<SObject> accountShares = new List<SObject>();
        for (Account acc : temples) {
            if (acc.Primary_Admin__c != null && acc.Primary_Admin__c != acc.OwnerId) {
                SObject shareRec = accountShareType.newSObject();
                shareRec.put('AccountId', acc.Id);
                shareRec.put('UserOrGroupId', acc.Primary_Admin__c);
                shareRec.put('AccountAccessLevel', 'Edit');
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
     * @description Verifies the calling user is authorized to access or write to the given Temple Account.
     */
    public static void assertTempleAccess(Id templeId) {
        if (templeId == null) {
            throw new AuraHandledException('Target Temple / Institution is required.');
        }
        List<Account> accessible = FeatureManagement.checkPermission('TC_Access_Peetham_Command')
            ? [SELECT Id FROM Account WHERE Id = :templeId AND RecordType.DeveloperName = 'Temple' LIMIT 1]
            : [SELECT Id FROM Account WHERE Id = :templeId AND RecordType.DeveloperName = 'Temple' WITH USER_MODE LIMIT 1];
        if (accessible.isEmpty()) {
            throw new AuraHandledException('Access denied: You are not authorized for this Temple or Institution.');
        }
    }

    /**
     * @description Shares custom object records (e.g., Donation__c, Seva__c, Expense__c) with the
     *              assigned Primary_Admin__c and matching Public Group for their Temple__c.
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
        Set<String> groupNames = new Set<String>();
        for (Account temple : temples) {
            String devName = buildGroupDeveloperName(temple.Temple_Code__c);
            if (devName != null) {
                groupNames.add(devName);
            }
        }
        Map<String, Id> result = new Map<String, Id>();
        if (!groupNames.isEmpty()) {
            for (Group g : [
                SELECT Id, DeveloperName
                FROM Group
                WHERE Type = 'Regular' AND DeveloperName IN :groupNames
            ]) {
                result.put(g.DeveloperName, g.Id);
            }
        }
        return result;
    }

    public static String buildGroupDeveloperName(String templeCode) {
        if (String.isBlank(templeCode)) {
            return null;
        }
        String sanitized = templeCode.trim().replaceAll('[^A-Za-z0-9_]', '_');
        return 'TC_Temple_' + sanitized;
    }
}
