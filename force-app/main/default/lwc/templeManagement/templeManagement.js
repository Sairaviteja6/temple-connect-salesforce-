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
import getOrganizationRelationships from '@salesforce/apex/TempleService.getOrganizationRelationships';
import linkOrganizationRelationship from '@salesforce/apex/TempleService.linkOrganizationRelationship';
import getCurrentUserContext from '@salesforce/apex/DevoteeService.getCurrentUserContext';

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

const COLUMNS = [
    { label: 'Code', fieldName: 'templeCode' },
    { label: 'Temple / Branch', fieldName: 'name' },
    { label: 'Parent Organization', fieldName: 'parentPeethamName' },
    { label: 'Relationship', fieldName: 'relationshipType' },
    { label: 'Location', fieldName: 'locationLabel' },
    { label: 'Verification', fieldName: 'verificationStatus' },
    { label: 'Devotees', fieldName: 'activeMemberCount', type: 'number' },
    {
        type: 'action',
        typeAttributes: {
            rowActions: [
                { label: 'View Record', name: 'view' },
                { label: 'Edit Details', name: 'edit' }
            ]
        }
    }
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

const REL_COLUMNS = [
    { label: 'Rel #', fieldName: 'Name' },
    { label: 'Managing Organization', fieldName: 'orgName' },
    { label: 'Institution', fieldName: 'instName' },
    { label: 'Relationship Type', fieldName: 'Relationship_Type__c' },
    { label: 'Verification', fieldName: 'Verification_Status__c' },
    { label: 'Active', fieldName: 'Is_Active__c', type: 'boolean' }
];

export default class TempleManagement extends NavigationMixin(LightningElement) {
    columns = COLUMNS;
    orgColumns = ORG_COLUMNS;
    relColumns = REL_COLUMNS;
    temples = [];
    peethams = [];
    relationships = [];
    users = [];
    userContext;
    wiredTemplesResult;
    wiredPeethamsResult;
    wiredRelsResult;

    searchTerm = '';
    statusFilter = 'ALL';
    isLoading = true;
    isSaving = false;

    showOrgModal = false;
    showCreateModal = false;
    showEditModal = false;
    showRelModal = false;
    newOrg = this.blankOrg();
    newTemple = this.blankTemple();
    newRel = { organizationId: '', institutionId: '', relationshipType: 'Affiliated', verificationStatus: 'Verified', sourceUrl: '' };
    editTemple = {};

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

    @wire(getOrganizationRelationships, { organizationId: null, institutionId: null })
    wiredRelationships(result) {
        this.wiredRelsResult = result;
        if (result.data) this.relationships = result.data;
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
    get relationshipRows() {
        return (this.relationships || []).map((r) => ({
            ...r,
            orgName: r.Organization__r?.Name || '',
            instName: r.Institution__r?.Name || ''
        }));
    }
    get hasRelationships() {
        return this.relationships.length > 0;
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

    openRelModal() {
        this.newRel = {
            organizationId: this.peethams[0]?.Id || '',
            institutionId: this.temples[0]?.id || '',
            relationshipType: 'Affiliated',
            verificationStatus: 'Verified',
            sourceUrl: ''
        };
        this.showRelModal = true;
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
        if (actionName === 'view') {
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
        this.showRelModal = false;
    }

    handleOrgFieldChange(event) {
        const field = event.currentTarget.dataset.field;
        this.newOrg = { ...this.newOrg, [field]: event.detail.value };
    }
    handleRelFieldChange(event) {
        const field = event.currentTarget.dataset.field;
        this.newRel = { ...this.newRel, [field]: event.detail.value };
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
            await createTempleWithClassification({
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
            this.showToast('Success', `${this.newTemple.name} has been registered.`, 'success');
            this.showCreateModal = false;
            await Promise.all([refreshApex(this.wiredTemplesResult), refreshApex(this.wiredRelsResult)]);
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleCreateRel() {
        if (!this.newRel.organizationId || !this.newRel.institutionId) {
            this.showToast('Validation', 'Managing Organization and Institution are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await linkOrganizationRelationship(this.newRel);
            this.showToast('Linked', 'Organization relationship saved.', 'success');
            this.showRelModal = false;
            await Promise.all([refreshApex(this.wiredTemplesResult), refreshApex(this.wiredRelsResult)]);
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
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
