Id roleId = [SELECT Id FROM UserRole WHERE DeveloperName = 'Peetham_Administrator' LIMIT 1].Id;
User u = [SELECT Id, UserRoleId FROM User WHERE Id = :UserInfo.getUserId()];
if (u.UserRoleId != roleId) {
    u.UserRoleId = roleId;
    update u;
}
System.debug('Assigned Peetham_Administrator role to current user: ' + u.Id);
