import { LightningElement, track, wire } from 'lwc';
import getReportFolders from '@salesforce/apex/ReportController.getReportFolders';
import getTabularReportsInFolder from '@salesforce/apex/ReportController.getTabularReportsInFolder';
import getReportData from '@salesforce/apex/ReportController.getReportData';
import startJobFromLWC from '@salesforce/apex/GeneratePriceSheetZipController.startJobFromLWC';
import checkJobStatus from '@salesforce/apex/GeneratePriceSheetZipController.checkJobStatus';

export default class GeneratePriceSheetPdfFromReport extends LightningElement {
    @track folderOptions = [];
    @track reportOptions = [];
    selectedFolderId;
    selectedReportId;

    @track columns = [];
    @track visibleData = []; 
    totalData = []; 
    
    @track selectedRows = []; 
    
    chunkSize = 50;
    currentOffset = 0;

    isLoading = false;
    isProcessing = false;
    error;
    
    jobComplete = false;
    jobSuccess = false;
    jobErrorMessage;
    pollingId;
    relatedFileId;
    pollInterval;
    
    @track isDownloading = false;

    @wire(getReportFolders)
    wiredFolders({ error, data }) {
        if (data) this.folderOptions = data;
        else if (error) this.error = this.reduceErrors(error);
    }

    handleFolderChange(event) {
        this.selectedFolderId = event.detail.value;
        this.selectedReportId = null;
        this.reportOptions = [];
        this.clearTable();
        this.isLoading = true;

        getTabularReportsInFolder({ folderId: this.selectedFolderId })
            .then(result => {
                this.reportOptions = result;
                this.isLoading = false;
                // Auto-select if only one report exists
                if (this.reportOptions.length === 1) {
                    this.selectedReportId = this.reportOptions[0].value;
                }
            })
            .catch(err => {
                this.error = this.reduceErrors(err);
                this.isLoading = false;
            });
    }

    handleReportChange(event) {
        this.selectedReportId = event.detail.value;
        this.clearTable();
    }

    handleFetchClick() {
        if (!this.selectedReportId) return;
        this.isLoading = true;
        this.clearTable();

        getReportData({ reportId: this.selectedReportId })
            .then(result => {
                const serverColumns = JSON.parse(JSON.stringify(result.columns));
                const serverData = JSON.parse(JSON.stringify(result.data));

                // 1. Add Row Number Column
                this.columns = [
                    { 
                        label: '#', 
                        fieldName: 'rowNumber', 
                        type: 'text', 
                        initialWidth: 50, 
                        fixedWidth: 50,
                        hideDefaultActions: true 
                    },
                    ...serverColumns
                ];

                // 2. Add Row Number Data
                this.totalData = serverData.map((row, index) => {
                    return {
                        ...row,
                        rowNumber: index + 1
                    };
                });

                // 3. Initial Load
                this.loadMoreData();
                
                this.isLoading = false;

                if(this.totalData.length === 0) {
                    this.error = 'No matching Price Sheet records found. This report may be empty, belongs to a different object, or is missing the Price Sheet ID column.';
                }
            })
            .catch(err => {
                this.error = this.reduceErrors(err);
                this.isLoading = false;
            });
    }

    loadMoreData(event) {
        if (this.visibleData.length >= this.totalData.length) {
            if(event) event.target.isLoading = false;
            return;
        }

        const nextData = this.totalData.slice(this.currentOffset, this.currentOffset + this.chunkSize);
        this.visibleData = [...this.visibleData, ...nextData];
        this.currentOffset += this.chunkSize;

        if(event) event.target.isLoading = false;
    }

    handleRowSelection(event) {
        const selectedDetails = event.detail.selectedRows; 
        this.selectedRows = selectedDetails.map(row => row.Id);
    }

    // --- GENERATE BUTTON HANDLERS ---

    handleGenerateClick() {
        if (this.selectedRows.length === 0) return;
        this.initiateJob(this.selectedRows);
    }

    handleGenerateAllClick() {
        if (this.totalData.length === 0) return;
        const allIds = this.totalData.map(row => row.Id);
        this.initiateJob(allIds);
    }

    initiateJob(idsToProcess) {
        this.isLoading = true;
        
        startJobFromLWC({ recordIds: idsToProcess })
            .then(result => {
                this.pollingId = result.Id;
                this.isProcessing = true;
                this.isLoading = false;
                this.startPolling();
            })
            .catch(err => {
                this.error = this.reduceErrors(err);
                this.isLoading = false;
            });
    }

    // --- POLLING & DOWNLOAD ---

    startPolling() {
        this.pollInterval = setInterval(() => {
            checkJobStatus({ recordId: this.pollingId })
                .then(statusRecord => {
                    if (statusRecord.Status__c === 'Completed') {
                        this.clearInterval();
                        this.jobComplete = true;
                        this.jobSuccess = true;
                        this.relatedFileId = statusRecord.Related_Id__c;
                    } else if (statusRecord.Status__c === 'Failed') {
                        this.clearInterval();
                        this.jobComplete = true;
                        this.jobSuccess = false;
                        
                        let rawError = statusRecord.Error_Message__c || 'Unknown Error';
                        // Always suggest reducing records on failure
                        this.jobErrorMessage = rawError + '\n\n' + 
                            'Suggestion: Please try again with fewer records.';
                    }
                })
                .catch(err => {
                    this.clearInterval();
                    this.error = 'Polling Error: ' + this.reduceErrors(err);
                });
        }, 3000);
    }

    clearInterval() {
        if (this.pollInterval) clearInterval(this.pollInterval);
    }

    downloadFile() {
        this.isDownloading = true;
        const url = '/sfc/servlet.shepherd/document/download/' + this.relatedFileId;
        window.location.href = url;

        setTimeout(() => {
            this.isDownloading = false;
        }, 3000);
    }

    resetUI() {
        this.clearInterval();
        this.isProcessing = false;
        this.jobComplete = false;
        this.jobSuccess = false;
        this.isDownloading = false;
        this.error = undefined;
    }

    clearTable() {
        this.visibleData = [];
        this.totalData = [];
        this.columns = [];
        this.selectedRows = [];
        this.currentOffset = 0; 
        this.error = undefined;
    }

    get allDataLoaded() {
        return this.visibleData.length >= this.totalData.length;
    }

    get downloadButtonLabel() {
        return this.isDownloading ? 'Downloading...' : 'Download Zip';
    }

    get isReportDisabled() { return !this.selectedFolderId || this.reportOptions.length === 0; }
    get isFetchDisabled() { return !this.selectedReportId; }
    
    // Disable 'Generate Selected' if nothing is selected
    get isGenerateDisabled() { return this.selectedRows.length === 0; }

    // Disable 'Generate All' if no data OR if something is selected (mutually exclusive UX)
    get isGenerateAllDisabled() { 
        return this.totalData.length === 0 || this.selectedRows.length > 0; 
    }

    reduceErrors(errors) {
        if (!Array.isArray(errors)) errors = [errors];
        return (
            errors.filter((error) => !!error)
            .map((error) => {
                if (Array.isArray(error.body)) return error.body.map((e) => e.message).join(', ');
                else if (error.body && typeof error.body.message === 'string') return error.body.message;
                else if (typeof error.message === 'string') return error.message;
                return error.statusText;
            })
            .filter((message) => !!message).join(', ')
        );
    }
}