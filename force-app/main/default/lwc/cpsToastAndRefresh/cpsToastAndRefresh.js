import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getRecordNotifyChange } from 'lightning/uiRecordApi';
import { FlowNavigationFinishEvent } from 'lightning/flowSupport';

export default class CpsToastAndRefresh extends LightningElement {
    @api recordId;
    @api toastTitle;
    @api toastMessage;
    @api toastVariant = 'success'; // success, error, warning, info

    connectedCallback() {
        // Show toast message
        this.showToast();
        
        // Refresh the record page
        this.refreshRecord();
        
        // Close the Screen Flow after a brief delay
        setTimeout(() => {
            this.closeFlow();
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

    refreshRecord() {
        if (this.recordId) {
            getRecordNotifyChange([{recordId: this.recordId}]);
        }
    }

    closeFlow() {
        this.dispatchEvent(new FlowNavigationFinishEvent());
    }
}