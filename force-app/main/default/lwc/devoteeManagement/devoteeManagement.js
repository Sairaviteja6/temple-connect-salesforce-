import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import searchPeethamDevotees from '@salesforce/apex/DevoteeService.searchPeethamDevotees';
import searchDevoteeByMobile from '@salesforce/apex/DevoteeService.searchDevoteeByMobile';
import registerOrLinkDevotee from '@salesforce/apex/DevoteeService.registerOrLinkDevotee';
import importDevoteesCsv from '@salesforce/apex/DevoteeService.importDevoteesCsv';
import getDevoteeProfile from '@salesforce/apex/DevoteeService.getDevoteeProfile';
import getCurrentUserContext from '@salesforce/apex/DevoteeService.getCurrentUserContext';

const NAKSHATRAS = [
    'Ashwini', 'Bharani', 'Krittika', 'Rohini', 'Mrigashira', 'Ardra', 'Punarvasu',
    'Pushya', 'Ashlesha', 'Magha', 'Purva Phalguni', 'Uttara Phalguni', 'Hasta',
    'Chitra', 'Swati', 'Vishakha', 'Anuradha', 'Jyeshtha', 'Mula', 'Purva Ashadha',
    'Uttara Ashadha', 'Shravana', 'Dhanishta', 'Shatabhisha', 'Purva Bhadrapada',
    'Uttara Bhadrapada', 'Revati'
];
const LANGUAGES = ['English', 'Hindi', 'Telugu', 'Tamil', 'Kannada', 'Malayalam', 'Marathi', 'Sanskrit', 'Other'];
const SOURCES = ['Admin Entry', 'Walk-In', 'QR Code', 'Excel Import'];

const COLUMNS = [
    { label: 'Code', fieldName: 'Devotee_Code__c', initialWidth: 110 },
    { label: 'Devotee Name', fieldName: 'Name' },
    { label: 'Registered Temple', fieldName: 'registeredTempleName' },
    { label: 'Email', fieldName: 'Email', type: 'email' },
    { label: 'Phone', fieldName: 'phoneLabel', type: 'phone' },
    { label: 'Gotra / Nakshatra', fieldName: 'sankalpamLabel' },
    { label: 'Language', fieldName: 'Preferred_Language__c', initialWidth: 105 },
    { label: 'Consent', fieldName: 'Communication_Consent__c', type: 'boolean', initialWidth: 85 },
    {
        type: 'action',
        typeAttributes: {
            rowActions: [
                { label: 'View Profile', name: 'profile' },
                { label: 'Register in My Temple', name: 'adopt' },
                { label: 'Open Contact Record', name: 'record' }
            ]
        }
    }
];

const PREVIEW_COLUMNS = [
    { label: 'First Name', fieldName: 'firstName' },
    { label: 'Last Name', fieldName: 'lastName' },
    { label: 'Email', fieldName: 'email' },
    { label: 'Phone', fieldName: 'phone' },
    { label: 'Gotra', fieldName: 'gotra' },
    { label: 'Consent', fieldName: 'consentLabel' }
];

const DONATION_HISTORY_COLUMNS = [
    { label: 'Donation #', fieldName: 'Name' },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Amount', fieldName: 'Amount__c', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Mode', fieldName: 'Payment_Mode__c' },
    { label: 'Purpose', fieldName: 'Donation_Purpose__c' },
    { label: 'Date', fieldName: 'Donation_Date__c', type: 'date' }
];

const SEVA_HISTORY_COLUMNS = [
    { label: 'Booking #', fieldName: 'Name' },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Seva', fieldName: 'sevaName' },
    { label: 'Date', fieldName: 'Booking_Date__c', type: 'date' },
    { label: 'Amount', fieldName: 'Total_Amount__c', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Status', fieldName: 'Status__c' }
];

export default class DevoteeManagement extends NavigationMixin(LightningElement) {
    columns = COLUMNS;
    previewColumns = PREVIEW_COLUMNS;
    donationHistoryColumns = DONATION_HISTORY_COLUMNS;
    sevaHistoryColumns = SEVA_HISTORY_COLUMNS;

    _defaultTempleId;
    temples = [];
    devotees = [];
    userContext;

    searchTerm = '';
    selectedTempleFilter = 'ALL';
    lookupTempleId = '';
    lookupMobile = '';
    lookupResult;
    lookupChecked = false;
    isLoading = true;
    isSaving = false;

    showRegisterModal = false;
    showQrModal = false;
    showImportModal = false;
    showProfileModal = false;

    form = this.blankForm();
    qrTempleId = '';
    qrForm = this.blankQrForm();

    importTempleId = '';
    importRows = [];
    importResult;

    selectedProfile;

    @api
    get defaultTempleId() {
        return this._defaultTempleId;
    }
    set defaultTempleId(value) {
        this._defaultTempleId = value;
        if (value) {
            this.selectedTempleFilter = value;
            this.lookupTempleId = value;
            this.form = { ...this.form, templeId: value };
            this.qrTempleId = value;
            this.importTempleId = value;
            this.loadDevotees();
        }
    }

    @wire(getCurrentUserContext)
    wiredCtx({ data }) {
        if (data) this.userContext = data;
    }

    @wire(getAccessibleTemples, { peethamId: null })
    wiredTemples({ data }) {
        if (data) {
            this.temples = data;
            if (data.length > 0) {
                const firstId = this._defaultTempleId || data[0].id;
                if (!this.lookupTempleId) this.lookupTempleId = firstId;
                if (!this.form.templeId) this.form = { ...this.form, templeId: firstId };
                if (!this.qrTempleId) this.qrTempleId = firstId;
                if (!this.importTempleId) this.importTempleId = firstId;
            }
        }
    }

    connectedCallback() {
        this.loadDevotees();
    }

    blankForm() {
        return {
            firstName: '',
            lastName: '',
            email: '',
            phone: '',
            templeId: this._defaultTempleId || '',
            gotra: '',
            nakshatra: '',
            preferredLanguage: 'English',
            registrationSource: 'Admin Entry',
            familyDetails: '',
            communicationConsent: true,
            emailOptIn: true,
            smsWhatsAppOptIn: false
        };
    }

    blankQrForm() {
        return { firstName: '', lastName: '', email: '', phone: '', communicationConsent: true };
    }

    get canManageDevotees() {
        return Boolean(this.userContext?.canManageDevotees);
    }

    get templeOptions() {
        return (this.temples || []).map((t) => ({ label: `${t.name} (${t.templeCode})`, value: t.id }));
    }

    get templeFilterOptions() {
        return [{ label: 'All Peetham Temples (Basic Network Directory)', value: 'ALL' }, ...this.templeOptions];
    }

    get nakshatraOptions() {
        return [{ label: '-- Select --', value: '' }, ...NAKSHATRAS.map((n) => ({ label: n, value: n }))];
    }

    get languageOptions() {
        return LANGUAGES.map((l) => ({ label: l, value: l }));
    }

    get sourceOptions() {
        return SOURCES.map((s) => ({ label: s, value: s }));
    }

    get hasDevotees() {
        return this.devotees.length > 0;
    }

    get devoteeRows() {
        return (this.devotees || []).map((d) => ({
            Id: d.id,
            Name: d.name,
            FirstName: d.firstName,
            LastName: d.lastName,
            Devotee_Code__c: d.devoteeCode,
            Email: d.email,
            Phone: d.phone,
            MobilePhone: d.mobilePhone,
            Normalized_Mobile__c: d.normalizedMobile,
            Gotra__c: d.gotra,
            Nakshatra__c: d.nakshatra,
            Rashi__c: d.rashi,
            Preferred_Language__c: d.preferredLanguage,
            Registration_Source__c: d.registrationSource,
            Communication_Consent__c: d.communicationConsent,
            AccountId: d.accountId,
            registeredTempleName: d.registeredTempleName || '',
            isLocalTemple: Boolean(d.isLocalTemple),
            phoneLabel: d.phone || d.mobilePhone || '',
            sankalpamLabel: [d.gotra, d.nakshatra].filter(Boolean).join(' / ') || '—'
        }));
    }

    get qrTempleCode() {
        const found = (this.temples || []).find((t) => t.id === this.qrTempleId);
        return found ? found.templeCode : 'TEMPLE';
    }

    get qrRegistrationUrl() {
        return `${window.location.origin}/lightning/n/TC_Devotee_CRM?c__templeCode=${encodeURIComponent(this.qrTempleCode)}`;
    }

    get qrMatrixCells() {
        const seedStr = this.qrTempleCode || 'TEMPLE';
        const size = 15;
        const cells = [];
        for (let r = 0; r < size; r++) {
            for (let c = 0; c < size; c++) {
                const inCorner = (r < 4 && c < 4) || (r < 4 && c >= size - 4) || (r >= size - 4 && c < 4);
                const borderCorner =
                    inCorner &&
                    (r === 0 || r === 3 || r === size - 1 || r === size - 4 || c === 0 || c === 3 || c === size - 1 || c === size - 4);
                const centerDot =
                    (r >= 1 && r <= 2 && c >= 1 && c <= 2) ||
                    (r >= 1 && r <= 2 && c >= size - 3 && c <= size - 2) ||
                    (r >= size - 3 && r <= size - 2 && c >= 1 && c <= 2);
                const charVal = seedStr.charCodeAt((r * size + c) % seedStr.length);
                const dataBit = !inCorner && ((charVal + r * 7 + c * 13) % 3 === 0);
                cells.push({ key: `${r}-${c}`, cls: borderCorner || centerDot || dataBit ? 'tc-qr-cell tc-qr-dark' : 'tc-qr-cell' });
            }
        }
        return cells;
    }

    get hasImportPreview() {
        return this.importRows.length > 0;
    }

    get importPreviewRows() {
        return this.importRows.slice(0, 15).map((r, idx) => ({
            ...r,
            rowKey: `row-${idx}`,
            consentLabel: r.communicationConsent ? 'Yes' : 'No'
        }));
    }

    get disableImportRun() {
        return this.isSaving || !this.importTempleId || this.importRows.length === 0;
    }

    get profilePhoneLabel() {
        const c = this.selectedProfile?.contact;
        return c?.Phone || c?.MobilePhone || 'No phone on file';
    }

    get profileConsentLabel() {
        return this.selectedProfile?.contact?.Communication_Consent__c ? 'Consent Granted' : 'No Consent';
    }

    get profileGotra() {
        return this.selectedProfile?.contact?.Gotra__c || '—';
    }

    get profileNakshatra() {
        return this.selectedProfile?.contact?.Nakshatra__c || '—';
    }

    get profileRashi() {
        return this.selectedProfile?.contact?.Rashi__c || '—';
    }

    get hasLocalLookupMatch() {
        return Boolean(
            this.lookupChecked &&
            this.lookupResult?.found &&
            !this.lookupResult?.foundInOtherTemple &&
            this.lookupResult?.contact
        );
    }

    get hasNetworkLookupMatch() {
        return Boolean(
            this.lookupChecked &&
            this.lookupResult?.found &&
            this.lookupResult?.foundInOtherTemple &&
            this.lookupResult?.contact
        );
    }

    get hasLookupMiss() {
        return Boolean(this.lookupChecked && (!this.lookupResult || !this.lookupResult.found));
    }

    get isProfileNetworkOnly() {
        return Boolean(this.selectedProfile?.isNetworkReadOnly);
    }

    get lookupDonationCount() {
        return this.lookupResult?.donations?.length || 0;
    }

    get lookupSevaCount() {
        return this.lookupResult?.sevaBookings?.length || 0;
    }

    get profileDonations() {
        return (this.selectedProfile?.donations || []).map((d) => ({
            ...d,
            templeName: d.Temple__r?.Name || ''
        }));
    }

    get profileSevas() {
        return (this.selectedProfile?.sevaBookings || []).map((s) => ({
            ...s,
            templeName: s.Temple__r?.Name || '',
            sevaName: s.Seva__r?.Name || ''
        }));
    }

    async loadDevotees() {
        this.isLoading = true;
        try {
            const templeId = this.selectedTempleFilter === 'ALL' ? null : this.selectedTempleFilter;
            this.devotees = await searchPeethamDevotees({ searchTerm: this.searchTerm, templeId });
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    handleSearchChange(event) {
        this.searchTerm = event.detail.value;
    }

    handleTempleFilterChange(event) {
        this.selectedTempleFilter = event.detail.value;
        this.loadDevotees();
    }

    handleLookupTempleChange(event) {
        this.lookupTempleId = event.detail.value;
        this.lookupChecked = false;
        this.lookupResult = undefined;
    }

    handleLookupMobileChange(event) {
        this.lookupMobile = event.detail.value;
    }

    async handleMobileLookup() {
        if (!this.lookupTempleId || !this.lookupMobile || !this.lookupMobile.trim()) {
            this.showToast('Validation', 'Select a Temple and enter a Mobile Number to look up.', 'warning');
            return;
        }
        this.isLoading = true;
        try {
            this.lookupResult = await searchDevoteeByMobile({
                templeId: this.lookupTempleId,
                mobileNumber: this.lookupMobile.trim()
            });
            this.lookupChecked = true;
        } catch (err) {
            this.showToast('Lookup Error', this.extractError(err), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    openRegisterFromLookup() {
        this.form = {
            ...this.blankForm(),
            templeId: this.lookupTempleId || (this.temples[0]?.id || ''),
            phone: this.lookupMobile || ''
        };
        this.showRegisterModal = true;
    }

    openAdoptFromLookup() {
        const c = this.lookupResult?.contact;
        if (!c) return;
        this.prefillAdoptModal(c, this.lookupTempleId || (this.temples[0]?.id || ''));
    }

    handleAdoptFromProfile() {
        const c = this.selectedProfile?.contact;
        if (!c) return;
        this.showProfileModal = false;
        const targetTemple = this.selectedTempleFilter !== 'ALL' ? this.selectedTempleFilter : (this.temples[0]?.id || '');
        this.prefillAdoptModal(c, targetTemple);
    }

    prefillAdoptModal(contactObj, targetTempleId) {
        this.form = {
            ...this.blankForm(),
            firstName: contactObj.FirstName || '',
            lastName: contactObj.LastName || contactObj.Name || '',
            email: contactObj.Email || '',
            phone: contactObj.MobilePhone || contactObj.Phone || contactObj.Normalized_Mobile__c || '',
            templeId: targetTempleId,
            gotra: contactObj.Gotra__c || '',
            nakshatra: contactObj.Nakshatra__c || '',
            preferredLanguage: contactObj.Preferred_Language__c || 'English',
            communicationConsent: Boolean(contactObj.Communication_Consent__c),
            registrationSource: 'Walk-In'
        };
        this.showRegisterModal = true;
    }

    async openLookupProfileModal() {
        const contactId = this.lookupResult?.contact?.Id;
        if (!contactId) return;
        try {
            this.selectedProfile = await getDevoteeProfile({ contactId });
            this.showProfileModal = true;
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        }
    }

    navigateToTransaction(tabApiName, templeId, devoteeId) {
        this[NavigationMixin.Navigate]({
            type: 'standard__navItemPage',
            attributes: { apiName: tabApiName },
            state: {
                c__templeId: templeId || '',
                c__devoteeId: devoteeId || ''
            }
        });
    }

    handleAddDonationFromLookup() {
        const c = this.lookupResult?.contact;
        if (!c?.Id) return;
        this.navigateToTransaction('TC_Donation_Management', this.lookupTempleId || c.AccountId, c.Id);
    }

    handleBookSevaFromLookup() {
        const c = this.lookupResult?.contact;
        if (!c?.Id) return;
        this.navigateToTransaction('TC_Seva_Management', this.lookupTempleId || c.AccountId, c.Id);
    }

    handleAddDonationFromProfile() {
        const c = this.selectedProfile?.contact;
        if (!c?.Id) return;
        this.showProfileModal = false;
        this.navigateToTransaction('TC_Donation_Management', c.AccountId || c.Primary_Temple__c, c.Id);
    }

    handleBookSevaFromProfile() {
        const c = this.selectedProfile?.contact;
        if (!c?.Id) return;
        this.showProfileModal = false;
        this.navigateToTransaction('TC_Seva_Management', c.AccountId || c.Primary_Temple__c, c.Id);
    }

    async handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        if (actionName === 'profile') {
            if (!row.isLocalTemple) {
                this.selectedProfile = {
                    contact: row,
                    donations: [],
                    sevaBookings: [],
                    isNetworkReadOnly: true
                };
                this.showProfileModal = true;
                return;
            }
            try {
                this.selectedProfile = await getDevoteeProfile({ contactId: row.Id });
                this.showProfileModal = true;
            } catch (err) {
                this.showToast('Error', this.extractError(err), 'error');
            }
        } else if (actionName === 'adopt') {
            const targetTemple = this.selectedTempleFilter !== 'ALL' ? this.selectedTempleFilter : (this.temples[0]?.id || '');
            this.prefillAdoptModal(row, targetTemple);
        } else if (actionName === 'record') {
            if (!row.isLocalTemple) {
                this.showToast('Cross-Temple Privacy', 'This devotee is registered at another temple. Click "Register in My Temple" to create a local profile.', 'info');
                return;
            }
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: row.Id, objectApiName: 'Contact', actionName: 'view' }
            });
        }
    }

    handleOpenContactRecord() {
        const id = this.selectedProfile?.contact?.Id;
        if (!id) return;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: id, objectApiName: 'Contact', actionName: 'view' }
        });
    }

    openRegisterModal() {
        const defaultId = this.selectedTempleFilter !== 'ALL' ? this.selectedTempleFilter : (this.temples[0]?.id || '');
        this.form = { ...this.blankForm(), templeId: defaultId };
        this.showRegisterModal = true;
    }

    openQrModal() {
        if (!this.qrTempleId && this.temples.length > 0) this.qrTempleId = this.temples[0].id;
        this.qrForm = this.blankQrForm();
        this.showQrModal = true;
    }

    openImportModal() {
        if (!this.importTempleId && this.temples.length > 0) this.importTempleId = this.temples[0].id;
        this.importRows = [];
        this.importResult = undefined;
        this.showImportModal = true;
    }

    closeModals() {
        this.showRegisterModal = false;
        this.showQrModal = false;
        this.showImportModal = false;
        this.showProfileModal = false;
    }

    handleFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.form = { ...this.form, [field]: event.detail.value };
    }

    handleCheckboxChange(event) {
        const field = event.currentTarget.dataset.field;
        const checked = event.detail.checked;
        if (field === 'communicationConsent' && !checked) {
            this.form = { ...this.form, communicationConsent: false, emailOptIn: false, smsWhatsAppOptIn: false };
        } else {
            this.form = { ...this.form, [field]: checked };
        }
    }

    async handleSaveDevotee() {
        if (!this.form.lastName || !this.form.templeId || (!this.form.email && !this.form.phone)) {
            this.showToast('Validation', 'Last Name, Temple, and Email or Phone are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            const res = await registerOrLinkDevotee({ input: this.form });
            const msg = res.isExistingDevotee
                ? `Existing temple devotee ${res.devoteeName} matched in this temple (${res.templeMobileKey}).`
                : `New temple devotee ${res.devoteeName} registered (${res.templeMobileKey}).`;
            this.showToast('Success', msg, 'success');
            this.showRegisterModal = false;
            this.lookupTempleId = this.form.templeId;
            this.lookupMobile = this.form.phone || this.lookupMobile;
            this.lookupResult = {
                found: true,
                contact: {
                    Id: res.contactId,
                    Name: res.devoteeName,
                    AccountId: this.form.templeId,
                    Temple_Mobile_Key__c: res.templeMobileKey,
                    MobilePhone: this.form.phone || ''
                },
                donations: [],
                sevaBookings: []
            };
            this.lookupChecked = true;
            await this.loadDevotees();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    handleQrTempleChange(event) {
        this.qrTempleId = event.detail.value;
    }

    handleQrFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.qrForm = { ...this.qrForm, [field]: event.detail.value };
    }

    handleQrConsentChange(event) {
        this.qrForm = { ...this.qrForm, communicationConsent: event.detail.checked };
    }

    async handleCopyQrLink() {
        if (navigator.clipboard) {
            await navigator.clipboard.writeText(this.qrRegistrationUrl);
            this.showToast('Copied', 'QR registration URL copied to clipboard.', 'success');
        }
    }

    async handleQrSubmit() {
        if (!this.qrForm.lastName || !this.qrTempleId || (!this.qrForm.email && !this.qrForm.phone)) {
            this.showToast('Validation', 'Last Name, Temple, and Email or Phone are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            const res = await registerOrLinkDevotee({
                input: {
                    ...this.qrForm,
                    templeId: this.qrTempleId,
                    registrationSource: 'QR Code',
                    emailOptIn: this.qrForm.communicationConsent
                }
            });
            const msg = res.isExistingDevotee
                ? `Welcome back ${res.devoteeName}! Matched existing temple profile.`
                : `Checked in ${res.devoteeName} via QR registration.`;
            this.showToast('QR Check-In Complete', msg, 'success');
            this.qrForm = this.blankQrForm();
            await this.loadDevotees();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    handleImportTempleChange(event) {
        this.importTempleId = event.detail.value;
    }

    handleDownloadTemplate() {
        const csv =
            'FirstName,LastName,Email,Phone,Gotra,Nakshatra,PreferredLanguage,CommunicationConsent\n' +
            'Ananya,Rao,ananya.rao@example.com,+919845012345,Kashyapa,Ashwini,Kannada,true\n' +
            'Karthik,Iyer,karthik.iyer@example.com,+919840098765,Bharadwaja,Rohini,Tamil,true\n';
        const link = document.createElement('a');
        link.href = 'data:text/csv;charset=utf-8,' + encodeURIComponent(csv);
        link.download = 'temple_connect_devotees_template.csv';
        link.click();
    }

    handleCsvFileChange(event) {
        const file = event.target.files?.[0];
        if (!file) return;
        const reader = new FileReader();
        reader.onload = () => {
            this.importRows = this.parseCsv(String(reader.result || ''));
            this.importResult = undefined;
        };
        reader.readAsText(file);
    }

    parseCsv(text) {
        const lines = text.split(/\r?\n/).filter((l) => l.trim().length > 0);
        if (lines.length < 2) return [];
        const headers = lines[0].split(',').map((h) => h.trim().toLowerCase());
        const rows = [];
        for (let i = 1; i < lines.length && rows.length < 200; i++) {
            const cols = lines[i].split(',').map((c) => c.trim());
            const getCol = (name) => {
                const idx = headers.indexOf(name);
                return idx >= 0 ? cols[idx] || '' : '';
            };
            const consentStr = getCol('communicationconsent').toLowerCase();
            const hasConsent = consentStr === 'true' || consentStr === 'yes' || consentStr === '1';
            rows.push({
                firstName: getCol('firstname'),
                lastName: getCol('lastname'),
                email: getCol('email'),
                phone: getCol('phone'),
                gotra: getCol('gotra'),
                nakshatra: getCol('nakshatra'),
                preferredLanguage: getCol('preferredlanguage') || 'English',
                registrationSource: 'Excel Import',
                communicationConsent: hasConsent,
                emailOptIn: hasConsent
            });
        }
        return rows;
    }

    async handleRunImport() {
        this.isSaving = true;
        try {
            this.importResult = await importDevoteesCsv({
                templeId: this.importTempleId,
                rows: this.importRows
            });
            this.showToast(
                'Import Complete',
                `Created ${this.importResult.createdContacts}, linked ${this.importResult.linkedExistingContacts} existing devotees.`,
                'success'
            );
            await this.loadDevotees();
        } catch (err) {
            this.showToast('Import Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    extractError(err) {
        return err?.body?.message || err?.message || 'An unexpected error occurred.';
    }
}
