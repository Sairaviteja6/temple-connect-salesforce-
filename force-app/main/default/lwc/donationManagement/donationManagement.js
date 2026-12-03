import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import searchDevotees from '@salesforce/apex/DevoteeService.searchDevotees';
import getDonations from '@salesforce/apex/DonationService.getDonations';
import getFinancialSummary from '@salesforce/apex/DonationService.getFinancialSummary';
import recordDonationAndGenerateReceipt from '@salesforce/apex/DonationService.recordDonationAndGenerateReceipt';
import getReceiptDetails from '@salesforce/apex/DonationService.getReceiptDetails';
import confirmPaymentAndIssueReceipt from '@salesforce/apex/DonationService.confirmPaymentAndIssueReceipt';
import voidReceipt from '@salesforce/apex/DonationService.voidReceipt';
import getCurrentUserContext from '@salesforce/apex/DevoteeService.getCurrentUserContext';

const PAYMENT_MODES = ['Cash', 'UPI', 'Bank Transfer', 'Cheque', 'Online'];
const PURPOSES = ['General Hundi', 'Annadanam', 'Temple Construction', 'Festival', 'Vedic Education', 'Seva', 'Other'];

const COLUMNS = [
    { label: 'Donation #', fieldName: 'donationNumber', initialWidth: 120 },
    { label: 'Receipt #', fieldName: 'receiptNumber', initialWidth: 145 },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Donor', fieldName: 'donorName' },
    { label: 'Amount', fieldName: 'amount', type: 'currency', typeAttributes: { currencyCode: 'INR' }, initialWidth: 125 },
    { label: 'Mode', fieldName: 'paymentMode', initialWidth: 115 },
    { label: 'Purpose', fieldName: 'purpose', initialWidth: 140 },
    { label: 'Status', fieldName: 'status', initialWidth: 105 },
    { label: 'Date', fieldName: 'donationDate', type: 'date', initialWidth: 120 },
    {
        type: 'action',
        typeAttributes: {
            rowActions: [
                { label: 'Confirm Pending Payment', name: 'confirm_payment' },
                { label: 'View / Print Receipt', name: 'print_receipt' },
                { label: 'Download PDF Receipt', name: 'pdf_receipt' },
                { label: 'Void Receipt', name: 'void_receipt' },
                { label: 'Open Donation Record', name: 'view_record' }
            ]
        }
    }
];

export default class DonationManagement extends NavigationMixin(LightningElement) {
    columns = COLUMNS;
    temples = [];
    devotees = [];
    donations = [];
    summary;
    userContext;

    templeFilter = 'ALL';
    startDate = null;
    endDate = null;
    isLoading = true;
    isSaving = false;

    showRecordModal = false;
    showReceiptModal = false;
    showVoidModal = false;
    receiptData;
    voidTarget = {};
    voidReason = '';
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
        this.loadDevoteeOptions();
        this.loadData();
    }

    blankForm() {
        return {
            templeId: '',
            devoteeId: '',
            isAnonymous: false,
            amount: '',
            paymentMode: 'Cash',
            referenceNumber: '',
            purpose: 'General Hundi',
            initialStatus: 'Recorded',
            remarks: ''
        };
    }

    get initialStatusOptions() {
        return [
            { label: 'Recorded (Paid & Issue Receipt)', value: 'Recorded' },
            { label: 'Pending (Awaiting Gateway Confirmation)', value: 'Pending' }
        ];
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

    get devoteeOptions() {
        return (this.devotees || []).map((d) => ({ label: `${d.Name} (${d.Devotee_Code__c})`, value: d.Id }));
    }

    get paymentModeOptions() {
        return PAYMENT_MODES.map((m) => ({ label: m, value: m }));
    }

    get purposeOptions() {
        return PURPOSES.map((p) => ({ label: p, value: p }));
    }

    get hasDonations() {
        return this.donations.length > 0;
    }

    async loadDevoteeOptions() {
        try {
            this.devotees = await searchDevotees({ searchTerm: '', templeId: null });
        } catch (err) {
            // Non-blocking if user lacks Contact read
        }
    }

    async loadData() {
        this.isLoading = true;
        try {
            const tId = this.templeFilter === 'ALL' ? null : this.templeFilter;
            const [donList, finSummary] = await Promise.all([
                getDonations({ templeId: tId, startDate: this.startDate || null, endDate: this.endDate || null }),
                getFinancialSummary({ templeId: tId })
            ]);
            this.donations = donList;
            this.summary = finSummary;
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    handleTempleFilterChange(event) {
        this.templeFilter = event.detail.value;
        this.loadData();
    }

    handleStartDateChange(event) {
        this.startDate = event.detail.value;
    }

    handleEndDateChange(event) {
        this.endDate = event.detail.value;
    }

    openRecordModal() {
        const defaultTemple = this.templeFilter !== 'ALL' ? this.templeFilter : (this.temples[0]?.id || '');
        this.form = { ...this.blankForm(), templeId: defaultTemple };
        this.showRecordModal = true;
    }

    closeModals() {
        this.showRecordModal = false;
        this.showReceiptModal = false;
        this.showVoidModal = false;
    }

    handleFormChange(event) {
        const field = event.currentTarget.dataset.field;
        this.form = { ...this.form, [field]: event.detail.value };
    }

    handleAnonymousChange(event) {
        this.form = {
            ...this.form,
            isAnonymous: event.detail.checked,
            devoteeId: event.detail.checked ? '' : this.form.devoteeId
        };
    }

    async handleSaveDonation() {
        if (!this.form.templeId || !this.form.amount || Number(this.form.amount) <= 0) {
            this.showToast('Validation', 'Temple and positive Amount are required.', 'warning');
            return;
        }
        if (!this.form.isAnonymous && !this.form.devoteeId) {
            this.showToast('Validation', 'Select a Donor or mark as Anonymous / Hundi.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            const res = await recordDonationAndGenerateReceipt({
                input: {
                    ...this.form,
                    amount: Number(this.form.amount)
                }
            });
            const msg = res.receiptNumber
                ? `Donation ${res.donationNumber} recorded. Receipt: ${res.receiptNumber}`
                : `Donation ${res.donationNumber} logged as Pending Payment (no receipt issued yet).`;
            this.showToast('Saved', msg, 'success');
            this.showRecordModal = false;
            await this.loadData();
            if (res.receiptId) {
                this.receiptData = await getReceiptDetails({ receiptId: res.receiptId });
                this.showReceiptModal = true;
            }
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleRowAction(event) {
        const action = event.detail.action.name;
        const row = event.detail.row;
        if (action === 'confirm_payment') {
            if (row.status !== 'Pending' && row.status !== 'Initiated') {
                this.showToast('Already Settled', 'Only Pending or Initiated donations need payment confirmation.', 'info');
                return;
            }
            this.isSaving = true;
            try {
                const res = await confirmPaymentAndIssueReceipt({
                    donationId: row.id,
                    gatewayName: row.paymentMode,
                    gatewayTxId: row.referenceNumber || `CONF-${Date.now()}`,
                    paymentReference: row.referenceNumber || `CONF-${Date.now()}`
                });
                this.showToast('Payment Confirmed', `Receipt ${res.receiptNumber} issued.`, 'success');
                await this.loadData();
                this.receiptData = await getReceiptDetails({ receiptId: res.receiptId });
                this.showReceiptModal = true;
            } catch (err) {
                this.showToast('Error', this.extractError(err), 'error');
            } finally {
                this.isSaving = false;
            }
        } else if (action === 'print_receipt' && row.receiptId) {
            try {
                this.receiptData = await getReceiptDetails({ receiptId: row.receiptId });
                this.showReceiptModal = true;
            } catch (err) {
                this.showToast('Error', this.extractError(err), 'error');
            }
        } else if (action === 'pdf_receipt' && row.receiptId) {
            window.open(`/apex/DonationReceiptPDF?id=${row.receiptId}`, '_blank');
        } else if (action === 'void_receipt' && row.receiptId) {
            if (row.receiptStatus === 'Voided') {
                this.showToast('Already Voided', 'This receipt has already been voided.', 'info');
                return;
            }
            this.voidTarget = { receiptId: row.receiptId, receiptNumber: row.receiptNumber };
            this.voidReason = '';
            this.showVoidModal = true;
        } else if (action === 'view_record') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: row.id, objectApiName: 'Donation__c', actionName: 'view' }
            });
        }
    }

    handleVoidReasonChange(event) {
        this.voidReason = event.detail.value;
    }

    async handleConfirmVoid() {
        if (!this.voidReason || !this.voidReason.trim()) {
            this.showToast('Validation', 'Audit reason is required to void a receipt.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await voidReceipt({ receiptId: this.voidTarget.receiptId, reason: this.voidReason.trim() });
            this.showToast('Voided', `Receipt ${this.voidTarget.receiptNumber} voided.`, 'success');
            this.showVoidModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    handleOpenPdfReceipt() {
        if (this.receiptData?.receiptId) {
            window.open(`/apex/DonationReceiptPDF?id=${this.receiptData.receiptId}`, '_blank');
        }
    }

    handlePrintReceipt() {
        window.print();
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    extractError(err) {
        return err?.body?.message || err?.message || 'An unexpected error occurred.';
    }
}
