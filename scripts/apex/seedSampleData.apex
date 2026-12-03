// Anonymous Apex script to seed initial Peetham and Temple hierarchy in Developer Edition
Id peethamRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Peetham').getRecordTypeId();
Id templeRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Temple').getRecordTypeId();

Account peetham = new Account(
    RecordTypeId = peethamRtId,
    Name = 'Sri Sanatana Peetham',
    Temple_Code__c = 'PEETHAM-HQ',
    Operational_Status__c = 'Active',
    Primary_Email__c = 'office@sanatanapeetham.example.org',
    BillingCity = 'Bengaluru',
    BillingState = 'Karnataka',
    BillingCountry = 'India'
);
insert peetham;

List<Account> temples = new List<Account>{
    new Account(
        RecordTypeId = templeRtId,
        ParentId = peetham.Id,
        Name = 'Sri Venkateswara Temple (Temple A)',
        Temple_Code__c = 'TPL-A',
        Presiding_Deity__c = 'Lord Venkateswara',
        Operational_Status__c = 'Active',
        Daily_Darshan_Timings__c = '06:00 AM - 12:30 PM, 04:30 PM - 08:30 PM',
        BillingCity = 'Hyderabad',
        BillingState = 'Telangana',
        BillingCountry = 'India'
    ),
    new Account(
        RecordTypeId = templeRtId,
        ParentId = peetham.Id,
        Name = 'Sri Meenakshi Devi Temple (Temple B)',
        Temple_Code__c = 'TPL-B',
        Presiding_Deity__c = 'Goddess Meenakshi',
        Operational_Status__c = 'Active',
        Daily_Darshan_Timings__c = '05:30 AM - 12:00 PM, 04:00 PM - 09:00 PM',
        BillingCity = 'Chennai',
        BillingState = 'Tamil Nadu',
        BillingCountry = 'India'
    )
};
insert temples;
System.debug('Seeded Peetham: ' + peetham.Id + ' and Temples: ' + temples);
