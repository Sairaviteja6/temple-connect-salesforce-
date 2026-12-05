import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import getExpenses from '@salesforce/apex/ExpenseService.getExpenses';
import recordExpense from '@salesforce/apex/ExpenseService.recordExpense';
import updateExpenseStatus from '@salesforce/apex/ExpenseService.updateExpenseStatus';
import getCurrentUserContext from '@salesforce/apex/DevoteeService.getCurrentUserContext';

const CATEGORIES = [
    'Pooja Samagri', 'Annadanam / Prasadam', 'Utilities', 'Maintenance',
    'Staff / Honorarium', 'Event Expenses', 'Inventory Purchase', 'Administrative', 'Other'
];
const PAYMENT_MODES = ['Cash', 'Bank Transfer', 'UPI', 'Cheque'];

const COLUMNS = [
    { label: 'Expense #', fieldName: 'Name', initialWidth: 115 },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Category', fieldName: 'Expense_Category__c' },
    { label: 'Vendor', fieldName: 'Vendor_Name__c' },
    { label: 'Date', fieldName: 'Expense_Date__c', type: 'date', initialWidth: 115 },
    { label: 'Amount', fieldName: 'Amount__c', type: 'currency', typeAttributes: { currencyCode: 'INR' }, initialWidth: 125 },
    { label: 'Status', fieldName: 'Approval_Status__c', initialWidth: 115 },
    {
        type: 'action',
        typeAttributes: {
            rowActions: [
                { label: 'Submit', name: 'submit' },
                { label: 'Approve', name: 'approve' },
                { label: 'Reject', name: 'reject' },
                { label: 'Mark Paid', name: 'paid' },
                { label: 'Open Record', name: 'view' }
            ]
        }
    }
];

export default class ExpenseManagement extends NavigationMixin(LightningElement) {
    columns = COLUMNS;
    temples = [];
    expenses = [];
    userContext;

    templeFilter = 'ALL';
    categoryFilter = 'ALL';
    isLoading = true;
    isSaving = false;
    showCreateModal = false;
    form = this.blankForm();

    @wire(getCurrentUserContext)
    wiredCtx({ data }) {
        if (data) this.userContext = data;
    }

    @wire(getAccessibleTemples, { peethamId: null })
    wiredTemples({ data }) {
        if (data) {
            this.temples = data;
            if (!this.form.templeId && data.length > 0) {
                this.form = { ...this.form, templeId: data[0].id };
            }
        }
    }

    connectedCallback() {
        this.loadExpenses();
    }

    blankForm() {
        return {
            templeId: '',
            category: 'Pooja Samagri',
            expenseDate: new Date().toISOString().slice(0, 10),
            amount: '',
            paymentMode: 'Cash',
            vendorName: '',
            invoiceReference: '',
            description: ''
        };
    }

    get canManageFinancials() {
        return Boolean(this.userContext?.canManageFinancials);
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

    get categoryFilterOptions() {
        return [{ label: 'All Categories', value: 'ALL' }, ...this.categoryOptions];
    }

    get paymentModeOptions() {
        return PAYMENT_MODES.map((m) => ({ label: m, value: m }));
    }

    get hasExpenses() {
        return this.expenses.length > 0;
    }

    get expenseRows() {
        return this.expenses.map((e) => ({
            ...e,
            templeName: e.Temple__r?.Name || ''
        }));
    }

    async loadExpenses() {
        this.isLoading = true;
        try {
            const tId = this.templeFilter === 'ALL' ? null : this.templeFilter;
            this.expenses = await getExpenses({ templeId: tId, category: this.categoryFilter });
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    handleTempleFilterChange(event) {
        this.templeFilter = event.detail.value;
        this.loadExpenses();
    }

    handleCategoryFilterChange(event) {
        this.categoryFilter = event.detail.value;
        this.loadExpenses();
    }

    openCreateModal() {
        const defaultTemple = this.templeFilter !== 'ALL' ? this.templeFilter : (this.temples[0]?.id || '');
        this.form = { ...this.blankForm(), templeId: defaultTemple };
        this.showCreateModal = true;
    }

    closeModal() {
        this.showCreateModal = false;
    }

    handleFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.form = { ...this.form, [field]: event.detail.value };
    }

    handleSaveDraft() {
        return this.saveExpenseWithStatus('Draft');
    }

    handleSaveExpense() {
        return this.saveExpenseWithStatus('Submitted');
    }

    async saveExpenseWithStatus(approvalStatus) {
        if (!this.form.templeId || !this.form.amount || Number(this.form.amount) <= 0) {
            this.showToast('Validation', 'Temple and positive Amount are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await recordExpense({
                input: {
                    ...this.form,
                    amount: Number(this.form.amount),
                    approvalStatus
                }
            });
            this.showToast('Success', `Expense saved as ${approvalStatus}.`, 'success');
            this.showCreateModal = false;
            await this.loadExpenses();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleRowAction(event) {
        const action = event.detail.action.name;
        const row = event.detail.row;
        const statusMap = {
            submit: 'Submitted',
            approve: 'Approved',
            reject: 'Rejected',
            paid: 'Paid'
        };
        if (statusMap[action]) {
            try {
                const newStatus = statusMap[action];
                await updateExpenseStatus({
                    expenseId: row.Id,
                    newStatus
                });
                this.showToast('Updated', `Expense marked ${newStatus}.`, 'success');
                await this.loadExpenses();
            } catch (err) {
                this.showToast('Error', this.extractError(err), 'error');
            }
        } else if (action === 'view') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: row.Id, objectApiName: 'Expense__c', actionName: 'view' }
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
