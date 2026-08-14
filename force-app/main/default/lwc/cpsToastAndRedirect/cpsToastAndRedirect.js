import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';

export default class CpsToastAndRedirect extends NavigationMixin(LightningElement) {
    @api recordId;
    @api toastTitle;
    @api toastMessage;
    @api toastVariant = 'success'; // success, error, warning, info

    connectedCallback() {
        // Show toast message
        this.showToast();
        
        // Navigate to record after a short delay to ensure toast is visible
        setTimeout(() => {
            this.navigateToRecord();
        }, 500);
    }

    showToast() {
        const event = new ShowToastEvent({
            title: this.toastTitle || 'Notification',
            message: this.toastMessage || '',
            variant: this.toastVariant
        });
        this.dispatchEvent(event);
    }

    navigateToRecord() {
        if (this.recordId) {
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: this.recordId,
                    actionName: 'view'
                }
            });
        }
    }
}