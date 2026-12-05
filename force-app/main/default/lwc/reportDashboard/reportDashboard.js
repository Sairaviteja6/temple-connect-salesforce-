import { LightningElement, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getPeethams from '@salesforce/apex/TempleService.getPeethams';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import getConsolidatedAnalyticsFiltered from '@salesforce/apex/AnalyticsController.getConsolidatedAnalyticsFiltered';
import getIncomeExpenditureStatementByOrg from '@salesforce/apex/DonationService.getIncomeExpenditureStatementByOrg';
import getAnnouncements from '@salesforce/apex/AnnouncementService.getAnnouncements';
import createAnnouncement from '@salesforce/apex/AnnouncementService.createAnnouncement';

const BREAKDOWN_COLUMNS = [
    { label: 'Code', fieldName: 'templeCode' },
    { label: 'Temple / Branch', fieldName: 'templeName' },
    { label: 'Parent Organization', fieldName: 'parentOrgName' },
    { label: 'Donations', fieldName: 'donations', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Seva Fees', fieldName: 'sevaRevenue', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Prasadam Sales', fieldName: 'prasadamSales', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Expenses', fieldName: 'expenses', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Net Surplus', fieldName: 'netBalance', type: 'currency', typeAttributes: { currencyCode: 'INR' } },
    { label: 'Sevas', fieldName: 'sevaBookings', type: 'number' },
    { label: 'Low Stock', fieldName: 'lowStockItems', type: 'number' }
];

const STMT_COLUMNS = [
    { label: 'Category / Purpose', fieldName: 'label' },
    { label: 'Transactions', fieldName: 'recordCount', type: 'number' },
    { label: 'Amount', fieldName: 'amount', type: 'currency', typeAttributes: { currencyCode: 'INR' } }
];

const ANN_COLUMNS = [
    { label: 'Title', fieldName: 'Name' },
    { label: 'Scope', fieldName: 'Scope__c' },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Category', fieldName: 'Category__c' },
    { label: 'Status', fieldName: 'Status__c' },
    { label: 'Publish Date', fieldName: 'Publish_Date__c', type: 'date' }
];

export default class ReportDashboard extends LightningElement {
    breakdownColumns = BREAKDOWN_COLUMNS;
    stmtColumns = STMT_COLUMNS;
    announcementColumns = ANN_COLUMNS;

    organizations = [];
    selectedOrgId = '';
    selectedDatePreset = 'ALL';
    temples = [];
    analytics;
    statement;
    announcements = [];
    showAnnModal = false;
    isLoading = false;
    isSaving = false;
    errorMessage = '';
    annForm = this.blankAnnForm();

    @wire(getPeethams)
    wiredOrganizations({ data }) {
        if (data) this.organizations = data;
    }

    @wire(getAccessibleTemples, { peethamId: null })
    wiredTemples({ data }) {
        if (data) this.temples = data;
    }

    get organizationOptions() {
        const opts = [{ label: 'All Organizations (Consolidated)', value: '' }];
        (this.organizations || []).forEach((o) => {
            opts.push({
                label: o.Organization_Type__c ? `${o.Name} (${o.Organization_Type__c})` : o.Name,
                value: o.Id
            });
        });
        return opts;
    }

    get datePresetOptions() {
        return [
            { label: 'All Time', value: 'ALL' },
            { label: 'Today', value: 'TODAY' },
            { label: 'This Week', value: 'THIS_WEEK' },
            { label: 'This Month', value: 'THIS_MONTH' },
            { label: 'This Financial Year', value: 'THIS_FY' }
        ];
    }

    handleOrgChange(event) {
        this.selectedOrgId = event.detail.value;
        this.loadData();
    }

    handleDatePresetChange(event) {
        this.selectedDatePreset = event.detail.value;
        this.loadData();
    }

    computePresetStartDate() {
        const now = new Date();
        const pad = (n) => String(n).padStart(2, '0');
        const fmt = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
        if (this.selectedDatePreset === 'TODAY') {
            return fmt(now);
        }
        if (this.selectedDatePreset === 'THIS_WEEK') {
            const start = new Date(now);
            start.setDate(now.getDate() - now.getDay());
            return fmt(start);
        }
        if (this.selectedDatePreset === 'THIS_MONTH') {
            return fmt(new Date(now.getFullYear(), now.getMonth(), 1));
        }
        if (this.selectedDatePreset === 'THIS_FY') {
            const fyYear = now.getMonth() >= 3 ? now.getFullYear() : now.getFullYear() - 1;
            return fmt(new Date(fyYear, 3, 1));
        }
        return null;
    }

    connectedCallback() {
        this.loadData();
    }

    blankAnnForm() {
        return {
            title: '',
            scope: 'Peetham-Wide',
            templeId: '',
            category: 'Festival',
            messageBody: '',
            publishNow: true,
            sendEmailNotification: false
        };
    }

    get templeOptions() {
        return (this.temples || []).map((t) => ({ label: `${t.name} (${t.templeCode})`, value: t.id }));
    }

    get scopeOptions() {
        return [
            { label: 'Peetham-Wide', value: 'Peetham-Wide' },
            { label: 'Temple-Specific', value: 'Temple-Specific' }
        ];
    }

    get categoryOptions() {
        return ['Festival', 'Seva Update', 'General Notice', 'Urgent Alert'].map((c) => ({ label: c, value: c }));
    }

    get isTempleScope() {
        return this.annForm.scope === 'Temple-Specific';
    }

    get hasBreakdown() {
        return Boolean(this.analytics?.templeBreakdown?.length);
    }

    get hasAnnouncements() {
        return this.announcements.length > 0;
    }

    get announcementRows() {
        return this.announcements.map((a) => ({
            ...a,
            templeName: a.Scope__c === 'Peetham-Wide' ? 'All Temples' : (a.Temple__r?.Name || '')
        }));
    }

    async loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        try {
            const orgId = this.selectedOrgId || null;
            const startDate = this.computePresetStartDate();
            const [analyticsRes, stmtRes, annRes] = await Promise.all([
                getConsolidatedAnalyticsFiltered({ organizationId: orgId, datePreset: this.selectedDatePreset }),
                getIncomeExpenditureStatementByOrg({ organizationId: orgId, templeId: null, startDate, endDate: null }),
                getAnnouncements({ templeId: null })
            ]);
            this.analytics = analyticsRes;
            this.statement = stmtRes;
            this.announcements = annRes;
        } catch (err) {
            this.errorMessage = this.extractError(err);
            this.showToast('Error', this.errorMessage, 'error');
        } finally {
            this.isLoading = false;
        }
    }

    handleExportStatement() {
        if (!this.statement) return;
        const lines = ['Type,Category,Transactions,Amount_INR'];
        (this.statement.incomeByPurpose || []).forEach((r) => lines.push(`Income,${r.label},${r.recordCount},${r.amount}`));
        (this.statement.expenseByCategory || []).forEach((r) => lines.push(`Expense,${r.label},${r.recordCount},${r.amount}`));
        lines.push(`Summary,Net Surplus,,${this.statement.netSurplus}`);
        const link = document.createElement('a');
        link.href = 'data:text/csv;charset=utf-8,' + encodeURIComponent(lines.join('\n'));
        link.download = 'temple_connect_income_expenditure.csv';
        link.click();
    }

    openAnnModal() {
        this.annForm = { ...this.blankAnnForm(), templeId: this.temples[0]?.id || '' };
        this.showAnnModal = true;
    }

    closeModal() {
        this.showAnnModal = false;
    }

    handleAnnFormChange(event) {
        const f = event.currentTarget.dataset.field;
        this.annForm = { ...this.annForm, [f]: event.detail.value };
    }

    handleAnnCheckbox(event) {
        const f = event.currentTarget.dataset.field;
        this.annForm = { ...this.annForm, [f]: event.detail.checked };
    }

    async handleSaveAnn() {
        if (!this.annForm.title || !this.annForm.messageBody) {
            this.showToast('Validation', 'Title and Message Body are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await createAnnouncement({
                title: this.annForm.title,
                scope: this.annForm.scope,
                templeId: this.annForm.scope === 'Temple-Specific' ? this.annForm.templeId : null,
                category: this.annForm.category,
                messageBody: this.annForm.messageBody,
                publishNow: this.annForm.publishNow,
                sendEmailNotification: this.annForm.sendEmailNotification
            });
            this.showToast('Saved', 'Announcement saved.', 'success');
            this.showAnnModal = false;
            await this.loadData();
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
