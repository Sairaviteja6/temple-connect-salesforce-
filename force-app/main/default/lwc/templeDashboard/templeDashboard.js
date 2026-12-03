import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import getTempleDashboardMetrics from '@salesforce/apex/TempleService.getTempleDashboardMetrics';
import getFinancialSummary from '@salesforce/apex/DonationService.getFinancialSummary';
import getDarshanStats from '@salesforce/apex/VisitorStatService.getDarshanStats';
import recordDarshanStats from '@salesforce/apex/VisitorStatService.recordDarshanStats';

const DEVOTEE_COLUMNS = [
    { label: 'Code', fieldName: 'Devotee_Code__c' },
    { label: 'Name', fieldName: 'Name' },
    { label: 'Email', fieldName: 'Email', type: 'email' },
    { label: 'Phone', fieldName: 'phoneLabel', type: 'phone' },
    { label: 'Language', fieldName: 'Preferred_Language__c' },
    { label: 'Source', fieldName: 'Registration_Source__c' },
    { label: 'Consent', fieldName: 'Communication_Consent__c', type: 'boolean' },
    {
        type: 'button',
        typeAttributes: { label: 'View', name: 'view_contact', variant: 'base' }
    }
];

const DARSHAN_COLUMNS = [
    { label: 'Stat #', fieldName: 'Name' },
    { label: 'Date', fieldName: 'Stat_Date__c', type: 'date' },
    { label: 'Slot', fieldName: 'Darshan_Slot__c' },
    { label: 'Visitor Count', fieldName: 'Visitor_Count__c', type: 'number' },
    { label: 'Notes', fieldName: 'Notes__c' }
];

export default class TempleDashboard extends NavigationMixin(LightningElement) {
    devoteeColumns = DEVOTEE_COLUMNS;
    darshanColumns = DARSHAN_COLUMNS;
    _templeId;
    selectedTempleId;
    templeOptions = [];
    templeData;
    finSummary = { totalDonations: 0, netBalance: 0 };
    darshanStats = [];
    errorMessage;
    isLoading = true;
    isSaving = false;
    showDarshanModal = false;
    darshanForm = this.blankDarshanForm();

    @api
    get templeId() {
        return this._templeId;
    }
    set templeId(value) {
        this._templeId = value;
        if (value && value !== this.selectedTempleId) {
            this.selectedTempleId = value;
            this.loadDashboard();
        }
    }

    @wire(getAccessibleTemples, { peethamId: null })
    wiredTemples({ data, error }) {
        if (data) {
            this.templeOptions = data.map((t) => ({
                label: t.parentPeethamName
                    ? `${t.name} (${t.templeCode}) — ${t.parentPeethamName}`
                    : `${t.name} (${t.templeCode})`,
                value: t.id
            }));
            if (!this.selectedTempleId && data.length > 0) {
                this.selectedTempleId = data[0].id;
                this.loadDashboard();
            } else if (data.length === 0) {
                this.isLoading = false;
            }
        } else if (error) {
            this.isLoading = false;
            this.errorMessage = error?.body?.message || 'Unable to load accessible temples.';
        }
    }

    blankDarshanForm() {
        return {
            statDate: new Date().toISOString().slice(0, 10),
            darshanSlot: 'Full Day',
            visitorCount: 250,
            notes: ''
        };
    }

    get slotOptions() {
        return ['Full Day', 'Morning', 'Evening'].map((s) => ({ label: s, value: s }));
    }

    async loadDashboard() {
        if (!this.selectedTempleId) {
            this.isLoading = false;
            return;
        }
        this.isLoading = true;
        this.errorMessage = undefined;
        try {
            const [tData, fSum, dStats] = await Promise.all([
                getTempleDashboardMetrics({ templeId: this.selectedTempleId }),
                getFinancialSummary({ templeId: this.selectedTempleId }),
                getDarshanStats({ templeId: this.selectedTempleId })
            ]);
            this.templeData = tData;
            this.finSummary = fSum;
            this.darshanStats = dStats;
        } catch (err) {
            this.errorMessage = err?.body?.message || 'Unable to load temple dashboard.';
            this.templeData = undefined;
        } finally {
            this.isLoading = false;
        }
    }

    get noTempleSelected() {
        return !this.selectedTempleId;
    }

    get templeHeaderTitle() {
        return this.templeData?.temple?.name || 'Temple Operations Console';
    }

    get templeMetaSubtitle() {
        const t = this.templeData?.temple;
        if (!t) return 'Select a Temple or Branch to view live operations';
        const loc = [t.city, t.district, t.state].filter(Boolean).join(', ');
        return [
            t.templeCode,
            t.parentPeethamName ? `Org: ${t.parentPeethamName}` : null,
            t.relationshipType,
            t.verificationStatus,
            t.operationalStatus,
            t.presidingDeity ? `Deity: ${t.presidingDeity}` : null,
            loc || null,
            t.dailyDarshanTimings ? `Darshan: ${t.dailyDarshanTimings}` : null
        ]
            .filter(Boolean)
            .join(' • ');
    }

    get totalDarshanVisitors() {
        return (this.darshanStats || []).reduce((sum, s) => sum + (s.Visitor_Count__c || 0), 0);
    }

    get hasRecentDevotees() {
        return Boolean(this.templeData?.recentDevotees?.length);
    }

    get hasDarshanStats() {
        return this.darshanStats.length > 0;
    }

    get recentDevoteeRows() {
        return (this.templeData?.recentDevotees || []).map((d) => ({
            ...d,
            phoneLabel: d.Phone || d.MobilePhone || ''
        }));
    }

    handleTempleChange(event) {
        this.selectedTempleId = event.detail.value;
        this.loadDashboard();
    }

    handleRefresh() {
        this.loadDashboard();
    }

    openDarshanModal() {
        this.darshanForm = this.blankDarshanForm();
        this.showDarshanModal = true;
    }

    closeDarshanModal() {
        this.showDarshanModal = false;
    }

    handleDarshanFormChange(event) {
        const f = event.currentTarget.dataset.field;
        this.darshanForm = { ...this.darshanForm, [f]: event.detail.value };
    }

    async handleSaveDarshan() {
        this.isSaving = true;
        try {
            await recordDarshanStats({
                templeId: this.selectedTempleId,
                statDate: this.darshanForm.statDate,
                visitorCount: Number(this.darshanForm.visitorCount || 0),
                darshanSlot: this.darshanForm.darshanSlot,
                notes: this.darshanForm.notes
            });
            this.dispatchEvent(new ShowToastEvent({ title: 'Logged', message: 'Anonymous darshan visitor stat recorded.', variant: 'success' }));
            this.showDarshanModal = false;
            await this.loadDashboard();
        } catch (err) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Error', message: err?.body?.message || 'Save failed', variant: 'error' }));
        } finally {
            this.isSaving = false;
        }
    }

    handleOpenRecord() {
        if (!this.selectedTempleId) return;
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: this.selectedTempleId, objectApiName: 'Account', actionName: 'view' }
        });
    }

    handleDevoteeAction(event) {
        const row = event.detail.row;
        if (row?.Id) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: row.Id, objectApiName: 'Contact', actionName: 'view' }
            });
        }
    }
}
