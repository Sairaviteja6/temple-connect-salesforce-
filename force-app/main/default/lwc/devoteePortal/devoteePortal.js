import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getPortalCatalog from '@salesforce/apex/DevoteePortalController.getPortalCatalog';
import portalRegisterOrSignIn from '@salesforce/apex/DevoteePortalController.portalRegisterOrSignIn';
import portalBookSeva from '@salesforce/apex/DevoteePortalController.portalBookSeva';
import portalRegisterEvent from '@salesforce/apex/DevoteePortalController.portalRegisterEvent';
import portalRecordOffering from '@salesforce/apex/DevoteePortalController.portalRecordOffering';
import getDevoteePortalHistory from '@salesforce/apex/DevoteePortalController.getDevoteePortalHistory';
import getPortalReceiptDetails from '@salesforce/apex/DevoteePortalController.getPortalReceiptDetails';

const SEVA_COLUMNS = [
    { label: 'Seva', fieldName: 'Name' },
    { label: 'Category', fieldName: 'Category__c' },
    { label: 'Fee', fieldName: 'Fee__c', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Daily Slots', fieldName: 'Default_Daily_Slots__c', type: 'number' },
    { type: 'button', typeAttributes: { label: 'Book Seva', name: 'book', variant: 'brand' } }
];

const EVENT_COLUMNS = [
    { label: 'Event', fieldName: 'Name' },
    { label: 'Type', fieldName: 'Event_Type__c' },
    { label: 'Starts', fieldName: 'Start_DateTime__c', type: 'date' },
    { label: 'Venue', fieldName: 'Venue__c' },
    { type: 'button', typeAttributes: { label: 'Register', name: 'register', variant: 'brand' } }
];

const MY_SEVA_COLUMNS = [
    { label: 'Booking #', fieldName: 'Name' },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Seva', fieldName: 'sevaName' },
    { label: 'Date', fieldName: 'Booking_Date__c', type: 'date' },
    { label: 'Amount', fieldName: 'Total_Amount__c', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Status', fieldName: 'Status__c' }
];

const MY_RECEIPT_COLUMNS = [
    { label: 'Receipt #', fieldName: 'Receipt_Number__c' },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Date', fieldName: 'Receipt_Date__c', type: 'date' },
    { label: 'Amount', fieldName: 'Amount__c', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Status', fieldName: 'Status__c' },
    { type: 'button', typeAttributes: { label: 'View Receipt', name: 'view_receipt', variant: 'base' } }
];

export default class DevoteePortal extends LightningElement {
    sevaColumns = SEVA_COLUMNS;
    eventColumns = EVENT_COLUMNS;
    mySevaColumns = MY_SEVA_COLUMNS;
    myReceiptColumns = MY_RECEIPT_COLUMNS;

    catalog = { temples: [], sevas: [], events: [], announcements: [] };
    selectedOrgId = '';
    selectedTempleId = '';
    activeDevoteeId = '';
    activeDevoteeName = '';
    history;
    isBusy = false;
    showReceiptModal = false;
    activeReceipt;
    showSevaModal = false;
    showEventModal = false;

    authForm = { firstName: '', lastName: '', email: '', phone: '', communicationConsent: true };
    sevaForm = { sevaId: '', sevaName: '', bookingDate: '', slotTime: 'Morning', quantity: 1, sankalpamNotes: '' };
    eventForm = { eventId: '', eventName: '', attendeeCount: 1 };
    offeringForm = { amount: 501, paymentMode: 'UPI', purpose: 'Annadanam', referenceNumber: '', remarks: '' };

    get slotOptions() {
        return ['Morning', 'Midday', 'Evening', 'Special'].map((v) => ({ label: v, value: v }));
    }

    get paymentModeOptions() {
        return ['UPI', 'Online', 'Bank Transfer'].map((v) => ({ label: v, value: v }));
    }

    get purposeOptions() {
        return ['Annadanam', 'General Hundi', 'Vedic Education', 'Temple Construction', 'Festival', 'Pooja Sponsorship', 'Other'].map((v) => ({ label: v, value: v }));
    }

    connectedCallback() {
        this.loadCatalog(null);
    }

    async loadCatalog(templeId) {
        try {
            const res = await getPortalCatalog({ templeId });
            this.catalog = res;
            if (!this.selectedTempleId && res.temples?.length > 0) {
                this.selectedTempleId = res.temples[0].Id;
            }
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        }
    }

    get organizationOptions() {
        const seen = new Map();
        (this.catalog.temples || []).forEach((t) => {
            if (t.ParentId && t.Parent?.Name && !seen.has(t.ParentId)) {
                seen.set(t.ParentId, t.Parent.Name);
            }
        });
        const opts = [{ label: 'All Organizations', value: '' }];
        seen.forEach((name, id) => opts.push({ label: name, value: id }));
        return opts;
    }

    get filteredTemples() {
        const list = this.catalog.temples || [];
        return this.selectedOrgId ? list.filter((t) => t.ParentId === this.selectedOrgId) : list;
    }

    get templeOptions() {
        return this.filteredTemples.map((t) => ({ label: `${t.Name} (${t.Temple_Code__c})`, value: t.Id }));
    }

    get selectedTemple() {
        return (this.catalog.temples || []).find((t) => t.Id === this.selectedTempleId);
    }

    get selectedTempleOrgName() {
        return this.selectedTemple?.Parent?.Name || 'Independent';
    }

    get selectedTempleLocation() {
        const t = this.selectedTemple;
        if (!t) return '';
        return [t.BillingCity, t.District__c, t.BillingState].filter(Boolean).join(', ');
    }

    get hasAnnouncements() {
        return Boolean(this.catalog.announcements?.length);
    }
    get hasSevas() {
        return Boolean(this.catalog.sevas?.length);
    }
    get hasEvents() {
        return Boolean(this.catalog.events?.length);
    }

    get signedInLabel() {
        return `Signed in: ${this.activeDevoteeName}`;
    }

    get historySevas() {
        return (this.history?.sevaBookings || []).map((s) => ({
            ...s,
            templeName: s.Temple__r?.Name || '',
            sevaName: s.Seva__r?.Name || ''
        }));
    }

    get historyReceipts() {
        return (this.history?.receipts || []).map((r) => ({
            ...r,
            templeName: r.Temple__r?.Name || ''
        }));
    }

    handleOrgChange(event) {
        this.selectedOrgId = event.detail.value;
        const nextTemples = this.filteredTemples;
        this.selectedTempleId = nextTemples.length > 0 ? nextTemples[0].Id : '';
        if (this.selectedTempleId) {
            this.loadCatalog(this.selectedTempleId);
        }
    }

    handleTempleChange(event) {
        this.selectedTempleId = event.detail.value;
        this.loadCatalog(this.selectedTempleId);
    }

    handleAuthChange(event) {
        const f = event.currentTarget.dataset.field;
        this.authForm = { ...this.authForm, [f]: event.detail.value };
    }

    handleConsentChange(event) {
        this.authForm = { ...this.authForm, communicationConsent: event.detail.checked };
    }

    async handlePortalSignIn() {
        if (!this.selectedTempleId || !this.authForm.lastName || (!this.authForm.email && !this.authForm.phone)) {
            this.showToast('Validation', 'Select a Temple and enter Last Name plus Email or Phone.', 'warning');
            return;
        }
        this.isBusy = true;
        try {
            const res = await portalRegisterOrSignIn({
                templeId: this.selectedTempleId,
                firstName: this.authForm.firstName,
                lastName: this.authForm.lastName,
                email: this.authForm.email,
                phone: this.authForm.phone,
                communicationConsent: this.authForm.communicationConsent
            });
            this.activeDevoteeId = res.contactId;
            this.activeDevoteeName = res.devoteeName;
            this.showToast(
                'Welcome',
                res.isExistingDevotee ? `Welcome back, ${res.devoteeName}!` : `Registered profile for ${res.devoteeName}.`,
                'success'
            );
            await this.loadHistory();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isBusy = false;
        }
    }

    handleSignOut() {
        this.activeDevoteeId = '';
        this.activeDevoteeName = '';
        this.history = undefined;
    }

    async loadHistory() {
        if (!this.activeDevoteeId) return;
        this.history = await getDevoteePortalHistory({ devoteeId: this.activeDevoteeId });
    }

    handleBookSevaAction(event) {
        if (!this.activeDevoteeId) {
            this.showToast('Sign In Required', 'Please sign in on Tab 2 before booking a Seva.', 'warning');
            return;
        }
        const row = event.detail.row;
        this.sevaForm = {
            sevaId: row.Id,
            sevaName: row.Name,
            bookingDate: new Date().toISOString().slice(0, 10),
            slotTime: 'Morning',
            quantity: 1,
            sankalpamNotes: ''
        };
        this.showSevaModal = true;
    }

    handleSevaFormChange(event) {
        const f = event.currentTarget.dataset.field;
        this.sevaForm = { ...this.sevaForm, [f]: event.detail.value };
    }

    async confirmSevaBooking() {
        this.isBusy = true;
        try {
            await portalBookSeva({
                sevaId: this.sevaForm.sevaId,
                devoteeId: this.activeDevoteeId,
                bookingDate: this.sevaForm.bookingDate,
                slotTime: this.sevaForm.slotTime,
                quantity: Number(this.sevaForm.quantity || 1),
                sankalpamNotes: this.sevaForm.sankalpamNotes || 'Booked via Devotee Portal'
            });
            this.showSevaModal = false;
            this.showToast('Seva Booked', `Confirmed booking for ${this.sevaForm.sevaName}.`, 'success');
            await this.loadHistory();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isBusy = false;
        }
    }

    handleRegisterEventAction(event) {
        if (!this.activeDevoteeId) {
            this.showToast('Sign In Required', 'Please sign in on Tab 2 before registering.', 'warning');
            return;
        }
        const row = event.detail.row;
        this.eventForm = { eventId: row.Id, eventName: row.Name, attendeeCount: 1 };
        this.showEventModal = true;
    }

    handleEventFormChange(event) {
        const f = event.currentTarget.dataset.field;
        this.eventForm = { ...this.eventForm, [f]: event.detail.value };
    }

    async confirmEventRegistration() {
        this.isBusy = true;
        try {
            await portalRegisterEvent({
                eventId: this.eventForm.eventId,
                devoteeId: this.activeDevoteeId,
                attendeeCount: Number(this.eventForm.attendeeCount || 1)
            });
            this.showEventModal = false;
            this.showToast('Registered', `Confirmed registration for ${this.eventForm.eventName}.`, 'success');
            await this.loadHistory();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isBusy = false;
        }
    }

    handleOfferingChange(event) {
        const f = event.currentTarget.dataset.field;
        this.offeringForm = { ...this.offeringForm, [f]: event.detail.value };
    }

    async handleSubmitOffering() {
        if (!this.activeDevoteeId) {
            this.showToast('Sign In Required', 'Please sign in on Tab 2 before making an offering.', 'warning');
            return;
        }
        if (!this.selectedTempleId || !this.offeringForm.amount || Number(this.offeringForm.amount) <= 0) {
            this.showToast('Validation', 'Please select a Temple and enter a positive amount.', 'warning');
            return;
        }
        this.isBusy = true;
        try {
            const res = await portalRecordOffering({
                templeId: this.selectedTempleId,
                devoteeId: this.activeDevoteeId,
                amount: Number(this.offeringForm.amount),
                paymentMode: this.offeringForm.paymentMode,
                purpose: this.offeringForm.purpose,
                referenceNumber: this.offeringForm.referenceNumber,
                remarks: this.offeringForm.remarks
            });
            this.showToast('Offering Recorded', `Official Receipt ${res.receiptNumber} issued.`, 'success');
            await this.loadHistory();
            this.activeReceipt = await getPortalReceiptDetails({ receiptId: res.receiptId });
            this.showReceiptModal = true;
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isBusy = false;
        }
    }

    closePortalModals() {
        this.showSevaModal = false;
        this.showEventModal = false;
    }

    async handleReceiptAction(event) {
        const receiptId = event.detail.row?.Id;
        if (!receiptId) return;
        try {
            this.activeReceipt = await getPortalReceiptDetails({ receiptId });
            this.showReceiptModal = true;
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        }
    }

    handleOpenPdfReceipt() {
        if (this.activeReceipt?.receiptId) {
            window.open(`/apex/DonationReceiptPDF?id=${this.activeReceipt.receiptId}`, '_blank');
        }
    }

    handlePrintReceipt() {
        window.print();
    }

    closeReceiptModal() {
        this.showReceiptModal = false;
        this.activeReceipt = undefined;
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    extractError(err) {
        return err?.body?.message || err?.message || 'An unexpected error occurred.';
    }
}
