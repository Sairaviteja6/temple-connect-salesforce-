import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import getInternalUsers from '@salesforce/apex/TempleService.getInternalUsers';
import searchDevotees from '@salesforce/apex/DevoteeService.searchDevotees';
import getCurrentUserContext from '@salesforce/apex/DevoteeService.getCurrentUserContext';
import getEvents from '@salesforce/apex/EventService.getEvents';
import getEventRegistrations from '@salesforce/apex/EventService.getEventRegistrations';
import getVolunteerAssignments from '@salesforce/apex/EventService.getVolunteerAssignments';
import createEvent from '@salesforce/apex/EventService.createEvent';
import registerDevoteeForEvent from '@salesforce/apex/EventService.registerDevoteeForEvent';
import markAttendance from '@salesforce/apex/EventService.markAttendance';
import assignVolunteer from '@salesforce/apex/EventService.assignVolunteer';
import updateVolunteerStatus from '@salesforce/apex/EventService.updateVolunteerStatus';

const EVENT_TYPES = ['Festival', 'Pravachanam', 'Annadanam', 'Rathotsavam', 'Volunteer Drive', 'Other'];

const EVENT_COLUMNS = [
    { label: 'Event Name', fieldName: 'Name' },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Type', fieldName: 'Event_Type__c', initialWidth: 120 },
    { label: 'Start', fieldName: 'Start_DateTime__c', type: 'date', typeAttributes: { year: 'numeric', month: 'short', day: '2-digit', hour: '2-digit', minute: '2-digit' } },
    { label: 'Registered', fieldName: 'Registered_Count__c', type: 'number', initialWidth: 105 },
    { label: 'Capacity', fieldName: 'Max_Capacity__c', type: 'number', initialWidth: 100 },
    { label: 'Status', fieldName: 'Status__c', initialWidth: 105 },
    {
        type: 'button',
        initialWidth: 110,
        typeAttributes: { label: 'Open Record', name: 'view', variant: 'base' }
    }
];

const REG_COLUMNS = [
    { label: 'Reg #', fieldName: 'Name', initialWidth: 115 },
    { label: 'Event', fieldName: 'eventName' },
    { label: 'Devotee', fieldName: 'devoteeName' },
    { label: 'Attendees', fieldName: 'Attendee_Count__c', type: 'number', initialWidth: 100 },
    { label: 'Status', fieldName: 'Registration_Status__c', initialWidth: 115 },
    {
        type: 'button',
        initialWidth: 135,
        typeAttributes: { label: 'Mark Attended', name: 'attend', variant: 'base' }
    }
];

const VOL_COLUMNS = [
    { label: 'Assignment #', fieldName: 'Name', initialWidth: 120 },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Event', fieldName: 'eventName' },
    { label: 'Volunteer', fieldName: 'volunteerName' },
    { label: 'Role / Responsibility', fieldName: 'Role_Responsibility__c' },
    { label: 'Status', fieldName: 'Status__c', initialWidth: 115 },
    {
        type: 'button',
        initialWidth: 130,
        typeAttributes: { label: 'Mark Completed', name: 'complete', variant: 'base' }
    }
];

export default class EventManagement extends NavigationMixin(LightningElement) {
    eventColumns = EVENT_COLUMNS;
    regColumns = REG_COLUMNS;
    volColumns = VOL_COLUMNS;

    temples = [];
    users = [];
    devotees = [];
    events = [];
    registrations = [];
    volunteers = [];
    userContext;

    templeFilter = 'ALL';
    isSaving = false;
    showEventModal = false;
    showRegModal = false;
    showVolModal = false;

    eventForm = this.blankEventForm();
    regForm = { eventId: '', devoteeId: '', attendeeCount: 1 };
    volForm = { templeId: '', eventId: '', volunteerUserId: '', volunteerContactId: '', roleResponsibility: '' };

    @wire(getCurrentUserContext)
    wiredCtx({ data }) {
        if (data) this.userContext = data;
    }

    @wire(getAccessibleTemples, { peethamId: null })
    wiredTemples({ data }) {
        if (data) this.temples = data;
    }

    @wire(getInternalUsers)
    wiredUsers({ data }) {
        if (data) this.users = data;
    }

    connectedCallback() {
        this.loadDevotees();
        this.loadData();
    }

    blankEventForm() {
        const now = new Date();
        const later = new Date(now.getTime() + 4 * 60 * 60 * 1000);
        return {
            templeId: '',
            name: '',
            eventType: 'Festival',
            startDateTime: now.toISOString(),
            endDateTime: later.toISOString(),
            venue: '',
            maxCapacity: 200,
            description: ''
        };
    }

    get canManageEvents() {
        return Boolean(this.userContext?.canManageEvents);
    }

    get templeOptions() {
        return (this.temples || []).map((t) => ({ label: `${t.name} (${t.templeCode})`, value: t.id }));
    }

    get templeFilterOptions() {
        return [{ label: 'All Accessible Temples', value: 'ALL' }, ...this.templeOptions];
    }

    get eventTypeOptions() {
        return EVENT_TYPES.map((t) => ({ label: t, value: t }));
    }

    get eventOptions() {
        return (this.events || []).map((e) => ({ label: e.Name, value: e.Id }));
    }

    get optionalEventOptions() {
        return [{ label: '-- General Temple Duty --', value: '' }, ...this.eventOptions];
    }

    get devoteeOptions() {
        return (this.devotees || []).map((d) => ({ label: `${d.Name} (${d.Devotee_Code__c})`, value: d.Id }));
    }

    get optionalDevoteeOptions() {
        return [{ label: '-- None --', value: '' }, ...this.devoteeOptions];
    }

    get userOptions() {
        return [{ label: '-- None --', value: '' }, ...(this.users || []).map((u) => ({ label: u.name, value: u.id }))];
    }

    get hasEvents() {
        return this.events.length > 0;
    }
    get hasRegistrations() {
        return this.registrations.length > 0;
    }
    get hasVolunteers() {
        return this.volunteers.length > 0;
    }

    get eventRows() {
        return this.events.map((e) => ({ ...e, templeName: e.Temple__r?.Name || '' }));
    }
    get registrationRows() {
        return this.registrations.map((r) => ({
            ...r,
            eventName: r.Temple_Event__r?.Name || '',
            devoteeName: r.Devotee__r?.Name || ''
        }));
    }
    get volunteerRows() {
        return this.volunteers.map((v) => ({
            ...v,
            templeName: v.Temple__r?.Name || '',
            eventName: v.Temple_Event__r?.Name || 'General',
            volunteerName: v.Volunteer_User__r?.Name || v.Volunteer_Contact__r?.Name || 'Unassigned'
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
            const [evList, regList, volList] = await Promise.all([
                getEvents({ templeId: tId }),
                getEventRegistrations({ eventId: null }),
                getVolunteerAssignments({ templeId: tId })
            ]);
            this.events = evList;
            this.registrations = regList;
            this.volunteers = volList;
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        }
    }

    handleTempleFilterChange(event) {
        this.templeFilter = event.detail.value;
        this.loadData();
    }

    openCreateEventModal() {
        const defaultTemple = this.templeFilter !== 'ALL' ? this.templeFilter : (this.temples[0]?.id || '');
        this.eventForm = { ...this.blankEventForm(), templeId: defaultTemple };
        this.showEventModal = true;
    }

    openRegModal() {
        this.regForm = { eventId: this.events[0]?.Id || '', devoteeId: '', attendeeCount: 1 };
        this.showRegModal = true;
    }

    openVolModal() {
        const defaultTemple = this.templeFilter !== 'ALL' ? this.templeFilter : (this.temples[0]?.id || '');
        this.volForm = { templeId: defaultTemple, eventId: '', volunteerUserId: '', volunteerContactId: '', roleResponsibility: '' };
        this.showVolModal = true;
    }

    closeModals() {
        this.showEventModal = false;
        this.showRegModal = false;
        this.showVolModal = false;
    }

    handleEventFormChange(event) {
        const f = event.currentTarget.dataset.field;
        this.eventForm = { ...this.eventForm, [f]: event.detail.value };
    }
    handleRegFormChange(event) {
        const f = event.currentTarget.dataset.field;
        this.regForm = { ...this.regForm, [f]: event.detail.value };
    }
    handleVolFormChange(event) {
        const f = event.currentTarget.dataset.field;
        this.volForm = { ...this.volForm, [f]: event.detail.value };
    }

    async handleSaveEvent() {
        if (!this.eventForm.templeId || !this.eventForm.name) {
            this.showToast('Validation', 'Temple and Event Name are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await createEvent({
                templeId: this.eventForm.templeId,
                name: this.eventForm.name,
                eventType: this.eventForm.eventType,
                startDateTime: this.eventForm.startDateTime,
                endDateTime: this.eventForm.endDateTime,
                venue: this.eventForm.venue,
                maxCapacity: this.eventForm.maxCapacity ? Number(this.eventForm.maxCapacity) : null,
                description: this.eventForm.description
            });
            this.showToast('Success', 'Event created.', 'success');
            this.showEventModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleSaveReg() {
        if (!this.regForm.eventId || !this.regForm.devoteeId) {
            this.showToast('Validation', 'Event and Devotee are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await registerDevoteeForEvent({
                eventId: this.regForm.eventId,
                devoteeId: this.regForm.devoteeId,
                attendeeCount: Number(this.regForm.attendeeCount || 1)
            });
            this.showToast('Registered', 'Devotee registered for event.', 'success');
            this.showRegModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleSaveVol() {
        if (!this.volForm.templeId || !this.volForm.roleResponsibility) {
            this.showToast('Validation', 'Temple and Role / Responsibility are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await assignVolunteer({
                templeId: this.volForm.templeId,
                eventId: this.volForm.eventId || null,
                volunteerUserId: this.volForm.volunteerUserId || null,
                volunteerContactId: this.volForm.volunteerContactId || null,
                roleResponsibility: this.volForm.roleResponsibility
            });
            this.showToast('Assigned', 'Volunteer assigned.', 'success');
            this.showVolModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    handleEventRowAction(event) {
        if (event.detail.action.name === 'view') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: event.detail.row.Id, objectApiName: 'Temple_Event__c', actionName: 'view' }
            });
        }
    }

    async handleRegRowAction(event) {
        if (event.detail.action.name === 'attend') {
            try {
                await markAttendance({ registrationId: event.detail.row.Id });
                this.showToast('Attended', 'Attendance marked.', 'success');
                await this.loadData();
            } catch (err) {
                this.showToast('Error', this.extractError(err), 'error');
            }
        }
    }

    async handleVolRowAction(event) {
        if (event.detail.action.name === 'complete') {
            try {
                await updateVolunteerStatus({ assignmentId: event.detail.row.Id, newStatus: 'Completed', completionNotes: 'Completed' });
                this.showToast('Completed', 'Volunteer task marked completed.', 'success');
                await this.loadData();
            } catch (err) {
                this.showToast('Error', this.extractError(err), 'error');
            }
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    extractError(err) {
        return err?.body?.message || err?.message || 'An unexpected error occurred.';
    }
}
