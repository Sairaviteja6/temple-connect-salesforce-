import { LightningElement } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getOrganizationDashboardMetrics from '@salesforce/apex/TempleService.getOrganizationDashboardMetrics';
import getConsolidatedAnalyticsFiltered from '@salesforce/apex/AnalyticsController.getConsolidatedAnalyticsFiltered';

const COLUMNS = [
    { label: 'Code', fieldName: 'templeCode' },
    { label: 'Temple / Branch', fieldName: 'templeName' },
    { label: 'Parent Organization', fieldName: 'parentOrgName' },
    { label: 'Donations', fieldName: 'donations', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Seva Fees', fieldName: 'sevaRevenue', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Prasadam Sales', fieldName: 'prasadamSales', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Expenses', fieldName: 'expenses', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Net Surplus', fieldName: 'netBalance', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    {
        type: 'button',
        typeAttributes: { label: 'Open', name: 'view_record', variant: 'base' }
    }
];

const ORG_COLUMNS = [
    { label: 'Code', fieldName: 'Temple_Code__c' },
    { label: 'Organization Name', fieldName: 'Name' },
    { label: 'Type', fieldName: 'Organization_Type__c' },
    { label: 'HQ Location', fieldName: 'hqLocation' },
    { label: 'Published Scale / Directory Note', fieldName: 'Published_Scale_Note__c' },
    { label: 'Verification', fieldName: 'Verification_Status__c' },
    {
        type: 'button',
        typeAttributes: { label: 'Open', name: 'view_org', variant: 'base' }
    }
];

export default class PeethamDashboard extends NavigationMixin(LightningElement) {
    columns = COLUMNS;
    orgColumns = ORG_COLUMNS;
    selectedOrgId = 'ALL';
    selectedDatePreset = 'ALL';
    dashboard;
    analytics;
    errorMessage;
    isLoading = true;

    get datePresetOptions() {
        return [
            { label: 'All Time', value: 'ALL' },
            { label: 'Today', value: 'TODAY' },
            { label: 'This Week', value: 'THIS_WEEK' },
            { label: 'This Month', value: 'THIS_MONTH' },
            { label: 'This Financial Year', value: 'THIS_FY' }
        ];
    }

    connectedCallback() {
        this.loadData();
    }

    async loadData() {
        this.isLoading = true;
        this.errorMessage = undefined;
        try {
            const orgParam = this.selectedOrgId === 'ALL' ? null : this.selectedOrgId;
            const [dash, anal] = await Promise.all([
                getOrganizationDashboardMetrics({ organizationId: orgParam }),
                getConsolidatedAnalyticsFiltered({ organizationId: orgParam, datePreset: this.selectedDatePreset })
            ]);
            this.dashboard = dash;
            this.analytics = anal;
        } catch (err) {
            this.errorMessage = err?.body?.message || 'Unable to load executive console.';
        } finally {
            this.isLoading = false;
        }
    }

    get hasData() {
        return Boolean(this.dashboard && this.analytics);
    }

    get orgCount() {
        return this.dashboard?.peethams?.length || 0;
    }

    get totalSevaAndPrasadamRevenue() {
        return Number(this.analytics?.totalSevaRevenue || 0) + Number(this.analytics?.totalPrasadamSales || 0);
    }

    get organizationOptions() {
        const orgs = (this.dashboard?.peethams || []).map((o) => ({
            label: `${o.Name} (${o.Organization_Type__c || 'Organization'})`,
            value: o.Id
        }));
        return [{ label: 'All Religious Organizations & Endowment Boards', value: 'ALL' }, ...orgs];
    }

    get selectedOrg() {
        if (this.selectedOrgId === 'ALL') return null;
        return (this.dashboard?.peethams || []).find((o) => o.Id === this.selectedOrgId);
    }

    get selectedOrgTitle() {
        return this.selectedOrg ? this.selectedOrg.Name : 'Temple Connect — Multi-Organization Console';
    }

    get selectedOrgSubtitle() {
        if (this.selectedOrg) {
            return [
                this.selectedOrg.Organization_Type__c,
                this.selectedOrg.BillingCity,
                this.selectedOrg.BillingState,
                this.selectedOrg.Verification_Status__c
            ]
                .filter(Boolean)
                .join(' • ');
        }
        return 'Peethams • Mathas • State Endowment Departments • Temple Trusts';
    }

    get hasTemples() {
        return Boolean(this.analytics?.templeBreakdown?.length);
    }

    get templeMatrixRows() {
        return this.analytics?.templeBreakdown || [];
    }

    get organizationRows() {
        return (this.dashboard?.peethams || []).map((o) => ({
            ...o,
            hqLocation: [o.BillingCity, o.BillingState].filter(Boolean).join(', ') || 'India'
        }));
    }

    handleOrgChange(event) {
        this.selectedOrgId = event.detail.value;
        this.loadData();
    }

    handleDatePresetChange(event) {
        this.selectedDatePreset = event.detail.value;
        this.loadData();
    }

    handleRowAction(event) {
        if (event.detail.action.name === 'view_record' && event.detail.row?.templeId) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: event.detail.row.templeId, objectApiName: 'Account', actionName: 'view' }
            });
        }
    }

    handleOrgRowAction(event) {
        if (event.detail.action.name === 'view_org' && event.detail.row?.Id) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: event.detail.row.Id, objectApiName: 'Account', actionName: 'view' }
            });
        }
    }

    goToTemples() {
        this.navigateTab('TC_Temple_Management');
    }
    goToAnalytics() {
        this.navigateTab('TC_Analytics_Dashboard');
    }

    navigateTab(apiName) {
        this[NavigationMixin.Navigate]({
            type: 'standard__navItemPage',
            attributes: { apiName }
        });
    }

    handleRefresh() {
        this.loadData();
    }
}
