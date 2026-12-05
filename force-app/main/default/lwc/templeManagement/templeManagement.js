import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import getPeethams from '@salesforce/apex/TempleService.getPeethams';
import getInternalUsers from '@salesforce/apex/TempleService.getInternalUsers';
import createTempleWithClassification from '@salesforce/apex/TempleService.createTempleWithClassification';
import createParentOrganization from '@salesforce/apex/TempleService.createParentOrganization';
import updateTempleDetails from '@salesforce/apex/TempleService.updateTempleDetails';
import ensureTempleSharingGroup from '@salesforce/apex/TempleService.ensureTempleSharingGroup';
import assignEmployeeToTemple from '@salesforce/apex/TempleService.assignEmployeeToTemple';
import syncAndVerifyTempleAccess from '@salesforce/apex/TempleService.syncAndVerifyTempleAccess';
import getCurrentUserContext from '@salesforce/apex/TempleService.getCurrentUserContext';

const PERMISSION_SET_OPTIONS = [
    { label: 'Temple Admin (Full Temple Management)', value: 'TC_Temple_Admin' },
    { label: 'Temple Accountant (Donations, Receipts, Expenses)', value: 'TC_Temple_Accountant' },
    { label: 'Seva Coordinator (Sevas & Bookings)', value: 'TC_Seva_Coordinator' },
    { label: 'Inventory Manager (Stock & Prasadam)', value: 'TC_Inventory_Manager' },
    { label: 'Temple Staff / Volunteer', value: 'TC_Temple_Staff_Volunteer' }
];

const STATUS_OPTIONS = [
    { label: 'Active', value: 'Active' },
    { label: 'Inactive', value: 'Inactive' },
    { label: 'Under Maintenance', value: 'Under Maintenance' },
    { label: 'Upcoming', value: 'Upcoming' }
];
const ORG_TYPE_OPTIONS = ['Peetham', 'Matha', 'Endowment Department', 'Temple Trust'].map((v) => ({ label: v, value: v }));
const INST_TYPE_OPTIONS = ['Temple', 'Matha Institution', 'Branch / Centre', 'Pathashala', 'Other'].map((v) => ({ label: v, value: v }));
const REL_OPTIONS = ['Managed', 'Affiliated', 'Supported', 'Branch / Centre', 'Historically Associated', 'Independent'].map((v) => ({ label: v, value: v }));
const REL_JUNCTION_OPTIONS = ['Managed', 'Affiliated', 'Supported', 'Branch / Centre', 'Historically Associated'].map((v) => ({ label: v, value: v }));
const VERIF_OPTIONS = ['Verified', 'Unverified', 'Pending Verification'].map((v) => ({ label: v, value: v }));

const BASE_COLUMNS = [
    { label: 'Code', fieldName: 'templeCode' },
    { label: 'Temple / Branch', fieldName: 'name' },
    { label: 'Parent Organization', fieldName: 'parentPeethamName' },
    { label: 'Relationship', fieldName: 'relationshipType' },
    { label: 'Location', fieldName: 'locationLabel' },
    { label: 'Verification', fieldName: 'verificationStatus' }
];

const ORG_COLUMNS = [
    { label: 'Code', fieldName: 'Temple_Code__c' },
    { label: 'Organization Name', fieldName: 'Name' },
    { label: 'Type', fieldName: 'Organization_Type__c' },
    { label: 'Headquarters', fieldName: 'hqLabel' },
    { label: 'Published Scale', fieldName: 'Published_Scale_Note__c' },
    { label: 'Verification', fieldName: 'Verification_Status__c' },
    { type: 'button', typeAttributes: { label: 'Open', name: 'view', variant: 'base' } }
];

export default class TempleManagement extends NavigationMixin(LightningElement) {
    orgColumns = ORG_COLUMNS;
    temples = [];
    peethams = [];
    users = [];
    userContext;
    wiredTemplesResult;
    wiredPeethamsResult;

    searchTerm = '';
    statusFilter = 'ALL';
    isLoading = true;
    isSaving = false;

    showOrgModal = false;
    showCreateModal = false;
    showEditModal = false;
    showProvisionModal = false;
    newOrg = this.blankOrg();
    newTemple = this.blankTemple();
    editTemple = {};
    provisionForm = { templeId: '', templeName: '', userId: '', permissionSetNames: ['TC_Temple_Admin'] };

    @wire(getCurrentUserContext)
    wiredContext({ data }) {
        if (data) this.userContext = data;
    }

    @wire(getPeethams)
    wiredPeethams(result) {
        this.wiredPeethamsResult = result;
        if (result.data) this.peethams = result.data;
    }

    @wire(getInternalUsers)
    wiredUsers({ data }) {
        if (data) this.users = data;
    }

    @wire(getAccessibleTemples, { peethamId: null })
    wiredTemples(result) {
        this.wiredTemplesResult = result;
        this.isLoading = false;
        if (result.data) {
            this.temples = result.data;
        } else if (result.error) {
            this.showToast('Error', this.extractError(result.error), 'error');
        }
    }

    blankOrg() {
        return { name: '', orgCode: '', organizationType: 'Peetham', city: '', state: '', publishedScaleNote: '', sourceUrl: '' };
    }

    blankTemple() {
        return {
            name: '',
            templeCode: '',
            parentPeethamId: this.peethams?.length ? this.peethams[0].Id : '',
            presidingDeity: '',
            operationalStatus: 'Active',
            institutionType: 'Temple',
            relationshipType: 'Affiliated',
            verificationStatus: 'Verified',
            city: '',
            state: '',
            sourceUrl: '',
            primaryAdminId: ''
        };
    }

    get canManageTemples() {
        return Boolean(this.userContext?.canManageTemples);
    }
    get canProvisionEmployees() {
        return Boolean(!this.userContext?.canManageTemples && this.userContext?.canManageDevotees && this.userContext?.canManageFinancials);
    }
    get columns() {
        const actions = [];
        if (this.canProvisionEmployees) {
            actions.push({ label: 'Provision Employee', name: 'provision' });
        }
        actions.push({ label: 'View Record', name: 'view' });
        if (this.canManageTemples) {
            actions.push({ label: 'Edit Details', name: 'edit' });
        }
        return [
            ...BASE_COLUMNS,
            { type: 'action', typeAttributes: { rowActions: actions } }
        ];
    }
    get statusOptions() {
        return STATUS_OPTIONS;
    }
    get statusFilterOptions() {
        return [{ label: 'All Statuses', value: 'ALL' }, ...STATUS_OPTIONS];
    }
    get orgTypeOptions() {
        return ORG_TYPE_OPTIONS;
    }
    get institutionTypeOptions() {
        return INST_TYPE_OPTIONS;
    }
    get relationshipOptions() {
        return REL_OPTIONS;
    }
    get relJunctionOptions() {
        return REL_JUNCTION_OPTIONS;
    }
    get verificationOptions() {
        return VERIF_OPTIONS;
    }
    get peethamOptions() {
        return (this.peethams || []).map((p) => ({ label: `${p.Name} (${p.Organization_Type__c || ''})`, value: p.Id }));
    }
    get templeSelectOptions() {
        return (this.temples || []).map((t) => ({ label: `${t.name} (${t.templeCode})`, value: t.id }));
    }
    get permissionSetOptions() {
        return PERMISSION_SET_OPTIONS;
    }
    get employeeUserOptions() {
        return (this.users || []).map((u) => ({ label: u.name, value: u.id }));
    }
    get userOptions() {
        return [{ label: '-- Unassigned --', value: '' }, ...(this.users || []).map((u) => ({ label: u.name, value: u.id }))];
    }

    get parentOrgRows() {
        return (this.peethams || []).map((p) => ({
            ...p,
            hqLabel: [p.BillingCity, p.BillingState].filter(Boolean).join(', ') || 'India'
        }));
    }

    get filteredTemples() {
        const q = (this.searchTerm || '').trim().toLowerCase();
        return (this.temples || [])
            .filter((t) => {
                if (this.statusFilter !== 'ALL' && t.operationalStatus !== this.statusFilter) return false;
                if (!q) return true;
                return [t.name, t.templeCode, t.parentPeethamName, t.presidingDeity, t.city, t.state]
                    .filter(Boolean)
                    .some((val) => val.toLowerCase().includes(q));
            })
            .map((t) => ({
                ...t,
                locationLabel: [t.city, t.state].filter(Boolean).join(', ') || 'India'
            }));
    }

    get hasFilteredTemples() {
        return this.filteredTemples.length > 0;
    }

    handleSearchChange(event) {
        this.searchTerm = event.detail.value;
    }
    handleStatusFilterChange(event) {
        this.statusFilter = event.detail.value;
    }

    openOrgModal() {
        this.newOrg = this.blankOrg();
        this.showOrgModal = true;
    }

    openProvisionModal(row) {
        const defaultTempleId = row?.id || this.temples[0]?.id || '';
        const foundTemple = (this.temples || []).find((t) => t.id === defaultTempleId);
        this.provisionForm = {
            templeId: defaultTempleId,
            templeName: foundTemple?.name || '',
            userId: this.users[0]?.id || '',
            permissionSetNames: ['TC_Temple_Admin']
        };
        this.showProvisionModal = true;
    }

    openCreateModal() {
        this.newTemple = this.blankTemple();
        if (!this.newTemple.parentPeethamId && this.peethams.length > 0) {
            this.newTemple.parentPeethamId = this.peethams[0].Id;
        }
        this.showCreateModal = true;
    }

    handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        if (actionName === 'provision') {
            this.openProvisionModal(row);
        } else if (actionName === 'view') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: row.id, objectApiName: 'Account', actionName: 'view' }
            });
        } else if (actionName === 'edit') {
            if (!this.canManageTemples) {
                this.showToast('Access Restricted', 'You do not have permission to edit Temple details.', 'warning');
                return;
            }
            this.editTemple = {
                id: row.id,
                name: row.name,
                operationalStatus: row.operationalStatus || 'Active',
                presidingDeity: row.presidingDeity || '',
                dailyDarshanTimings: row.dailyDarshanTimings || '',
                primaryAdminId: row.primaryAdminId || ''
            };
            this.showEditModal = true;
        }
    }

    handleOrgRowAction(event) {
        if (event.detail.row?.Id) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: event.detail.row.Id, objectApiName: 'Account', actionName: 'view' }
            });
        }
    }

    closeModals() {
        this.showOrgModal = false;
        this.showCreateModal = false;
        this.showEditModal = false;
        this.showProvisionModal = false;
    }

    handleOrgFieldChange(event) {
        const field = event.currentTarget.dataset.field;
        this.newOrg = { ...this.newOrg, [field]: event.detail.value };
    }
    handleProvisionFieldChange(event) {
        const field = event.currentTarget.dataset.field;
        const value = event.detail.value;
        const updated = { ...this.provisionForm, [field]: value };
        if (field === 'templeId') {
            const t = (this.temples || []).find((x) => x.id === value);
            updated.templeName = t?.name || '';
        }
        this.provisionForm = updated;
    }
    handleCreateFieldChange(event) {
        const field = event.currentTarget.dataset.field;
        this.newTemple = { ...this.newTemple, [field]: event.detail.value };
    }
    handleEditFieldChange(event) {
        const field = event.currentTarget.dataset.field;
        this.editTemple = { ...this.editTemple, [field]: event.detail.value };
    }

    async handleCreateOrg() {
        if (!this.newOrg.name || !this.newOrg.orgCode) {
            this.showToast('Validation', 'Organization Name and Code are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await createParentOrganization(this.newOrg);
            this.showToast('Success', `${this.newOrg.name} registered.`, 'success');
            this.showOrgModal = false;
            await refreshApex(this.wiredPeethamsResult);
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleCreateTemple() {
        if (!this.newTemple.name || !this.newTemple.templeCode || (!this.newTemple.parentPeethamId && this.newTemple.relationshipType !== 'Independent')) {
            this.showToast('Validation', 'Name, Code, and Managing Organization (unless Independent) are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            const templeId = await createTempleWithClassification({
                name: this.newTemple.name,
                templeCode: this.newTemple.templeCode,
                parentPeethamId: this.newTemple.relationshipType === 'Independent' ? null : this.newTemple.parentPeethamId,
                presidingDeity: this.newTemple.presidingDeity,
                operationalStatus: this.newTemple.operationalStatus,
                organizationType: this.newTemple.institutionType || 'Temple',
                relationshipType: this.newTemple.relationshipType,
                verificationStatus: this.newTemple.verificationStatus,
                city: this.newTemple.city,
                state: this.newTemple.state,
                sourceUrl: this.newTemple.sourceUrl,
                primaryEmail: null,
                primaryPhone: null,
                primaryAdminId: this.newTemple.primaryAdminId || null
            });
            await ensureTempleSharingGroup({ templeId });
            this.showToast('Success', `${this.newTemple.name} registered and sharing group initialized.`, 'success');
            this.showCreateModal = false;
            await refreshApex(this.wiredTemplesResult);
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleProvisionEmployee() {
        if (!this.provisionForm.templeId || !this.provisionForm.userId || !this.provisionForm.permissionSetNames?.length) {
            this.showToast('Validation', 'Temple, Employee User, and at least one Permission Set are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            const res = await assignEmployeeToTemple({
                templeId: this.provisionForm.templeId,
                userId: this.provisionForm.userId,
                permissionSetNames: this.provisionForm.permissionSetNames
            });
            const verified = await syncAndVerifyTempleAccess({
                templeId: this.provisionForm.templeId,
                userId: this.provisionForm.userId
            });
            this.showToast(
                'Employee Provisioned',
                `Group ${res.groupDeveloperName} & Permission Sets assigned. Access verified: ${verified}.`,
                'success'
            );
            this.showProvisionModal = false;
        } catch (err) {
            this.showToast('Provisioning Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleUpdateTemple() {
        this.isSaving = true;
        try {
            await updateTempleDetails({
                templeId: this.editTemple.id,
                operationalStatus: this.editTemple.operationalStatus,
                presidingDeity: this.editTemple.presidingDeity,
                dailyDarshanTimings: this.editTemple.dailyDarshanTimings,
                primaryAdminId: this.editTemple.primaryAdminId || null
            });
            this.showToast('Success', `${this.editTemple.name} updated.`, 'success');
            this.showEditModal = false;
            await refreshApex(this.wiredTemplesResult);
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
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
