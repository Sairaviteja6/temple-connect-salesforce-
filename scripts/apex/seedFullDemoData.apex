// Idempotent full-platform demo seed script for Temple Connect
List<Account> temples = [
    SELECT Id, Name, Temple_Code__c, ParentId
    FROM Account
    WHERE RecordType.DeveloperName = 'Temple' AND Temple_Code__c IN ('TPL-A', 'TPL-B')
    ORDER BY Temple_Code__c ASC
];
if (temples.size() < 2) {
    System.debug('Temples TPL-A and TPL-B not found. Run seedSampleData.apex first.');
    return;
}
Account templeA = temples[0];
Account templeB = temples[1];

Integer existingContacts = [SELECT COUNT() FROM Contact WHERE Email = 'ananya.rao@example.com'];
if (existingContacts > 0) {
    System.debug('Full demo data already seeded.');
    return;
}

// 1. Centralized Devotees (Ananya & Raghav visit BOTH Temple A and Temple B!)
DevoteeService.DevoteeInput d1 = new DevoteeService.DevoteeInput();
d1.firstName = 'Ananya'; d1.lastName = 'Rao'; d1.email = 'ananya.rao@example.com'; d1.phone = '+919845012345';
d1.templeId = templeA.Id; d1.gotra = 'Kashyapa'; d1.nakshatra = 'Ashwini'; d1.rashi = 'Mesha';
d1.preferredLanguage = 'Telugu'; d1.registrationSource = 'QR Code'; d1.communicationConsent = true; d1.emailOptIn = true;
DevoteeService.RegistrationResult r1A = DevoteeService.registerOrLinkDevotee(d1);
d1.templeId = templeB.Id; d1.registrationSource = 'Walk-In';
DevoteeService.registerOrLinkDevotee(d1);

DevoteeService.DevoteeInput d2 = new DevoteeService.DevoteeInput();
d2.firstName = 'Raghav'; d2.lastName = 'Sharma'; d2.email = 'raghav.sharma@example.com'; d2.phone = '+919900112233';
d2.templeId = templeA.Id; d2.gotra = 'Bharadwaja'; d2.nakshatra = 'Rohini'; d2.rashi = 'Vrishabha';
d2.preferredLanguage = 'Hindi'; d2.registrationSource = 'Admin Entry'; d2.communicationConsent = true; d2.emailOptIn = true;
DevoteeService.RegistrationResult r2A = DevoteeService.registerOrLinkDevotee(d2);
d2.templeId = templeB.Id;
DevoteeService.registerOrLinkDevotee(d2);

DevoteeService.DevoteeInput d3 = new DevoteeService.DevoteeInput();
d3.firstName = 'Meenakshi'; d3.lastName = 'Sundaram'; d3.email = 'meenakshi.s@example.com'; d3.phone = '+919840098765';
d3.templeId = templeB.Id; d3.gotra = 'Kaundinya'; d3.nakshatra = 'Shravana'; d3.rashi = 'Makara';
d3.preferredLanguage = 'Tamil'; d3.registrationSource = 'Devotee Portal'; d3.communicationConsent = true; d3.emailOptIn = true;
DevoteeService.RegistrationResult r3B = DevoteeService.registerOrLinkDevotee(d3);

// 2. Donations & Sequential Receipts
DonationService.DonationInput don1 = new DonationService.DonationInput();
don1.templeId = templeA.Id; don1.devoteeId = r1A.contactId; don1.amount = 5116; don1.paymentMode = 'UPI'; don1.referenceNumber = 'UPI-904812'; don1.purpose = 'Annadanam';
DonationService.recordDonationAndGenerateReceipt(don1);

DonationService.DonationInput don2 = new DonationService.DonationInput();
don2.templeId = templeA.Id; don2.isAnonymous = true; don2.amount = 18500; don2.paymentMode = 'Cash'; don2.purpose = 'General Hundi';
DonationService.recordDonationAndGenerateReceipt(don2);

DonationService.DonationInput don3 = new DonationService.DonationInput();
don3.templeId = templeB.Id; don3.devoteeId = r3B.contactId; don3.amount = 11116; don3.paymentMode = 'Bank Transfer'; don3.referenceNumber = 'NEFT-77219'; don3.purpose = 'Temple Construction';
DonationService.recordDonationAndGenerateReceipt(don3);

DonationService.DonationInput don4 = new DonationService.DonationInput();
don4.templeId = templeB.Id; don4.devoteeId = r2A.contactId; don4.amount = 2500; don4.paymentMode = 'UPI'; don4.referenceNumber = 'UPI-441092'; don4.purpose = 'Festival';
DonationService.recordDonationAndGenerateReceipt(don4);

// 3. Sevas & Bookings
Seva__c s1 = SevaService.createSeva(templeA.Id, 'Special Archana', 'Archana', 501, 50, 'Daily special archana with sankalpam');
Seva__c s2 = SevaService.createSeva(templeA.Id, 'Suprabhatam Seva', 'Pooja', 250, 30, 'Early morning suprabhatam darshan');
Seva__c s3 = SevaService.createSeva(templeB.Id, 'Kumkum Abhishekam', 'Abhishekam', 1116, 20, 'Traditional Friday abhishekam');

SevaService.bookSeva(s1.Id, r1A.contactId, Date.today().addDays(1), 'Morning', 2, 'Sri Venkata Shastri', 'Kashyapa Gotra');
SevaService.bookSeva(s2.Id, r2A.contactId, Date.today().addDays(3), 'Morning', 1, 'Sri Venkata Shastri', 'Bharadwaja Gotra');
SevaService.bookSeva(s3.Id, r3B.contactId, Date.today().addDays(2), 'Evening', 1, 'Sri Balasubramanyam', 'Kaundinya Gotra');

// 4. Events, Registrations, Linked Expenses & Volunteers
Temple_Event__c evA = EventService.createEvent(
    templeA.Id, 'Vaikunta Ekadashi Mahotsavam', 'Festival',
    System.now().addDays(7), System.now().addDays(7).addHours(10),
    'Main Sanctum & Uttara Dwara', 500, 'Special Uttara Dwara Darshan and Annadanam'
);
Temple_Event__c evB = EventService.createEvent(
    templeB.Id, 'Navaratri Deepotsavam', 'Festival',
    System.now().addDays(12), System.now().addDays(12).addHours(6),
    'Thousand Pillar Mandapam', 350, 'Evening Sahasra Deepa Alankaram'
);

EventService.registerDevoteeForEvent(evA.Id, r1A.contactId, 4);
EventService.registerDevoteeForEvent(evA.Id, r2A.contactId, 2);
EventService.registerDevoteeForEvent(evB.Id, r3B.contactId, 3);

ExpenseService.ExpenseInput exp1 = new ExpenseService.ExpenseInput();
exp1.templeId = templeA.Id; exp1.templeEventId = evA.Id; exp1.category = 'Annadanam / Prasadam';
exp1.amount = 6400; exp1.paymentMode = 'Bank Transfer'; exp1.vendorName = 'Annapurna Provisions'; exp1.approvalStatus = 'Paid';
ExpenseService.recordExpense(exp1);

ExpenseService.ExpenseInput exp2 = new ExpenseService.ExpenseInput();
exp2.templeId = templeB.Id; exp2.category = 'Pooja Samagri';
exp2.amount = 3200; exp2.paymentMode = 'Cash'; exp2.vendorName = 'Madurai Flower & Garland Co'; exp2.approvalStatus = 'Approved';
ExpenseService.recordExpense(exp2);

EventService.assignVolunteer(templeA.Id, evA.Id, UserInfo.getUserId(), r1A.contactId, 'Prasadam Distribution Lead');
EventService.assignVolunteer(templeB.Id, evB.Id, UserInfo.getUserId(), r3B.contactId, 'Lamp Lighting Coordinator');

// 5. Inventory Items & Stock Movements (Karpooram triggers Low Stock Alert!)
Inventory_Item__c ghee = InventoryService.createInventoryItem(templeA.Id, 'Pure Cow Ghee', 'GHEE-A01', 'Oil & Ghee', 'Litre', 40, 15);
Inventory_Item__c camphor = InventoryService.createInventoryItem(templeA.Id, 'Pachai Karpooram', 'CAMP-A02', 'Pooja Samagri', 'Kg', 8, 5);
InventoryService.recordStockTransaction(camphor.Id, 'Issued / Consumed', 5, null, null, 'Weekly homam consumption', false);

Inventory_Item__c rice = InventoryService.createInventoryItem(templeB.Id, 'Sona Masoori Rice', 'RICE-B01', 'Prasadam Ingredients', 'Kg', 150, 50);
InventoryService.recordStockTransaction(rice.Id, 'Purchase / Received', 50, 62, 'Cauvery Agro Traders', 'Annadanam restock', true);

// 6. Anonymous Daily Darshan Stats & Announcements
VisitorStatService.recordDarshanStats(templeA.Id, Date.today(), 1450, 'Full Day', 'Weekend darshan');
VisitorStatService.recordDarshanStats(templeB.Id, Date.today(), 1120, 'Full Day', 'Friday devi darshan');

AnnouncementService.createAnnouncement(
    'Vaikunta Ekadashi Darshan Timings', 'Temple-Specific', templeA.Id,
    'Festival', 'Uttara Dwara Darshan opens at 4:30 AM. Devotees are requested to book Seva slots in advance.', true, false
);
AnnouncementService.createAnnouncement(
    'Peetham Annual Vedic Vidwat Sabha', 'Peetham-Wide', null,
    'General Notice', 'Scholars and devotees from all affiliated temples are warmly invited.', true, false
);
System.debug('Seeded complete Temple Connect demo dataset successfully.');
