import { LightningElement, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import searchDevotees from '@salesforce/apex/DevoteeService.searchDevotees';
import getSevas from '@salesforce/apex/SevaService.getSevas';
import getSevaSlots from '@salesforce/apex/SevaService.getSevaSlots';
import getSevaBookings from '@salesforce/apex/SevaService.getSevaBookings';
import createSeva from '@salesforce/apex/SevaService.createSeva';
import createSevaSlot from '@salesforce/apex/SevaService.createSevaSlot';
import bookSeva from '@salesforce/apex/SevaService.bookSeva';
import bookSevaSlot from '@salesforce/apex/SevaService.bookSevaSlot';
import updateBookingStatus from '@salesforce/apex/SevaService.updateBookingStatus';
import getCurrentUserContext from '@salesforce/apex/DevoteeService.getCurrentUserContext';

const CATEGORIES = ['Archana', 'Abhishekam', 'Homam', 'Pooja', 'Vahana Seva', 'Prasadam', 'Other'];
const SLOTS = ['Morning', 'Midday', 'Evening', 'Special'];

const SLOT_COLUMNS = [
    { label: 'Slot #', fieldName: 'Name', initialWidth: 110 },
    { label: 'Seva', fieldName: 'sevaName' },
    { label: 'Date', fieldName: 'Slot_Date__c', type: 'date', initialWidth: 115 },
    { label: 'Timing', fieldName: 'Slot_Label__c' },
    { label: 'Capacity', fieldName: 'Capacity__c', type: 'number', initialWidth: 95 },
    { label: 'Booked', fieldName: 'Booked_Quantity__c', type: 'number', initialWidth: 85 },
    { label: 'Available', fieldName: 'Available_Quantity__c', type: 'number', initialWidth: 95 },
    { label: 'Status', fieldName: 'Slot_Status__c', initialWidth: 100 },
    { type: 'button', initialWidth: 110, typeAttributes: { label: 'Book Slot', name: 'book_slot', variant: 'brand' } }
];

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
                { label: 'Confirm Booking', name: 'confirm' },
                { label: 'Mark Completed', name: 'complete' },
                { label: 'Cancel Booking', name: 'cancel' },
                { label: 'Open Record', name: 'view' }
            ]
        }
    }
];

export default class SevaManagement extends NavigationMixin(LightningElement) {
    sevaColumns = SEVA_COLUMNS;
    slotColumns = SLOT_COLUMNS;
    bookingColumns = BOOKING_COLUMNS;

    temples = [];
    devotees = [];
    sevas = [];
    slots = [];
    bookings = [];
    userContext;

    templeFilter = 'ALL';
    isLoading = false;
    isSaving = false;
    errorMessage = '';
    showSevaModal = false;
    showSlotModal = false;
    showBookModal = false;

    sevaForm = this.blankSevaForm();
    slotForm = { sevaId: '', slotDate: new Date().toISOString().slice(0, 10), slotLabel: '07:00 AM - 08:00 AM (Morning)', capacity: 20 };
    bookForm = this.blankBookForm();
    preselectedDevoteeId = '';

    @wire(CurrentPageReference)
    wiredPageRef(pageRef) {
        const state = pageRef?.state || {};
        if (state.c__templeId || state.c__devoteeId) {
            if (state.c__templeId) {
                this.templeFilter = state.c__templeId;
            }
            this.preselectedDevoteeId = state.c__devoteeId || '';
            this.loadDevotees(state.c__templeId || null);
            this.loadData().then(() => {
                if (this.preselectedDevoteeId) {
                    this.bookForm = {
                        ...this.blankBookForm(),
                        sevaId: this.sevas[0]?.Id || '',
                        devoteeId: this.preselectedDevoteeId,
                        slotId: ''
                    };
                    this.showBookModal = true;
                }
            });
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

    get hasSlots() {
        return this.slots.length > 0;
    }

    get hasBookings() {
        return this.bookings.length > 0;
    }

    get sevaRows() {
        return this.sevas.map((s) => ({ ...s, templeName: s.Temple__r?.Name || '' }));
    }

    get slotRows() {
        return this.slots.map((sl) => ({ ...sl, sevaName: sl.Seva__r?.Name || '' }));
    }

    get bookingRows() {
        return this.bookings.map((b) => ({
            ...b,
            sevaName: b.Seva__r?.Name || '',
            devoteeName: b.Devotee__r?.Name || ''
        }));
    }

    async loadDevotees(templeIdOverride) {
        try {
            const tId = templeIdOverride !== undefined
                ? templeIdOverride
                : (this.templeFilter === 'ALL' ? null : this.templeFilter);
            this.devotees = await searchDevotees({ searchTerm: '', templeId: tId });
        } catch (err) {
            // ignore
        }
    }

    async loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        try {
            const tId = this.templeFilter === 'ALL' ? null : this.templeFilter;
            const [sList, slList, bList] = await Promise.all([
                getSevas({ templeId: tId }),
                getSevaSlots({ sevaId: null, templeId: tId, fromDate: null }),
                getSevaBookings({ templeId: tId })
            ]);
            this.sevas = sList;
            this.slots = slList;
            this.bookings = bList;
        } catch (err) {
            this.errorMessage = this.extractError(err);
            this.showToast('Error', this.errorMessage, 'error');
        } finally {
            this.isLoading = false;
        }
    }

    handleTempleFilterChange(event) {
        this.templeFilter = event.detail.value;
        this.loadDevotees();
        this.loadData();
    }

    openCreateSevaModal() {
        const defaultTemple = this.templeFilter !== 'ALL' ? this.templeFilter : (this.temples[0]?.id || '');
        this.sevaForm = { ...this.blankSevaForm(), templeId: defaultTemple };
        this.showSevaModal = true;
    }

    openSlotModal() {
        this.slotForm = {
            sevaId: this.sevas[0]?.Id || '',
            slotDate: new Date().toISOString().slice(0, 10),
            slotLabel: '07:00 AM - 08:00 AM (Morning)',
            capacity: 20
        };
        this.showSlotModal = true;
    }

    openBookModal() {
        this.bookForm = {
            ...this.blankBookForm(),
            sevaId: this.sevas[0]?.Id || '',
            devoteeId: this.preselectedDevoteeId || '',
            slotId: ''
        };
        this.showBookModal = true;
    }

    closeModals() {
        this.showSevaModal = false;
        this.showSlotModal = false;
        this.showBookModal = false;
    }

    handleSevaFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.sevaForm = { ...this.sevaForm, [field]: event.detail.value };
    }

    handleSlotFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.slotForm = { ...this.slotForm, [field]: event.detail.value };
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

    async handleSaveSlot() {
        if (!this.slotForm.sevaId || !this.slotForm.slotDate || !this.slotForm.capacity) {
            this.showToast('Validation', 'Seva, Slot Date, and Capacity are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await createSevaSlot({
                sevaId: this.slotForm.sevaId,
                slotDate: this.slotForm.slotDate,
                slotLabel: this.slotForm.slotLabel,
                capacity: Number(this.slotForm.capacity)
            });
            this.showToast('Created', 'Seva slot added.', 'success');
            this.showSlotModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleSaveBooking() {
        if ((!this.bookForm.slotId && !this.bookForm.sevaId) || !this.bookForm.devoteeId || !this.bookForm.bookingDate) {
            this.showToast('Validation', 'Seva, Devotee, and Booking Date are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            if (this.bookForm.slotId) {
                await bookSevaSlot({
                    slotId: this.bookForm.slotId,
                    devoteeId: this.bookForm.devoteeId,
                    quantity: Number(this.bookForm.quantity),
                    assignedPriestName: this.bookForm.assignedPriestName,
                    sankalpamNotes: this.bookForm.sankalpamNotes,
                    initialStatus: 'Requested'
                });
            } else {
                await bookSeva({
                    sevaId: this.bookForm.sevaId,
                    devoteeId: this.bookForm.devoteeId,
                    bookingDate: this.bookForm.bookingDate,
                    slotTime: this.bookForm.slotTime,
                    quantity: Number(this.bookForm.quantity),
                    assignedPriestName: this.bookForm.assignedPriestName,
                    sankalpamNotes: this.bookForm.sankalpamNotes
                });
            }
            this.showToast('Requested', 'Seva booking requested.', 'success');
            this.showBookModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    handleSlotRowAction(event) {
        if (event.detail.action.name === 'book_slot') {
            const row = event.detail.row;
            this.bookForm = {
                ...this.blankBookForm(),
                sevaId: row.Seva__c,
                slotId: row.Id,
                bookingDate: row.Slot_Date__c,
                slotTime: row.Slot_Label__c
            };
            this.showBookModal = true;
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
        const statusMap = {
            confirm: 'Confirmed',
            complete: 'Completed',
            cancel: 'Cancelled'
        };
        if (statusMap[action]) {
            try {
                const newStatus = statusMap[action];
                await updateBookingStatus({
                    bookingId: row.Id,
                    newStatus
                });
                this.showToast('Updated', `Booking marked ${newStatus}.`, 'success');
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
