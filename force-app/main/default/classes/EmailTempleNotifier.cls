public with sharing class EmailTempleNotifier extends BaseTempleNotifier {
    public override String getChannelName() {
        return 'Email';
    }

    protected override Integer dispatch(List<NotificationEntry> entries) {
        Set<Id> userIds = new Set<Id>();
        for (NotificationEntry entry : entries) {
            if (entry.recipientUserId != null) {
                userIds.add(entry.recipientUserId);
            }
        }
        if (userIds.isEmpty()) {
            return 0;
        }
        Map<Id, User> usersById = new Map<Id, User>([
            SELECT Id, Email
            FROM User
            WHERE Id IN :userIds AND IsActive = true AND Email != null
        ]);

        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        for (NotificationEntry entry : entries) {
            User targetUser = usersById.get(entry.recipientUserId);
            if (targetUser == null || String.isBlank(targetUser.Email)) {
                continue;
            }
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setTargetObjectId(targetUser.Id);
            mail.setSaveAsActivity(false);
            mail.setSubject(entry.subject);
            mail.setPlainTextBody(entry.body);
            emails.add(mail);
        }

        if (emails.isEmpty()) {
            return 0;
        }
        try {
            Messaging.SendEmailResult[] results = Messaging.sendEmail(emails, false);
            Integer sent = 0;
            for (Messaging.SendEmailResult res : results) {
                if (res.isSuccess()) {
                    sent++;
                }
            }
            return sent;
        } catch (Exception ex) {
            return 0;
        }
    }
}
