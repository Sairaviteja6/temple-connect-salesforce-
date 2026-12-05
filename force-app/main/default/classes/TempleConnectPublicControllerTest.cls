@IsTest
private class TempleConnectPublicControllerTest {
    @IsTest
    static void testPublicDirectoryAndAggregateTotals() {
        Id peethamRt = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Peetham').getRecordTypeId();
        Id templeRt = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Temple').getRecordTypeId();

        Account peetham = new Account(
            Name = 'Public Test Peetham',
            RecordTypeId = peethamRt,
            Organization_Code__c = 'PUB-PTH',
            Organization_Type__c = 'Peetham'
        );
        insert peetham;

        Account temple = new Account(
            Name = 'Public Test Temple',
            RecordTypeId = templeRt,
            ParentId = peetham.Id,
            Temple_Code__c = 'PUB-TPL',
            Presiding_Deity__c = 'Sri Sharada',
            Operational_Status__c = 'Active',
            BillingCity = 'Sringeri',
            BillingState = 'Karnataka',
            BillingCountry = 'India'
        );
        insert temple;

        Test.startTest();
        PageReference ref = Page.TempleConnectPublic;
        Test.setCurrentPage(ref);
        TempleConnectPublicController ctrl = new TempleConnectPublicController();
        System.assertNotEquals(null, ctrl.getOrgLoginUrl());
        System.assertNotEquals(null, ctrl.getLightningAppUrl());
        System.assert(ctrl.peethamCount >= 1);
        System.assert(ctrl.templeCount >= 1);
        System.assert(ctrl.getPeethamOptions().size() >= 2);
        ctrl.selectedPeethamId = peetham.Id;
        ctrl.applyFilter();
        System.assertEquals(1, ctrl.templeCount);
        System.assertEquals('PUB-TPL', ctrl.temples[0].code);
        Test.stopTest();
    }
}
