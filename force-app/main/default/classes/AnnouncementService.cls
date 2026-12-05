/**
 * @description Service class for Temple Announcements and consent-respected Devotee email notifications.
 */
public with sharing class AnnouncementService {
    @AuraEnabled(cacheable=true)
    public static List<Announcement__c> getAnnouncements(Id templeId) {
        DateTime nowDt = System.now();
        if (templeId != null) {
            return [
                SELECT Id, Name, Temple__c, Temple__r.Name, Scope__c, Category__c, Target_Audience__c,
                       Publish_Date__c, Publish_Start__c, Publish_End__c, Status__c, Message_Body__c,
                       Send_Email_Notification__c, Email_Sent__c, Published_By__c, Published_By__r.Name
                FROM Announcement__c
                WHERE (Temple__c = :templeId OR Scope__c = 'Peetham-Wide')
                  AND (Publish_End__c = null OR Publish_End__c >= :nowDt)
                WITH USER_MODE
                ORDER BY CreatedDate DESC
                LIMIT 100
            ];
        }
        return [
            SELECT Id, Name, Temple__c, Temple__r.Name, Scope__c, Category__c, Target_Audience__c,
                   Publish_Date__c, Publish_Start__c, Publish_End__c, Status__c, Message_Body__c,
                   Send_Email_Notification__c, Email_Sent__c, Published_By__c, Published_By__r.Name
            FROM Announcement__c
            WHERE Publish_End__c = null OR Publish_End__c >= :nowDt
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 100
        ];
    }

    @AuraEnabled
    public static Announcement__c createAnnouncement(
        String title,
        String scope,
        Id templeId,
        String category,
        String messageBody,
        Boolean publishNow,
        Boolean sendEmailNotification
    ) {
        if (!FeatureManagement.checkPermission('TC_Manage_Events') && !FeatureManagement.checkPermission('TC_Manage_Temples')) {
            throw new AuraHandledException('You do not have permission to publish announcements.');
        }
        if (String.isBlank(title) || String.isBlank(messageBody)) {
            throw new AuraHandledException('Announcement Title and Message Body are required.');
        }

        Boolean isPublished = publishNow == true;
        Boolean sendEmail = isPublished && sendEmailNotification == true;

        Announcement__c ann = new Announcement__c(
            Name = title.trim(),
            Scope__c = String.isBlank(scope) ? 'Temple-Specific' : scope,
            Temple__c = scope == 'Peetham-Wide' ? null : templeId,
            Category__c = String.isBlank(category) ? 'General Notice' : category,
            Target_Audience__c = scope == 'Peetham-Wide' ? 'Organization-Wide' : 'Temple-Specific',
            Message_Body__c = messageBody,
            Status__c = isPublished ? 'Published' : 'Draft',
            Publish_Date__c = isPublished ? System.now() : null,
            Publish_Start__c = isPublished ? System.now() : null,
            Published_By__c = isPublished ? UserInfo.getUserId() : null,
            Send_Email_Notification__c = sendEmail,
            Email_Sent__c = sendEmail
        );

        SObjectAccessDecision dec = Security.stripInaccessible(AccessType.CREATABLE, new List<Announcement__c>{ ann });
        insert dec.getRecords();

        if (sendEmail) {
            notifyOptedInDevotees(ann);
        }
        return (Announcement__c) dec.getRecords()[0];
    }

    private static void notifyOptedInDevotees(Announcement__c ann) {
        if (!Schema.sObjectType.Contact.isAccessible()
            || !Schema.sObjectType.Contact.fields.Communication_Consent__c.isAccessible()
            || !Schema.sObjectType.Contact.fields.Email_Opt_In__c.isAccessible()) {
            return;
        }
        List<Contact> recipients;
        if (ann.Scope__c == 'Temple-Specific' && ann.Temple__c != null) {
            recipients = [
                SELECT Id, Email
                FROM Contact
                WHERE Email != null
                  AND Communication_Consent__c = true
                  AND Email_Opt_In__c = true
                  AND AccountId = :ann.Temple__c
                WITH USER_MODE
                LIMIT 10
            ];
        } else {
            recipients = [
                SELECT Id, Email
                FROM Contact
                WHERE Email != null
                  AND Communication_Consent__c = true
                  AND Email_Opt_In__c = true
                WITH USER_MODE
                LIMIT 10
            ];
        }

        if (recipients.isEmpty() || Limits.getEmailInvocations() >= Limits.getLimitEmailInvocations()) {
            return;
        }

        List<String> toAddresses = new List<String>();
        for (Contact c : recipients) {
            toAddresses.add(c.Email);
        }

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setBccAddresses(toAddresses);
        mail.setSubject('[Temple Connect] ' + ann.Name);
        mail.setPlainTextBody(ann.Message_Body__c);
        try {
            Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail }, false);
        } catch (Exception ex) {
            // Respect Developer Edition email limits without rolling back announcement save
            System.debug('Email notification skipped: ' + ex.getMessage());
        }
    }
}
