public interface ITempleNotifier {
    String getChannelName();
    Integer sendSingle(Id whatId, Id recipientUserId, String subject, String messageBody);
    Integer sendBatch(List<Id> whatIds, List<Id> recipientUserIds, List<String> subjects, List<String> messageBodies);
}
