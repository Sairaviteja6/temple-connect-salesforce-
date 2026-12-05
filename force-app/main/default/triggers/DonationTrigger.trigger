/**
 * @description Shares Donations by Temple__c (Temple_Membership__c updates retired from active flow).
 */
trigger DonationTrigger on Donation__c (after insert) {
    TempleSharingService.shareByTemple(Trigger.new, 'Donation__Share', 'Temple__c');
}
