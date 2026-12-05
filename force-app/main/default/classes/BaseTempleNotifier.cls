public abstract class BaseTempleNotifier implements ITempleNotifier {
    public class NotificationEntry {
        public Id whatId;
        public Id recipientUserId;
        public String subject;
        public String body;

        public NotificationEntry(Id whatId, Id recipientUserId, String subject, String body) {
            this.whatId = whatId;
            this.recipientUserId = recipientUserId;
            this.subject = subject;
            this.body = body;
        }
    }

    public abstract String getChannelName();
    protected abstract Integer dispatch(List<NotificationEntry> entries);

    public Integer sendSingle(Id whatId, Id recipientUserId, String subject, String messageBody) {
        if (recipientUserId == null || String.isBlank(subject)) {
            return 0;
        }
        return sendBatch(
            new List<Id>{ whatId },
            new List<Id>{ recipientUserId },
            new List<String>{ subject },
            new List<String>{ messageBody }
        );
    }

    public Integer sendBatch(
        List<Id> whatIds,
        List<Id> recipientUserIds,
        List<String> subjects,
        List<String> messageBodies
    ) {
        if (recipientUserIds == null || recipientUserIds.isEmpty() || subjects == null) {
            return 0;
        }
        List<NotificationEntry> entries = new List<NotificationEntry>();
        Integer count = Math.min(recipientUserIds.size(), subjects.size());
        for (Integer i = 0; i < count; i++) {
            Id recId = (whatIds != null && i < whatIds.size()) ? whatIds[i] : null;
            Id ownerId = recipientUserIds[i];
            String subj = subjects[i];
            String rawBody = (messageBodies != null && i < messageBodies.size()) ? messageBodies[i] : '';
            if (ownerId == null || String.isBlank(subj)) {
                continue;
            }
            entries.add(new NotificationEntry(recId, ownerId, subj, formatMessage(rawBody)));
        }
        if (entries.isEmpty()) {
            return 0;
        }
        return dispatch(entries);
    }

    protected virtual String formatMessage(String rawBody) {
        String safeBody = String.isBlank(rawBody) ? 'TempleConnect notification generated.' : rawBody.trim();
        return '[' + getChannelName() + '] ' + safeBody;
    }
}
