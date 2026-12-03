/**
 * @description Visualforce PDF controller for rendering official Temple Connect Donation Receipts.
 */
public with sharing class DonationReceiptPDFController {
    public DonationService.ReceiptPrintData receipt { get; private set; }
    public String formattedDate { get; private set; }
    public String errorMessage { get; private set; }

    public DonationReceiptPDFController() {
        String receiptIdParam = ApexPages.currentPage() != null
            ? ApexPages.currentPage().getParameters().get('id')
            : null;
        if (String.isBlank(receiptIdParam)) {
            errorMessage = 'Receipt ID is required.';
            return;
        }
        try {
            receipt = DonationService.getReceiptDetails(Id.valueOf(receiptIdParam));
            if (receipt.receiptDate != null) {
                formattedDate = receipt.receiptDate.format();
            }
        } catch (Exception ex) {
            errorMessage = ex.getMessage();
        }
    }

    public Boolean getIsVoided() {
        return receipt != null && receipt.status == 'Voided';
    }
}
