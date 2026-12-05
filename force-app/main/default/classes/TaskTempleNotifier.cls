public with sharing class TaskTempleNotifier extends BaseTempleNotifier {
    public override String getChannelName() {
        return 'Task';
    }

    protected override Integer dispatch(List<NotificationEntry> entries) {
        List<Task> tasksToInsert = new List<Task>();
        for (NotificationEntry entry : entries) {
            Task t = new Task(
                OwnerId = entry.recipientUserId,
                WhatId = entry.whatId,
                Subject = entry.subject.abbreviate(80),
                Description = entry.body,
                Priority = 'High',
                Status = 'Not Started'
            );
            tasksToInsert.add(t);
        }
        if (tasksToInsert.isEmpty()) {
            return 0;
        }
        Database.SaveResult[] results = Database.insert(tasksToInsert, false);
        Integer successCount = 0;
        for (Database.SaveResult sr : results) {
            if (sr.isSuccess()) {
                successCount++;
            }
        }
        return successCount;
    }
}
