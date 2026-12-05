public with sharing class TempleTriggerConfig {
    private static final String DEFAULT_RECORD = 'Default';
    private static final Decimal DEFAULT_HIGH_VALUE_THRESHOLD = 25000;
    private static final Integer DEFAULT_LOW_STOCK_BATCH_SIZE = 200;

    @TestVisible
    private static Boolean testTriggersEnabledOverride;

    @TestVisible
    private static Decimal testHighValueThresholdOverride;

    public static Temple_Governance_Setting__mdt getSettings() {
        return Temple_Governance_Setting__mdt.getInstance(DEFAULT_RECORD);
    }

    public static Boolean areTriggersEnabled() {
        if (testTriggersEnabledOverride != null) {
            return testTriggersEnabledOverride;
        }
        Temple_Governance_Setting__mdt cfg = getSettings();
        return cfg == null ? true : cfg.Triggers_Enabled__c;
    }

    public static Decimal getHighValueDonationThreshold() {
        if (testHighValueThresholdOverride != null) {
            return testHighValueThresholdOverride;
        }
        Temple_Governance_Setting__mdt cfg = getSettings();
        if (cfg != null && cfg.High_Value_Donation_Threshold__c != null && cfg.High_Value_Donation_Threshold__c > 0) {
            return cfg.High_Value_Donation_Threshold__c;
        }
        return DEFAULT_HIGH_VALUE_THRESHOLD;
    }

    public static Integer getLowStockBatchSize() {
        Temple_Governance_Setting__mdt cfg = getSettings();
        if (cfg != null && cfg.Low_Stock_Batch_Size__c != null && cfg.Low_Stock_Batch_Size__c >= 1) {
            return Integer.valueOf(cfg.Low_Stock_Batch_Size__c);
        }
        return DEFAULT_LOW_STOCK_BATCH_SIZE;
    }
}
