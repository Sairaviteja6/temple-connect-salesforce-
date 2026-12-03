// Resets earlier fictional dummy data and seeds verified Indian Religious Organizations,
// Endowment Departments, and verified Temples/Branches with realistic operational transactions.

// 1. Clean up existing Temple Connect records cleanly in dependency order
delete [SELECT Id FROM Stock_Transaction__c];
delete [SELECT Id FROM Inventory_Item__c];
delete [SELECT Id FROM Donation_Receipt__c];
delete [SELECT Id FROM Seva_Booking__c];
delete [SELECT Id FROM Donation__c];
delete [SELECT Id FROM Expense__c];
delete [SELECT Id FROM Seva__c];
delete [SELECT Id FROM Event_Registration__c];
delete [SELECT Id FROM Volunteer_Assignment__c];
delete [SELECT Id FROM Temple_Event__c];
delete [SELECT Id FROM Daily_Darshan_Stat__c];
delete [SELECT Id FROM Announcement__c];
delete [SELECT Id FROM Temple_Membership__c];
delete [SELECT Id FROM Contact WHERE RecordType.DeveloperName = 'Devotee'];
delete [SELECT Id FROM Account WHERE RecordType.DeveloperName = 'Temple'];
delete [SELECT Id FROM Account WHERE RecordType.DeveloperName = 'Peetham'];

Id orgRtId = TempleService.getPeethamRecordTypeId();
Id templeRtId = TempleService.getTempleRecordTypeId();
Id devoteeRtId = DevoteeService.getDevoteeRecordTypeId();
Date verifDate = Date.newInstance(2026, 12, 3);

// 2. Insert 9 Verified Parent Organizations (Peethams, Mathas, Endowment Boards)
List<Account> parentOrgs = new List<Account>{
    new Account(RecordTypeId = orgRtId, Name = 'Sringeri Sharada Peetham', Temple_Code__c = 'ORG-SRINGERI',
        Organization_Type__c = 'Peetham', Relationship_Type__c = 'Headquarters', Operational_Status__c = 'Active',
        Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Published_Scale_Note__c = '120+ reported branches (temples not separately published)',
        Source_URL__c = 'https://www.srisharadapeetham.com/branches',
        BillingCity = 'Sringeri', District__c = 'Chikkamagaluru', BillingState = 'Karnataka', BillingCountry = 'India'),
    new Account(RecordTypeId = orgRtId, Name = 'Kanchi Kamakoti Peetham', Temple_Code__c = 'ORG-KANCHI',
        Organization_Type__c = 'Peetham', Relationship_Type__c = 'Headquarters', Operational_Status__c = 'Active',
        Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Published_Scale_Note__c = '87 official directory entries (Mathas, temples, pathashalas)',
        Source_URL__c = 'https://www.kamakoti.org/kamakoti/details/branches.html',
        BillingCity = 'Kanchipuram', District__c = 'Kanchipuram', BillingState = 'Tamil Nadu', BillingCountry = 'India'),
    new Account(RecordTypeId = orgRtId, Name = 'Govardhan Math', Temple_Code__c = 'ORG-GOVARDHAN',
        Organization_Type__c = 'Peetham', Relationship_Type__c = 'Headquarters', Operational_Status__c = 'Active',
        Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Published_Scale_Note__c = 'Eastern Amnaya Peetham; consolidated temple count unverified',
        Source_URL__c = 'https://hinduendowments.odisha.gov.in/',
        BillingCity = 'Puri', District__c = 'Puri', BillingState = 'Odisha', BillingCountry = 'India'),
    new Account(RecordTypeId = orgRtId, Name = 'Sharada Peeth Dwarka', Temple_Code__c = 'ORG-DWARKA',
        Organization_Type__c = 'Peetham', Relationship_Type__c = 'Headquarters', Operational_Status__c = 'Active',
        Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Published_Scale_Note__c = 'Western Amnaya Peetham; consolidated temple count unverified',
        Source_URL__c = 'https://en.wikipedia.org/wiki/Dv%C4%81rak%C4%81_P%C4%AB%E1%B9%ADha',
        BillingCity = 'Dwarka', District__c = 'Devbhumi Dwarka', BillingState = 'Gujarat', BillingCountry = 'India'),
    new Account(RecordTypeId = orgRtId, Name = 'Jyotirmath', Temple_Code__c = 'ORG-JYOTIR',
        Organization_Type__c = 'Peetham', Relationship_Type__c = 'Headquarters', Operational_Status__c = 'Active',
        Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Published_Scale_Note__c = 'Northern Amnaya Peetham; consolidated temple count unverified',
        Source_URL__c = 'https://en.wikipedia.org/wiki/Jyotirmath',
        BillingCity = 'Joshimath', District__c = 'Chamoli', BillingState = 'Uttarakhand', BillingCountry = 'India'),
    new Account(RecordTypeId = orgRtId, Name = 'Udupi Ashta Mathas', Temple_Code__c = 'ORG-UDUPI',
        Organization_Type__c = 'Matha', Relationship_Type__c = 'Headquarters', Operational_Status__c = 'Active',
        Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Published_Scale_Note__c = '8 constituent Mathas administering Udupi Sri Krishna via Paryaya',
        Source_URL__c = 'https://www.shrikrishnamatha.org/',
        BillingCity = 'Udupi', District__c = 'Udupi', BillingState = 'Karnataka', BillingCountry = 'India'),
    new Account(RecordTypeId = orgRtId, Name = 'Sri Ahobila Math', Temple_Code__c = 'ORG-AHOBILA',
        Organization_Type__c = 'Matha', Relationship_Type__c = 'Headquarters', Operational_Status__c = 'Active',
        Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Published_Scale_Note__c = 'Multi-state Sri Vaishnava Matha managing shrines and branches',
        Source_URL__c = 'https://www.ahobilamutt.org/',
        BillingCity = 'Ahobilam', District__c = 'Alluri Sitharama Raju', BillingState = 'Andhra Pradesh', BillingCountry = 'India'),
    new Account(RecordTypeId = orgRtId, Name = 'Andhra Pradesh Endowments Department', Temple_Code__c = 'ORG-AP-ENDOW',
        Organization_Type__c = 'Endowment Department', Relationship_Type__c = 'Headquarters', Operational_Status__c = 'Active',
        Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Published_Scale_Note__c = '27,750 reported institutions (203 6A, 457 6B, 26,953 6C, 137 6D)',
        Source_URL__c = 'https://tms.ap.gov.in/',
        BillingCity = 'Vijayawada', District__c = 'NTR', BillingState = 'Andhra Pradesh', BillingCountry = 'India'),
    new Account(RecordTypeId = orgRtId, Name = 'Odisha Hindu Religious Endowment Commission', Temple_Code__c = 'ORG-OD-OHRE',
        Organization_Type__c = 'Endowment Department', Relationship_Type__c = 'Headquarters', Operational_Status__c = 'Active',
        Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Published_Scale_Note__c = '17,641 Temples, 359 Mathas, 42 Debottars (historical indexed dataset)',
        Source_URL__c = 'https://hinduendowments.odisha.gov.in/list-of-indexed-institutions-zone-wise/',
        BillingCity = 'Bhubaneswar', District__c = 'Khordha', BillingState = 'Odisha', BillingCountry = 'India')
};
insert parentOrgs;

Map<String, Id> orgIdByCode = new Map<String, Id>();
for (Account a : parentOrgs) {
    orgIdByCode.put(a.Temple_Code__c, a.Id);
}

// 3. Insert 23 Verified Real Temples & Branches
List<Account> temples = new List<Account>{
    // Sringeri Sharada Peetham
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-SRINGERI'), Name = 'Sri Sringeri Shankara Math Bengaluru',
        Temple_Code__c = 'SRN-BLR', Organization_Type__c = 'Branch / Centre', Relationship_Type__c = 'Branch / Centre',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Goddess Sharadamba', Primary_Phone__c = '+91 80 26613365', Primary_Email__c = 'ssmablr@gmail.com',
        Daily_Darshan_Timings__c = '06:30 AM - 12:30 PM, 05:00 PM - 08:30 PM',
        Source_URL__c = 'https://www.sringeri.net/', BillingCity = 'Bengaluru', District__c = 'Bengaluru Urban', BillingState = 'Karnataka', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-SRINGERI'), Name = 'Sri Sringeri Shankara Math Kalady',
        Temple_Code__c = 'SRN-KLD', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Sri Adi Shankara & Sharadamba', Primary_Phone__c = '+91 484 2462350',
        Daily_Darshan_Timings__c = '05:30 AM - 12:30 PM, 04:30 PM - 08:00 PM',
        Source_URL__c = 'https://www.sringeri.net/', BillingCity = 'Kalady', District__c = 'Ernakulam', BillingState = 'Kerala', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-SRINGERI'), Name = 'Sri Sringeri Matha New Nallakunta',
        Temple_Code__c = 'SRN-HYD', Organization_Type__c = 'Branch / Centre', Relationship_Type__c = 'Branch / Centre',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Goddess Sharadamba', Primary_Phone__c = '+91 40 27678783',
        Source_URL__c = 'https://www.sringeri.net/', BillingCity = 'Hyderabad', District__c = 'Hyderabad', BillingState = 'Telangana', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-SRINGERI'), Name = 'Sringeri Shankara Matham Srisailam',
        Temple_Code__c = 'SRN-SRS', Organization_Type__c = 'Branch / Centre', Relationship_Type__c = 'Branch / Centre',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Goddess Sharadamba',
        Source_URL__c = 'https://www.sringeri.net/', BillingCity = 'Srisailam', District__c = 'Nandyal', BillingState = 'Andhra Pradesh', BillingCountry = 'India'),

    // Kanchi Kamakoti Peetham
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-KANCHI'), Name = 'Sri Shankaralayam Chetpet Chennai',
        Temple_Code__c = 'KNC-CHN', Organization_Type__c = 'Branch / Centre', Relationship_Type__c = 'Branch / Centre',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Sri Adi Shankara & Kamakshi',
        Source_URL__c = 'https://www.kamakoti.org/kamakoti/details/branches.html', BillingCity = 'Chennai', District__c = 'Chennai', BillingState = 'Tamil Nadu', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-KANCHI'), Name = 'Adi Shankara Vimana Mandapam Prayagraj',
        Temple_Code__c = 'KNC-PRY', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Sri Kamakshi & Adi Shankara',
        Source_URL__c = 'https://www.kamakoti.org/', BillingCity = 'Prayagraj', District__c = 'Prayagraj', BillingState = 'Uttar Pradesh', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-KANCHI'), Name = 'Uttara Chidambaram Sri Nataraj Mandir',
        Temple_Code__c = 'KNC-STR', Organization_Type__c = 'Temple', Relationship_Type__c = 'Affiliated',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Nataraja',
        Source_URL__c = 'https://www.kamakoti.org/kamakoti/details/branches.html', BillingCity = 'Satara', District__c = 'Satara', BillingState = 'Maharashtra', BillingCountry = 'India'),

    // Udupi Ashta Mathas
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-UDUPI'), Name = 'Palimaru Matha Udupi',
        Temple_Code__c = 'UDP-PLM', Organization_Type__c = 'Matha', Relationship_Type__c = 'Affiliated',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Rama & Udupi Krishna',
        Source_URL__c = 'https://www.shrikrishnamatha.org/', BillingCity = 'Udupi', District__c = 'Udupi', BillingState = 'Karnataka', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-UDUPI'), Name = 'Pejawar Matha Udupi',
        Temple_Code__c = 'UDP-PJW', Organization_Type__c = 'Matha', Relationship_Type__c = 'Affiliated',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Vittala & Udupi Krishna',
        Source_URL__c = 'https://www.shrikrishnamatha.org/', BillingCity = 'Udupi', District__c = 'Udupi', BillingState = 'Karnataka', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-UDUPI'), Name = 'Adamaru Matha Udupi',
        Temple_Code__c = 'UDP-ADM', Organization_Type__c = 'Matha', Relationship_Type__c = 'Affiliated',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Sri Kaliyamardhana Krishna',
        Source_URL__c = 'https://www.shrikrishnamatha.org/', BillingCity = 'Udupi', District__c = 'Udupi', BillingState = 'Karnataka', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-UDUPI'), Name = 'Puttige Matha Udupi',
        Temple_Code__c = 'UDP-PTG', Organization_Type__c = 'Matha', Relationship_Type__c = 'Affiliated',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Vittala & Krishna',
        Source_URL__c = 'https://www.shrikrishnamatha.org/', BillingCity = 'Udupi', District__c = 'Udupi', BillingState = 'Karnataka', BillingCountry = 'India'),

    // Sri Ahobila Math
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-AHOBILA'), Name = 'Sri Prahlada Varada Narasimha Temple Ahobilam',
        Temple_Code__c = 'AHB-MAIN', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Lakshmi Narasimha',
        Source_URL__c = 'https://www.ahobilamutt.org/', BillingCity = 'Ahobilam', District__c = 'Alluri Sitharama Raju', BillingState = 'Andhra Pradesh', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-AHOBILA'), Name = 'Sri Lakshmi Narasimha Temple Chembur',
        Temple_Code__c = 'AHB-MUM', Organization_Type__c = 'Temple', Relationship_Type__c = 'Branch / Centre',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Lakshmi Narasimha',
        Source_URL__c = 'https://www.ahobilamutt.org/', BillingCity = 'Mumbai', District__c = 'Mumbai Suburban', BillingState = 'Maharashtra', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-AHOBILA'), Name = 'Sri Valvil Raman Temple Pullaboothangudi',
        Temple_Code__c = 'AHB-PLB', Organization_Type__c = 'Temple', Relationship_Type__c = 'Affiliated',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Valvil Raman',
        Source_URL__c = 'https://www.ahobilamutt.org/', BillingCity = 'Pullaboothangudi', District__c = 'Thanjavur', BillingState = 'Tamil Nadu', BillingCountry = 'India'),

    // Andhra Pradesh Endowments Department (Section 6(a) Major Temples)
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-AP-ENDOW'), Name = 'Sri Varaha Lakshmi Narasimha Swamy Temple Simhachalam',
        Temple_Code__c = 'AP-SMH', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Varaha Lakshmi Narasimha', Daily_Darshan_Timings__c = '07:00 AM - 04:00 PM, 06:00 PM - 09:00 PM',
        Source_URL__c = 'https://tms.ap.gov.in/', BillingCity = 'Simhachalam', District__c = 'Visakhapatnam', BillingState = 'Andhra Pradesh', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-AP-ENDOW'), Name = 'Sri Durga Malleswara Swamy Varla Devasthanam',
        Temple_Code__c = 'AP-KNK', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Goddess Kanaka Durga', Daily_Darshan_Timings__c = '04:00 AM - 10:00 PM',
        Source_URL__c = 'https://tms.ap.gov.in/', BillingCity = 'Vijayawada', District__c = 'NTR', BillingState = 'Andhra Pradesh', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-AP-ENDOW'), Name = 'Sri Bhramaramba Mallikarjuna Swamy Devasthanam',
        Temple_Code__c = 'AP-SRS', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Mallikarjuna & Bhramaramba', Daily_Darshan_Timings__c = '04:30 AM - 10:00 PM',
        Source_URL__c = 'https://tms.ap.gov.in/', BillingCity = 'Srisailam', District__c = 'Nandyal', BillingState = 'Andhra Pradesh', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-AP-ENDOW'), Name = 'Sri Veera Venkata Satyanarayana Swamy Devasthanam',
        Temple_Code__c = 'AP-ANV', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Satyanarayana Swamy', Daily_Darshan_Timings__c = '05:00 AM - 09:00 PM',
        Source_URL__c = 'https://tms.ap.gov.in/', BillingCity = 'Annavaram', District__c = 'Kakinada', BillingState = 'Andhra Pradesh', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-AP-ENDOW'), Name = 'Sri Kalahasteeswara Swamy Devasthanam',
        Temple_Code__c = 'AP-KLH', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Sri Kalahasteeswara', Daily_Darshan_Timings__c = '05:30 AM - 09:00 PM',
        Source_URL__c = 'https://tms.ap.gov.in/', BillingCity = 'Srikalahasti', District__c = 'Tirupati', BillingState = 'Andhra Pradesh', BillingCountry = 'India'),

    // Odisha Hindu Religious Endowment Commission
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-OD-OHRE'), Name = 'Sri Lingaraj Temple Bhubaneswar',
        Temple_Code__c = 'OD-LNG', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Lord Harihara (Lingaraj)',
        Source_URL__c = 'https://hinduendowments.odisha.gov.in/', BillingCity = 'Bhubaneswar', District__c = 'Khordha', BillingState = 'Odisha', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-OD-OHRE'), Name = 'Maa Biraja Temple Jajpur',
        Temple_Code__c = 'OD-BRJ', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Goddess Biraja',
        Source_URL__c = 'https://hinduendowments.odisha.gov.in/', BillingCity = 'Jajpur', District__c = 'Jajpur', BillingState = 'Odisha', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-OD-OHRE'), Name = 'Maa Tara Tarini Temple Ganjam',
        Temple_Code__c = 'OD-TRT', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Goddess Tara & Tarini',
        Source_URL__c = 'https://hinduendowments.odisha.gov.in/', BillingCity = 'Purushottampur', District__c = 'Ganjam', BillingState = 'Odisha', BillingCountry = 'India'),
    new Account(RecordTypeId = templeRtId, ParentId = orgIdByCode.get('ORG-OD-OHRE'), Name = 'Maa Samaleswari Temple Sambalpur',
        Temple_Code__c = 'OD-SML', Organization_Type__c = 'Temple', Relationship_Type__c = 'Managed',
        Operational_Status__c = 'Active', Verification_Status__c = 'Verified', Verification_Date__c = verifDate,
        Presiding_Deity__c = 'Goddess Samaleswari',
        Source_URL__c = 'https://hinduendowments.odisha.gov.in/', BillingCity = 'Sambalpur', District__c = 'Sambalpur', BillingState = 'Odisha', BillingCountry = 'India')
};
insert temples;

Map<String, Account> templeByCode = new Map<String, Account>();
for (Account t : temples) {
    templeByCode.put(t.Temple_Code__c, t);
}

// 4. Bulk Seed Centralized Devotees & Multi-Temple Memberships
List<Contact> devotees = new List<Contact>{
    new Contact(RecordTypeId = devoteeRtId, AccountId = orgIdByCode.get('ORG-SRINGERI'), Primary_Temple__c = templeByCode.get('SRN-BLR').Id,
        FirstName = 'Ananya', LastName = 'Rao', Email = 'ananya.rao@example.com', Phone = '+919845012345',
        Gotra__c = 'Kashyapa', Nakshatra__c = 'Ashwini', Rashi__c = 'Mesha', Preferred_Language__c = 'Kannada',
        Registration_Source__c = 'QR Code', Communication_Consent__c = true, Email_Opt_In__c = true),
    new Contact(RecordTypeId = devoteeRtId, AccountId = orgIdByCode.get('ORG-AP-ENDOW'), Primary_Temple__c = templeByCode.get('AP-KNK').Id,
        FirstName = 'Venkata', LastName = 'Narayana', Email = 'venkata.narayana@example.com', Phone = '+919948011223',
        Gotra__c = 'Bharadwaja', Nakshatra__c = 'Rohini', Rashi__c = 'Vrishabha', Preferred_Language__c = 'Telugu',
        Registration_Source__c = 'Admin Entry', Communication_Consent__c = true, Email_Opt_In__c = true),
    new Contact(RecordTypeId = devoteeRtId, AccountId = orgIdByCode.get('ORG-KANCHI'), Primary_Temple__c = templeByCode.get('KNC-CHN').Id,
        FirstName = 'Meenakshi', LastName = 'Sundaram', Email = 'meenakshi.s@example.com', Phone = '+919840098765',
        Gotra__c = 'Kaundinya', Nakshatra__c = 'Shravana', Rashi__c = 'Makara', Preferred_Language__c = 'Tamil',
        Registration_Source__c = 'Devotee Portal', Communication_Consent__c = true, Email_Opt_In__c = true),
    new Contact(RecordTypeId = devoteeRtId, AccountId = orgIdByCode.get('ORG-OD-OHRE'), Primary_Temple__c = templeByCode.get('OD-LNG').Id,
        FirstName = 'Subhashree', LastName = 'Mohanty', Email = 'subhashree.m@example.com', Phone = '+919437012345',
        Gotra__c = 'Atreya', Nakshatra__c = 'Pushya', Rashi__c = 'Karka', Preferred_Language__c = 'English',
        Registration_Source__c = 'Walk-In', Communication_Consent__c = true, Email_Opt_In__c = true)
};
insert devotees;

List<Temple_Membership__c> memberships = new List<Temple_Membership__c>{
    // Ananya linked to Sringeri Bengaluru + Sringeri Kalady + AP Srisailam
    new Temple_Membership__c(Devotee__c = devotees[0].Id, Temple__c = templeByCode.get('SRN-BLR').Id, Membership_Status__c = 'Active', Communication_Consent__c = true),
    new Temple_Membership__c(Devotee__c = devotees[0].Id, Temple__c = templeByCode.get('SRN-KLD').Id, Membership_Status__c = 'Active', Communication_Consent__c = true),
    new Temple_Membership__c(Devotee__c = devotees[0].Id, Temple__c = templeByCode.get('AP-SRS').Id, Membership_Status__c = 'Active', Communication_Consent__c = true),
    // Venkata linked to Vijayawada Kanaka Durga + Simhachalam + Srisailam
    new Temple_Membership__c(Devotee__c = devotees[1].Id, Temple__c = templeByCode.get('AP-KNK').Id, Membership_Status__c = 'Active', Communication_Consent__c = true),
    new Temple_Membership__c(Devotee__c = devotees[1].Id, Temple__c = templeByCode.get('AP-SMH').Id, Membership_Status__c = 'Active', Communication_Consent__c = true),
    // Meenakshi linked to Kanchi Chennai + Ahobila Mumbai
    new Temple_Membership__c(Devotee__c = devotees[2].Id, Temple__c = templeByCode.get('KNC-CHN').Id, Membership_Status__c = 'Active', Communication_Consent__c = true),
    new Temple_Membership__c(Devotee__c = devotees[2].Id, Temple__c = templeByCode.get('AHB-MUM').Id, Membership_Status__c = 'Active', Communication_Consent__c = true),
    // Subhashree linked to Lingaraj Bhubaneswar + Maa Biraja
    new Temple_Membership__c(Devotee__c = devotees[3].Id, Temple__c = templeByCode.get('OD-LNG').Id, Membership_Status__c = 'Active', Communication_Consent__c = true),
    new Temple_Membership__c(Devotee__c = devotees[3].Id, Temple__c = templeByCode.get('OD-BRJ').Id, Membership_Status__c = 'Active', Communication_Consent__c = true)
};
insert memberships;

// 5. Bulk Seed Sample Donations, Receipts, Expenses
List<Donation__c> donations = new List<Donation__c>{
    new Donation__c(Temple__c = templeByCode.get('SRN-BLR').Id, Devotee__c = devotees[0].Id, Amount__c = 5116, Payment_Mode__c = 'UPI', Reference_Number__c = 'UPI-SRN-101', Donation_Purpose__c = 'Vedic Education', Donation_Date__c = System.now(), Status__c = 'Verified', Receipt_Generated__c = true),
    new Donation__c(Temple__c = templeByCode.get('AP-KNK').Id, Devotee__c = devotees[1].Id, Amount__c = 11116, Payment_Mode__c = 'Bank Transfer', Reference_Number__c = 'NEFT-AP-202', Donation_Purpose__c = 'Annadanam', Donation_Date__c = System.now(), Status__c = 'Verified', Receipt_Generated__c = true),
    new Donation__c(Temple__c = templeByCode.get('AP-SRS').Id, Is_Anonymous__c = true, Amount__c = 45000, Payment_Mode__c = 'Cash', Donation_Purpose__c = 'General Hundi', Donation_Date__c = System.now(), Status__c = 'Verified', Receipt_Generated__c = true),
    new Donation__c(Temple__c = templeByCode.get('KNC-CHN').Id, Devotee__c = devotees[2].Id, Amount__c = 2500, Payment_Mode__c = 'UPI', Reference_Number__c = 'UPI-KNC-303', Donation_Purpose__c = 'Festival', Donation_Date__c = System.now(), Status__c = 'Recorded', Receipt_Generated__c = true),
    new Donation__c(Temple__c = templeByCode.get('OD-LNG').Id, Devotee__c = devotees[3].Id, Amount__c = 7500, Payment_Mode__c = 'Online', Reference_Number__c = 'ONL-OD-404', Donation_Purpose__c = 'Temple Construction', Donation_Date__c = System.now(), Status__c = 'Recorded', Receipt_Generated__c = true)
};
insert donations;

List<Donation_Receipt__c> receipts = new List<Donation_Receipt__c>{
    new Donation_Receipt__c(Receipt_Number__c = 'TC-2026-000101', Donation__c = donations[0].Id, Temple__c = donations[0].Temple__c, Devotee__c = devotees[0].Id, Receipt_Date__c = Date.today(), Amount__c = 5116, Issued_By__c = UserInfo.getUserId(), Status__c = 'Issued'),
    new Donation_Receipt__c(Receipt_Number__c = 'TC-2026-000102', Donation__c = donations[1].Id, Temple__c = donations[1].Temple__c, Devotee__c = devotees[1].Id, Receipt_Date__c = Date.today(), Amount__c = 11116, Issued_By__c = UserInfo.getUserId(), Status__c = 'Issued'),
    new Donation_Receipt__c(Receipt_Number__c = 'TC-2026-000103', Donation__c = donations[2].Id, Temple__c = donations[2].Temple__c, Receipt_Date__c = Date.today(), Amount__c = 45000, Issued_By__c = UserInfo.getUserId(), Status__c = 'Issued'),
    new Donation_Receipt__c(Receipt_Number__c = 'TC-2026-000104', Donation__c = donations[3].Id, Temple__c = donations[3].Temple__c, Devotee__c = devotees[2].Id, Receipt_Date__c = Date.today(), Amount__c = 2500, Issued_By__c = UserInfo.getUserId(), Status__c = 'Issued'),
    new Donation_Receipt__c(Receipt_Number__c = 'TC-2026-000105', Donation__c = donations[4].Id, Temple__c = donations[4].Temple__c, Devotee__c = devotees[3].Id, Receipt_Date__c = Date.today(), Amount__c = 7500, Issued_By__c = UserInfo.getUserId(), Status__c = 'Issued')
};
insert receipts;

List<Expense__c> expenses = new List<Expense__c>{
    new Expense__c(Temple__c = templeByCode.get('SRN-BLR').Id, Expense_Category__c = 'Pooja Samagri', Expense_Date__c = Date.today(), Amount__c = 3400, Payment_Mode__c = 'Cash', Vendor_Name__c = 'Basavanagudi Samagri Bhandar', Approval_Status__c = 'Paid', Approved_By__c = UserInfo.getUserId()),
    new Expense__c(Temple__c = templeByCode.get('AP-KNK').Id, Expense_Category__c = 'Annadanam / Prasadam', Expense_Date__c = Date.today(), Amount__c = 12800, Payment_Mode__c = 'Bank Transfer', Vendor_Name__c = 'Krishna Delta Rice Mills', Approval_Status__c = 'Paid', Approved_By__c = UserInfo.getUserId()),
    new Expense__c(Temple__c = templeByCode.get('OD-LNG').Id, Expense_Category__c = 'Maintenance', Expense_Date__c = Date.today(), Amount__c = 5200, Payment_Mode__c = 'Bank Transfer', Vendor_Name__c = 'Kalinga Heritage Services', Approval_Status__c = 'Approved', Approved_By__c = UserInfo.getUserId())
};
insert expenses;

// 6. Bulk Seed Sevas, Bookings, Events, Inventory, Darshan Stats & Announcements
List<Seva__c> sevas = new List<Seva__c>{
    new Seva__c(Temple__c = templeByCode.get('SRN-BLR').Id, Name = 'Sri Sharadamba Sahasranama Archana', Category__c = 'Archana', Fee__c = 501, Default_Daily_Slots__c = 50, Is_Active__c = true),
    new Seva__c(Temple__c = templeByCode.get('AP-KNK').Id, Name = 'Khadgamala Archana', Category__c = 'Archana', Fee__c = 1116, Default_Daily_Slots__c = 40, Is_Active__c = true),
    new Seva__c(Temple__c = templeByCode.get('AP-SRS').Id, Name = 'Rudrabhishekam', Category__c = 'Abhishekam', Fee__c = 1500, Default_Daily_Slots__c = 30, Is_Active__c = true),
    new Seva__c(Temple__c = templeByCode.get('AHB-MUM').Id, Name = 'Swathi Narasimha Homam', Category__c = 'Homam', Fee__c = 2100, Default_Daily_Slots__c = 25, Is_Active__c = true)
};
insert sevas;

List<Seva_Booking__c> bookings = new List<Seva_Booking__c>{
    new Seva_Booking__c(Temple__c = sevas[0].Temple__c, Seva__c = sevas[0].Id, Devotee__c = devotees[0].Id, Booking_Date__c = Date.today().addDays(2), Slot_Time__c = 'Morning', Quantity__c = 1, Total_Amount__c = 501, Status__c = 'Confirmed'),
    new Seva_Booking__c(Temple__c = sevas[1].Temple__c, Seva__c = sevas[1].Id, Devotee__c = devotees[1].Id, Booking_Date__c = Date.today().addDays(3), Slot_Time__c = 'Morning', Quantity__c = 2, Total_Amount__c = 2232, Status__c = 'Confirmed'),
    new Seva_Booking__c(Temple__c = sevas[3].Temple__c, Seva__c = sevas[3].Id, Devotee__c = devotees[2].Id, Booking_Date__c = Date.today().addDays(5), Slot_Time__c = 'Evening', Quantity__c = 1, Total_Amount__c = 2100, Status__c = 'Confirmed')
};
insert bookings;

List<Temple_Event__c> events = new List<Temple_Event__c>{
    new Temple_Event__c(Temple__c = templeByCode.get('AP-KNK').Id, Name = 'Dasara Navaratri Mahotsavam', Event_Type__c = 'Festival',
        Start_DateTime__c = System.now().addDays(10), End_DateTime__c = System.now().addDays(10).addHours(8),
        Venue__c = 'Indrakeeladri Hill Sanctum', Max_Capacity__c = 1000, Status__c = 'Published'),
    new Temple_Event__c(Temple__c = templeByCode.get('SRN-KLD').Id, Name = 'Shankara Jayanti Mahotsavam', Event_Type__c = 'Festival',
        Start_DateTime__c = System.now().addDays(15), End_DateTime__c = System.now().addDays(15).addHours(6),
        Venue__c = 'Kalady Birthplace Shrine', Max_Capacity__c = 500, Status__c = 'Published')
};
insert events;

insert new List<Event_Registration__c>{
    new Event_Registration__c(Temple_Event__c = events[0].Id, Temple__c = events[0].Temple__c, Devotee__c = devotees[1].Id, Attendee_Count__c = 3, Registration_Status__c = 'Confirmed'),
    new Event_Registration__c(Temple_Event__c = events[1].Id, Temple__c = events[1].Temple__c, Devotee__c = devotees[0].Id, Attendee_Count__c = 2, Registration_Status__c = 'Confirmed')
};

insert new List<Volunteer_Assignment__c>{
    new Volunteer_Assignment__c(Temple__c = events[0].Temple__c, Temple_Event__c = events[0].Id, Volunteer_User__c = UserInfo.getUserId(), Volunteer_Contact__c = devotees[1].Id, Role_Responsibility__c = 'Queue & Annadanam Coordination', Status__c = 'Assigned')
};

List<Inventory_Item__c> items = new List<Inventory_Item__c>{
    new Inventory_Item__c(Temple__c = templeByCode.get('SRN-BLR').Id, Name = 'Pure Cow Ghee', Item_Code__c = 'SRN-GHEE-01', Category__c = 'Oil & Ghee', Unit_Of_Measure__c = 'Litre', Opening_Stock__c = 50, Current_Stock__c = 50, Minimum_Stock_Level__c = 15, Is_Active__c = true),
    new Inventory_Item__c(Temple__c = templeByCode.get('AP-KNK').Id, Name = 'Pachai Karpooram', Item_Code__c = 'AP-CAMP-01', Category__c = 'Pooja Samagri', Unit_Of_Measure__c = 'Kg', Opening_Stock__c = 10, Current_Stock__c = 3, Minimum_Stock_Level__c = 5, Is_Active__c = true),
    new Inventory_Item__c(Temple__c = templeByCode.get('OD-LNG').Id, Name = 'Sesame Oil (Deepam)', Item_Code__c = 'OD-OIL-01', Category__c = 'Oil & Ghee', Unit_Of_Measure__c = 'Litre', Opening_Stock__c = 80, Current_Stock__c = 80, Minimum_Stock_Level__c = 20, Is_Active__c = true)
};
insert items;

insert new List<Daily_Darshan_Stat__c>{
    new Daily_Darshan_Stat__c(Temple__c = templeByCode.get('AP-KNK').Id, Stat_Date__c = Date.today(), Visitor_Count__c = 4200, Darshan_Slot__c = 'Full Day', Notes__c = 'Weekday pilgrim footfall'),
    new Daily_Darshan_Stat__c(Temple__c = templeByCode.get('SRN-BLR').Id, Stat_Date__c = Date.today(), Visitor_Count__c = 850, Darshan_Slot__c = 'Full Day', Notes__c = 'Evening aarti attendance')
};

insert new List<Announcement__c>{
    new Announcement__c(Name = 'AP Endowments Dasara Seva Schedule', Scope__c = 'Temple-Specific', Temple__c = templeByCode.get('AP-KNK').Id, Category__c = 'Festival', Status__c = 'Published', Publish_Date__c = System.now(), Message_Body__c = 'Devotees visiting Indrakeeladri can pre-book Khadgamala Archana slots online.'),
    new Announcement__c(Name = 'Sringeri Chaturmasya & Branch Sevas', Scope__c = 'Temple-Specific', Temple__c = templeByCode.get('SRN-BLR').Id, Category__c = 'General Notice', Status__c = 'Published', Publish_Date__c = System.now(), Message_Body__c = 'Daily Sahasranama Archana timings are open from 7:00 AM.')
};

System.debug('Replaced dummy data with 9 real organizations and 23 verified temples/branches.');
