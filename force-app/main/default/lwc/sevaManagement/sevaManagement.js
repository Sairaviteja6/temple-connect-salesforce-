import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import searchDevotees from '@salesforce/apex/DevoteeService.searchDevotees';
import getSevas from '@salesforce/apex/SevaService.getSevas';
import getSevaBookings from '@salesforce/apex/SevaService.getSevaBookings';
import createSeva from '@salesforce/apex/SevaService.createSeva';
import bookSeva from '@salesforce/apex/SevaService.bookSeva';
import updateBookingStatus from '@salesforce/apex/SevaService.updateBookingStatus';
import getCurrentUserContext from '@salesforce/apex/DevoteeService.getCurrentUserContext';

const CATEGORIES = ['Archana', 'Abhishekam', 'Homam', 'Pooja', 'Vahana Seva', 'Prasadam', 'Other'];
const SLOTS = ['Morning', 'Midday', 'Evening', 'Special'];

const SEVA_COLUMNS = [
    { label: 'Seva Name', fieldName: 'Name' },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Category', fieldName: 'Category__c' },
    { label: 'Fee', fieldName: 'Fee__c', type: 'currency', typeAttributes: { currencyCode: 'INR' }, initialWidth: 120 },
    { label: 'Daily Slots', fieldName: 'Default_Daily_Slots__c', type: 'number', initialWidth: 115 },
    { label: 'Active', fieldName: 'Is_Active__c', type: 'boolean', initialWidth: 85 },
    {
        type: 'button',
        initialWidth: 105,
        typeAttributes: { label: 'Book', name: 'book', variant: 'base' }
    }
];

const BOOKING_COLUMNS = [
    { label: 'Booking #', fieldName: 'Name', initialWidth: 115 },
    { label: 'Seva', fieldName: 'sevaName' },
    { label: 'Devotee', fieldName: 'devoteeName' },
    { label: 'Date', fieldName: 'Booking_Date__c', type: 'date', initialWidth: 115 },
    { label: 'Slot', fieldName: 'Slot_Time__c', initialWidth: 105 },
    { label: 'Qty', fieldName: 'Quantity__c', type: 'number', initialWidth: 75 },
    { label: 'Total', fieldName: 'Total_Amount__c', type: 'currency', typeAttributes: { currencyCode: 'INR' }, initialWidth: 120 },
    { label: 'Status', fieldName: 'Status__c', initialWidth: 115 },
    {
        type: 'action',
        typeAttributes: {
            rowActions: [
                { label: 'Mark Completed', name: 'complete' },
                { label: 'Cancel Booking', name: 'cancel' },
                { label: 'Open Record', name: 'view' }
            ]
        }
    }
];

export default class SevaManagement extends NavigationMixin(LightningElement) {
    sevaColumns = SEVA_COLUMNS;
    bookingColumns = BOOKING_COLUMNS;

    temples = [];
    devotees = [];
    sevas = [];
    bookings = [];
    userContext;

    templeFilter = 'ALL';
    isSaving = false;
    showSevaModal = false;
    showBookModal = false;

    sevaForm = this.blankSevaForm();
    bookForm = this.blankBookForm();

    @wire(getCurrentUserContext)
    wiredCtx({ data }) {
        if (data) this.userContext = data;
    }

    @wire(getAccessibleTemples, { peethamId: null })
    wiredTemples({ data }) {
        if (data) {
            this.temples = data;
            if (!this.sevaForm.templeId && data.length > 0) {
                this.sevaForm = { ...this.sevaForm, templeId: data[0].id };
            }
        }
    }

    connectedCallback() {
        this.loadDevotees();
        this.loadData();
    }

    blankSevaForm() {
        return { templeId: '', name: '', category: 'Archana', fee: 501, defaultDailySlots: 50, description: '' };
    }

    blankBookForm() {
        return {
            sevaId: '',
            devoteeId: '',
            bookingDate: new Date().toISOString().slice(0, 10),
            slotTime: 'Morning',
            quantity: 1,
            assignedPriestName: '',
            sankalpamNotes: ''
        };
    }

    get canManageSevas() {
        return Boolean(this.userContext?.canManageSevas);
    }

    get templeOptions() {
        return (this.temples || []).map((t) => ({ label: `${t.name} (${t.templeCode})`, value: t.id }));
    }

    get templeFilterOptions() {
        return [{ label: 'All Accessible Temples', value: 'ALL' }, ...this.templeOptions];
    }

    get categoryOptions() {
        return CATEGORIES.map((c) => ({ label: c, value: c }));
    }

    get slotOptions() {
        return SLOTS.map((s) => ({ label: s, value: s }));
    }

    get sevaOptions() {
        return (this.sevas || []).map((s) => ({ label: `${s.Name} - ₹${s.Fee__c}`, value: s.Id }));
    }

    get devoteeOptions() {
        return (this.devotees || []).map((d) => ({ label: `${d.Name} (${d.Devotee_Code__c})`, value: d.Id }));
    }

    get hasSevas() {
        return this.sevas.length > 0;
    }

    get hasBookings() {
        return this.bookings.length > 0;
    }

    get sevaRows() {
        return this.sevas.map((s) => ({ ...s, templeName: s.Temple__r?.Name || '' }));
    }

    get bookingRows() {
        return this.bookings.map((b) => ({
            ...b,
            sevaName: b.Seva__r?.Name || '',
            devoteeName: b.Devotee__r?.Name || ''
        }));
    }

    async loadDevotees() {
        try {
            this.devotees = await searchDevotees({ searchTerm: '', templeId: null });
        } catch (err) {
            // ignore
        }
    }

    async loadData() {
        try {
            const tId = this.templeFilter === 'ALL' ? null : this.templeFilter;
            const [sList, bList] = await Promise.all([
                getSevas({ templeId: tId }),
                getSevaBookings({ templeId: tId })
            ]);
            this.sevas = sList;
            this.bookings = bList;
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        }
    }

    handleTempleFilterChange(event) {
        this.templeFilter = event.detail.value;
        this.loadData();
    }

    openCreateSevaModal() {
        const defaultTemple = this.templeFilter !== 'ALL' ? this.templeFilter : (this.temples[0]?.id || '');
        this.sevaForm = { ...this.blankSevaForm(), templeId: defaultTemple };
        this.showSevaModal = true;
    }

    openBookModal() {
        this.bookForm = { ...this.blankBookForm(), sevaId: this.sevas[0]?.Id || '' };
        this.showBookModal = true;
    }

    closeModals() {
        this.showSevaModal = false;
        this.showBookModal = false;
    }

    handleSevaFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.sevaForm = { ...this.sevaForm, [field]: event.detail.value };
    }

    handleBookFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.bookForm = { ...this.bookForm, [field]: event.detail.value };
    }

    async handleSaveSeva() {
        if (!this.sevaForm.templeId || !this.sevaForm.name) {
            this.showToast('Validation', 'Temple and Seva Name are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await createSeva({
                templeId: this.sevaForm.templeId,
                name: this.sevaForm.name,
                category: this.sevaForm.category,
                fee: Number(this.sevaForm.fee),
                defaultDailySlots: Number(this.sevaForm.defaultDailySlots),
                description: this.sevaForm.description
            });
            this.showToast('Success', 'Seva created.', 'success');
            this.showSevaModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleSaveBooking() {
        if (!this.bookForm.sevaId || !this.bookForm.devoteeId || !this.bookForm.bookingDate) {
            this.showToast('Validation', 'Seva, Devotee, and Booking Date are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await bookSeva({
                sevaId: this.bookForm.sevaId,
                devoteeId: this.bookForm.devoteeId,
                bookingDate: this.bookForm.bookingDate,
                slotTime: this.bookForm.slotTime,
                quantity: Number(this.bookForm.quantity),
                assignedPriestName: this.bookForm.assignedPriestName,
                sankalpamNotes: this.bookForm.sankalpamNotes
            });
            this.showToast('Confirmed', 'Seva booking confirmed.', 'success');
            this.showBookModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    handleSevaRowAction(event) {
        if (event.detail.action.name === 'book') {
            this.bookForm = { ...this.blankBookForm(), sevaId: event.detail.row.Id };
            this.showBookModal = true;
        }
    }

    async handleBookingRowAction(event) {
        const action = event.detail.action.name;
        const row = event.detail.row;
        if (action === 'complete' || action === 'cancel') {
            try {
                await updateBookingStatus({
                    bookingId: row.Id,
                    newStatus: action === 'complete' ? 'Completed' : 'Cancelled'
                });
                this.showToast('Updated', 'Booking status updated.', 'success');
                await this.loadData();
            } catch (err) {
                this.showToast('Error', this.extractError(err), 'error');
            }
        } else if (action === 'view') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: row.Id, objectApiName: 'Seva_Booking__c', actionName: 'view' }
            });
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    extractError(err) {
        return err?.body?.message || err?.message || 'An unexpected error occurred.';
    }
}
