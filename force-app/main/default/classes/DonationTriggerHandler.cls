public without sharing class DonationTriggerHandler extends TriggerHandlerBase {
    protected override String getHandlerName() {
        return 'DonationTriggerHandler';
    }

    protected override void afterInsert() {
        TempleSharingService.shareByTemple(
            (List<Donation__c>) Trigger.new,
            'Donation__Share',
            'Temple__c'
        );
    }
}
