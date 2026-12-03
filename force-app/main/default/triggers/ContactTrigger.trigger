/**
 * @description Auto-stamps Consent_Captured_Date__c when devotee communication consent is granted.
 */
trigger ContactTrigger on Contact (before insert, before update) {
    for (Contact c : Trigger.new) {
        if (c.Communication_Consent__c == true && c.Consent_Captured_Date__c == null) {
            c.Consent_Captured_Date__c = System.now();
        }
    }
}
