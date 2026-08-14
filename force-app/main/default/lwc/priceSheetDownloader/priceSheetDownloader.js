import { LightningElement, api } from 'lwc';
import getPriceSheetBase64 from '@salesforce/apex/PriceSheetTemplateController.getPriceSheetBase64';
import checkAccess from '@salesforce/apex/PriceSheetTemplateController.checkAccess';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class PriceSheetDownloader extends LightningElement {
    @api recordId;

    @api invoke() {
        // Show initial feedback
        this.showToast('Processing', 'Initiating Price Sheet download...', 'info');

        // Check access imperatively
        checkAccess()
            .then(hasAccess => {
                if (hasAccess) {
                    this.downloadPdf();
                } else {
                    this.showToast('Error', 'Insufficient Privileges: You do not have access to generate this Price Sheet.', 'error');
                }
            })
            .catch(error => {
                this.showToast('Error', 'Error checking access: ' + this.reduceErrors(error), 'error');
            });
    }

    downloadPdf() {
        getPriceSheetBase64({ sheetId: this.recordId })
            .then(result => {
                const pdfData = result.base64;
                const fileName = result.fileName;

                const link = document.createElement('a');
                link.href = 'data:application/pdf;base64,' + pdfData;
                link.download = fileName;

                document.body.appendChild(link);
                link.click();
                document.body.removeChild(link);

                this.showToast('Success', 'PDF Downloaded Successfully.', 'success');
            })
            .catch(error => {
                let errorMessage = this.reduceErrors(error);

                // MASK THE SYSTEM ERROR if it occurs during download check
                if (errorMessage && errorMessage.includes('You do not have access to')) {
                    errorMessage = 'Insufficient privileges: You are not authorized to generate/download this Price Sheet.';
                }

                this.showToast('Error', errorMessage, 'error');
            });
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }

    reduceErrors(errors) {
        if (!errors) { return null; }
        if (typeof errors === 'string') { return errors; }
        if (Array.isArray(errors)) {
            return errors.map(e => this.reduceErrors(e)).filter(val => val).join(', ');
        }
        if (typeof errors === 'object' && errors.body && errors.body.message) {
            return errors.body.message;
        }
        if (typeof errors === 'object' && errors.message) {
            return errors.message;
        }
        return 'Unknown error';
    }
}