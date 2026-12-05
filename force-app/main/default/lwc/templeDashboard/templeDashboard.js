import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import getTempleDashboardMetrics from '@salesforce/apex/TempleService.getTempleDashboardMetrics';
import getFinancialSummary from '@salesforce/apex/DonationService.getFinancialSummary';
import getCurrentUserContext from '@salesforce/apex/TempleService.getCurrentUserContext';
import getInternalUsers from '@salesforce/apex/TempleService.getInternalUsers';
import assignEmployeeToTemple from '@salesforce/apex/TempleService.assignEmployeeToTemple';
import syncAndVerifyTempleAccess from '@salesforce/apex/TempleService.syncAndVerifyTempleAccess';

const PERMISSION_SET_OPTIONS = [
    { label: 'Temple Admin (Full Temple Management)', value: 'TC_Temple_Admin' },
    { label: 'Temple Accountant (Donations, Receipts, Expenses)', value: 'TC_Temple_Accountant' },
    { label: 'Seva Coordinator (Sevas & Bookings)', value: 'TC_Seva_Coordinator' },
    { label: 'Inventory Manager (Stock & Prasadam)', value: 'TC_Inventory_Manager' },
    { label: 'Temple Staff / Volunteer', value: 'TC_Temple_Staff_Volunteer' }
];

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

export default class TempleDashboard extends NavigationMixin(LightningElement) {
    devoteeColumns = DEVOTEE_COLUMNS;
    _templeId;
    selectedTempleId;
    templeOptions = [];
    templeData;
    finSummary = { totalDonations: 0, totalSevaFees: 0, totalPrasadamSales: 0, totalExpenses: 0, netBalance: 0 };
    errorMessage;
    isLoading = true;
    isSaving = false;
    userContext;
    users = [];
    showProvisionModal = false;
    provisionForm = { userId: '', permissionSetNames: ['TC_Temple_Staff_Volunteer'] };

    @wire(getCurrentUserContext)
    wiredCtx({ data }) {
        if (data) this.userContext = data;
    }

    @wire(getInternalUsers)
    wiredUsers({ data }) {
        if (data) this.users = data;
    }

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

    async loadDashboard() {
        if (!this.selectedTempleId) {
            this.isLoading = false;
            return;
        }
        this.isLoading = true;
        this.errorMessage = undefined;
        try {
            const [tData, fSum] = await Promise.all([
                getTempleDashboardMetrics({ templeId: this.selectedTempleId }),
                getFinancialSummary({ templeId: this.selectedTempleId })
            ]);
            this.templeData = tData;
            this.finSummary = fSum;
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

    get canProvisionEmployees() {
        return Boolean(!this.userContext?.canManageTemples && this.userContext?.canManageDevotees && this.userContext?.canManageFinancials);
    }

    get employeeUserOptions() {
        return (this.users || []).map((u) => ({ label: u.name, value: u.id }));
    }

    get permissionSetOptions() {
        return PERMISSION_SET_OPTIONS;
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

    get sevaAndPrasadamRevenue() {
        return Number(this.finSummary?.totalSevaFees || 0) + Number(this.finSummary?.totalPrasadamSales || 0);
    }

    get hasRecentDevotees() {
        return Boolean(this.templeData?.recentDevotees?.length);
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

    openProvisionModal() {
        this.provisionForm = {
            userId: this.users[0]?.id || '',
            permissionSetNames: ['TC_Temple_Staff_Volunteer']
        };
        this.showProvisionModal = true;
    }

    closeProvisionModal() {
        this.showProvisionModal = false;
    }

    handleProvisionFieldChange(event) {
        const field = event.currentTarget.dataset.field;
        this.provisionForm = { ...this.provisionForm, [field]: event.detail.value };
    }

    async handleProvisionEmployee() {
        if (!this.selectedTempleId || !this.provisionForm.userId || !this.provisionForm.permissionSetNames?.length) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Validation', message: 'User and at least one Permission Set are required.', variant: 'warning' }));
            return;
        }
        this.isSaving = true;
        try {
            const res = await assignEmployeeToTemple({
                templeId: this.selectedTempleId,
                userId: this.provisionForm.userId,
                permissionSetNames: this.provisionForm.permissionSetNames
            });
            const verified = await syncAndVerifyTempleAccess({
                templeId: this.selectedTempleId,
                userId: this.provisionForm.userId
            });
            this.dispatchEvent(new ShowToastEvent({
                title: 'Employee Provisioned',
                message: `Assigned to ${res.groupDeveloperName}. Access verified: ${verified}.`,
                variant: 'success'
            }));
            this.showProvisionModal = false;
        } catch (err) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Provisioning Error',
                message: err?.body?.message || err?.message || 'Unable to provision employee.',
                variant: 'error'
            }));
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
