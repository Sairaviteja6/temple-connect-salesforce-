/**
 * @description Delegates Donation__Share creation to DonationTriggerHandler.
 */
trigger DonationTrigger on Donation__c (after insert) {
    new DonationTriggerHandler().run();
}
