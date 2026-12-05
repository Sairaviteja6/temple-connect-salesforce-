import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleTemples from '@salesforce/apex/TempleService.getAccessibleTemples';
import getCurrentUserContext from '@salesforce/apex/DevoteeService.getCurrentUserContext';
import getInventoryItems from '@salesforce/apex/InventoryService.getInventoryItems';
import getStockTransactions from '@salesforce/apex/InventoryService.getStockTransactions';
import createInventoryItem from '@salesforce/apex/InventoryService.createInventoryItem';
import recordStockMovement from '@salesforce/apex/InventoryService.recordStockMovement';

const CATEGORIES = [
    'Pooja Samagri', 'Prasadam Ingredients', 'Oil & Ghee', 'Flowers & Garlands',
    'Vessels & Equipment', 'Books & Publications', 'Maintenance Supplies', 'Other'
];
const UOMS = ['Kg', 'Gram', 'Litre', 'Piece', 'Packet', 'Box', 'Bundle'];
const TX_TYPES = ['Purchase', 'Sale', 'Free Distribution', 'Wastage', 'Adjustment'];

const ITEM_COLUMNS = [
    { label: 'Code', fieldName: 'Item_Code__c', initialWidth: 110 },
    { label: 'Item Name', fieldName: 'Name' },
    { label: 'Temple', fieldName: 'templeName' },
    { label: 'Category', fieldName: 'Category__c' },
    { label: 'Unit', fieldName: 'Unit_Of_Measure__c', initialWidth: 85 },
    { label: 'Current Stock', fieldName: 'Current_Stock__c', type: 'number', initialWidth: 120 },
    { label: 'Min Level', fieldName: 'Minimum_Stock_Level__c', type: 'number', initialWidth: 105 },
    { label: 'Low Stock Alert', fieldName: 'Is_Low_Stock__c', type: 'boolean', initialWidth: 125 },
    {
        type: 'action',
        typeAttributes: {
            rowActions: [
                { label: 'Record Movement', name: 'tx' },
                { label: 'Open Record', name: 'view' }
            ]
        }
    }
];

const TX_COLUMNS = [
    { label: 'Txn #', fieldName: 'Name', initialWidth: 110 },
    { label: 'Item', fieldName: 'itemName' },
    { label: 'Type', fieldName: 'Transaction_Type__c' },
    { label: 'Direction', fieldName: 'Adjustment_Direction__c', initialWidth: 100 },
    { label: 'Quantity', fieldName: 'Quantity__c', type: 'number', initialWidth: 95 },
    { label: 'Total Cost', fieldName: 'Total_Cost__c', type: 'currency', typeAttributes: { currencyCode: 'INR' }, initialWidth: 115 },
    { label: 'Sale Amount', fieldName: 'Sale_Amount__c', type: 'currency', typeAttributes: { currencyCode: 'INR' }, initialWidth: 115 },
    { label: 'Vendor', fieldName: 'Vendor_Name__c' },
    { label: 'Date', fieldName: 'Transaction_Date__c', type: 'date' }
];

export default class InventoryManagement extends NavigationMixin(LightningElement) {
    itemColumns = ITEM_COLUMNS;
    txColumns = TX_COLUMNS;

    temples = [];
    items = [];
    transactions = [];
    userContext;

    templeFilter = 'ALL';
    lowStockOnly = false;
    isLoading = false;
    isSaving = false;
    errorMessage = '';
    showItemModal = false;
    showTxModal = false;

    itemForm = this.blankItemForm();
    txForm = this.blankTxForm();

    @wire(getCurrentUserContext)
    wiredCtx({ data }) {
        if (data) this.userContext = data;
    }

    @wire(getAccessibleTemples, { peethamId: null })
    wiredTemples({ data }) {
        if (data) this.temples = data;
    }

    connectedCallback() {
        this.loadData();
    }

    blankItemForm() {
        return { templeId: '', name: '', itemCode: '', category: 'Pooja Samagri', unitOfMeasure: 'Kg', openingStock: 0, minimumStockLevel: 5 };
    }

    blankTxForm() {
        return {
            inventoryItemId: '',
            transactionType: 'Purchase',
            quantity: 1,
            unitCost: '',
            saleAmount: '',
            adjustmentDirection: 'Increase',
            vendorName: '',
            createExpense: true,
            notes: ''
        };
    }

    get isPurchaseTx() {
        return this.txForm.transactionType === 'Purchase';
    }

    get isSaleTx() {
        return this.txForm.transactionType === 'Sale';
    }

    get isAdjustmentTx() {
        return this.txForm.transactionType === 'Adjustment';
    }

    get adjustmentDirectionOptions() {
        return [
            { label: 'Increase (+)', value: 'Increase' },
            { label: 'Decrease (-)', value: 'Decrease' }
        ];
    }

    get canManageInventory() {
        return Boolean(this.userContext?.canManageInventory);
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

    get uomOptions() {
        return UOMS.map((u) => ({ label: u, value: u }));
    }

    get txTypeOptions() {
        return TX_TYPES.map((t) => ({ label: t, value: t }));
    }

    get itemOptions() {
        return (this.items || []).map((i) => ({ label: `${i.Name} (${i.Current_Stock__c} ${i.Unit_Of_Measure__c})`, value: i.Id }));
    }

    get hasItems() {
        return this.items.length > 0;
    }

    get hasTransactions() {
        return this.transactions.length > 0;
    }

    get itemRows() {
        return this.items.map((i) => ({ ...i, templeName: i.Temple__r?.Name || '' }));
    }

    get txRows() {
        return this.transactions.map((tx) => ({ ...tx, itemName: tx.Inventory_Item__r?.Name || '' }));
    }

    async loadData() {
        this.isLoading = true;
        this.errorMessage = '';
        try {
            const tId = this.templeFilter === 'ALL' ? null : this.templeFilter;
            const [itemList, txList] = await Promise.all([
                getInventoryItems({ templeId: tId, lowStockOnly: this.lowStockOnly }),
                getStockTransactions({ templeId: tId })
            ]);
            this.items = itemList;
            this.transactions = txList;
        } catch (err) {
            this.errorMessage = this.extractError(err);
            this.showToast('Error', this.errorMessage, 'error');
        } finally {
            this.isLoading = false;
        }
    }

    handleTempleFilterChange(event) {
        this.templeFilter = event.detail.value;
        this.loadData();
    }

    handleLowStockToggle(event) {
        this.lowStockOnly = event.detail.checked;
        this.loadData();
    }

    openItemModal() {
        const defaultTemple = this.templeFilter !== 'ALL' ? this.templeFilter : (this.temples[0]?.id || '');
        this.itemForm = { ...this.blankItemForm(), templeId: defaultTemple };
        this.showItemModal = true;
    }

    openTxModal() {
        this.txForm = { ...this.blankTxForm(), inventoryItemId: this.items[0]?.Id || '' };
        this.showTxModal = true;
    }

    closeModals() {
        this.showItemModal = false;
        this.showTxModal = false;
    }

    handleItemFormChange(event) {
        const f = event.currentTarget.dataset.field;
        this.itemForm = { ...this.itemForm, [f]: event.detail.value };
    }

    handleTxFormChange(event) {
        const f = event.currentTarget.dataset.field;
        this.txForm = { ...this.txForm, [f]: event.detail.value };
    }

    handleCreateExpenseToggle(event) {
        this.txForm = { ...this.txForm, createExpense: event.detail.checked };
    }

    async handleSaveItem() {
        if (!this.itemForm.templeId || !this.itemForm.name) {
            this.showToast('Validation', 'Temple and Item Name are required.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await createInventoryItem({
                templeId: this.itemForm.templeId,
                name: this.itemForm.name,
                itemCode: this.itemForm.itemCode,
                category: this.itemForm.category,
                unitOfMeasure: this.itemForm.unitOfMeasure,
                openingStock: Number(this.itemForm.openingStock || 0),
                minimumStockLevel: Number(this.itemForm.minimumStockLevel || 0)
            });
            this.showToast('Success', 'Inventory item created.', 'success');
            this.showItemModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    async handleSaveTx() {
        if (!this.txForm.inventoryItemId || !this.txForm.quantity || Number(this.txForm.quantity) <= 0) {
            this.showToast('Validation', 'Item and positive Quantity are required.', 'warning');
            return;
        }
        if (this.isSaleTx && (this.txForm.saleAmount === '' || this.txForm.saleAmount === null || Number(this.txForm.saleAmount) <= 0)) {
            this.showToast('Validation', 'Positive Sale Amount is required for Prasadam / Counter Sale.', 'warning');
            return;
        }
        this.isSaving = true;
        try {
            await recordStockMovement({
                inventoryItemId: this.txForm.inventoryItemId,
                transactionType: this.txForm.transactionType,
                quantity: Number(this.txForm.quantity),
                unitCost: this.isPurchaseTx && this.txForm.unitCost ? Number(this.txForm.unitCost) : null,
                saleAmount: this.isSaleTx && this.txForm.saleAmount ? Number(this.txForm.saleAmount) : null,
                adjustmentDirection: this.isAdjustmentTx ? this.txForm.adjustmentDirection : null,
                vendorName: this.isPurchaseTx ? this.txForm.vendorName : null,
                notes: this.txForm.notes,
                createExpense: this.isPurchaseTx ? Boolean(this.txForm.createExpense) : false
            });
            this.showToast('Posted', `${this.txForm.transactionType} movement recorded.`, 'success');
            this.showTxModal = false;
            await this.loadData();
        } catch (err) {
            this.showToast('Error', this.extractError(err), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    handleItemRowAction(event) {
        const action = event.detail.action.name;
        const row = event.detail.row;
        if (action === 'tx') {
            this.txForm = { ...this.blankTxForm(), inventoryItemId: row.Id };
            this.showTxModal = true;
        } else if (action === 'view') {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: { recordId: row.Id, objectApiName: 'Inventory_Item__c', actionName: 'view' }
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
