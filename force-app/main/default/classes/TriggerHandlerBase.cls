public abstract class TriggerHandlerBase {
    private static Set<String> activeExecutionKeys = new Set<String>();
    private static Set<String> bypassedHandlers = new Set<String>();

    public static void bypass(String handlerName) {
        if (String.isNotBlank(handlerName)) {
            bypassedHandlers.add(handlerName);
        }
    }

    public static void clearBypass(String handlerName) {
        bypassedHandlers.remove(handlerName);
    }

    public static void clearAllBypasses() {
        bypassedHandlers.clear();
    }

    @TestVisible
    private static void resetGuards() {
        activeExecutionKeys.clear();
        bypassedHandlers.clear();
    }

    protected abstract String getHandlerName();

    protected virtual void beforeInsert() {}
    protected virtual void beforeUpdate() {}
    protected virtual void afterInsert() {}
    protected virtual void afterUpdate() {}

    public void run() {
        if (!Trigger.isExecuting || !TempleTriggerConfig.areTriggersEnabled()) {
            return;
        }
        String handlerName = getHandlerName();
        if (bypassedHandlers.contains(handlerName)) {
            return;
        }
        String execKey = handlerName + ':' + String.valueOf(Trigger.operationType);
        if (activeExecutionKeys.contains(execKey)) {
            return;
        }
        activeExecutionKeys.add(execKey);
        try {
            if (Trigger.isBefore && Trigger.isInsert) {
                beforeInsert();
            } else if (Trigger.isBefore && Trigger.isUpdate) {
                beforeUpdate();
            } else if (Trigger.isAfter && Trigger.isInsert) {
                afterInsert();
            } else if (Trigger.isAfter && Trigger.isUpdate) {
                afterUpdate();
            }
        } finally {
            activeExecutionKeys.remove(execKey);
        }
    }
}
