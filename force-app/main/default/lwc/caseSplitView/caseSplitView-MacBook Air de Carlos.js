import { LightningElement, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import { getListInfoByName } from 'lightning/uiListsApi';
import getFilteredCaseListViews from '@salesforce/apex/CaseSplitViewController.getFilteredCaseListViews';
import getListViewRecords from '@salesforce/apex/CaseSplitViewController.getListViewRecords';
import getFieldSetFields from '@salesforce/apex/CaseSplitViewController.getFieldSetFields';
import getGeneralConfig from '@salesforce/apex/CaseSplitViewController.getGeneralConfig';

export default class CaseSplitView extends NavigationMixin(LightningElement) {
    selectedListViewId = '';
    selectedListViewApiName = '';
    listViewOptions = [];
    caseRecords = []; // All fetched records
    filteredCaseRecords = []; // Records after search filter
    displayedRecords = []; // Records currently displayed
    fieldApiNames = [];
    listViewName = '';
    isLoading = false;
    isInitializing = true;
    isLoadingMore = false;
    error;
    currentRecordId = null;
    navigationInterval;
    refreshInterval;
    refreshIntervalSeconds = 120;
    wiredListViewResult;
    wiredFieldSetResult;
    maxRecordsToDisplay = 2000;
    displaySearchBar = false;
    searchTerm = '';
    initialBatchSize = 200;
    loadMoreBatchSize = 100;
    currentDisplayIndex = 0;

    // Wire to CurrentPageReference to track navigation in both console and regular apps
    @wire(CurrentPageReference)
    getStateParameters(currentPageReference) {
        if (currentPageReference) {
            // Extract recordId from page reference
            const recordId = currentPageReference.attributes?.recordId;
            const objectApiName = currentPageReference.attributes?.objectApiName;
            
            // Only update if we're on a Case record page
            if (recordId && objectApiName === 'Case') {
                this.currentRecordId = recordId;
            } else if (currentPageReference.type === 'standard__objectPage') {
                // User navigated away from a record page
                this.currentRecordId = null;
            }
        }
    }

    connectedCallback() {
        // For console apps, also poll for focused tab
        this.subscribeToNavigationChanges();
        // Load general configuration from custom metadata
        this.loadGeneralConfig();
    }

    disconnectedCallback() {
        // Clean up intervals
        if (this.navigationInterval) {
            clearInterval(this.navigationInterval);
        }
        if (this.refreshInterval) {
            clearInterval(this.refreshInterval);
        }
    }

    subscribeToNavigationChanges() {
        // In a console app, we'll poll for the focused tab's record
        this.navigationInterval = setInterval(() => {
            this.checkFocusedTab();
        }, 1000);
    }

    async checkFocusedTab() {
        try {
            // Use workspace API to get focused tab (console apps only)
            if (typeof window !== 'undefined' && window.sforce && window.sforce.console) {
                window.sforce.console.getFocusedPrimaryTabObjectId((result) => {
                    if (result.success && result.id) {
                        if (this.currentRecordId !== result.id) {
                            this.currentRecordId = result.id;
                        }
                    }
                });
            }
        } catch (error) {
            // Silently handle errors
        }
    }

    async loadGeneralConfig() {
        try {
            const config = await getGeneralConfig();
            this.refreshIntervalSeconds = config.refreshIntervalSeconds;
            this.maxRecordsToDisplay = config.maxRecordsToDisplay;
            this.displaySearchBar = config.displaySearchBar;
        } catch (error) {
            // Default to 120 seconds, 2000 records, and no search bar on error
            this.refreshIntervalSeconds = 120;
            this.maxRecordsToDisplay = 2000;
            this.displaySearchBar = false;
        }
    }

    startAutoRefresh() {
        // Clear any existing refresh interval
        if (this.refreshInterval) {
            clearInterval(this.refreshInterval);
        }

        // Set up new refresh interval
        this.refreshInterval = setInterval(() => {
            this.refreshData();
        }, this.refreshIntervalSeconds * 1000);
    }

    stopAutoRefresh() {
        if (this.refreshInterval) {
            clearInterval(this.refreshInterval);
            this.refreshInterval = null;
        }
    }

    async refreshData() {
        if (!this.selectedListViewId) {
            return;
        }

        console.log('🔄 Auto-refresh started at:', new Date().toLocaleTimeString());
        console.log('📋 Refreshing list view:', this.listViewName);

        try {
            // Refresh wired data without changing UI or losing selection
            await Promise.all([
                refreshApex(this.wiredListViewResult),
                refreshApex(this.wiredFieldSetResult)
            ]);

            // Re-fetch the list view records to get any new cases
            const result = await getListViewRecords({ 
                listViewId: this.selectedListViewId, 
                limitRecords: this.maxRecordsToDisplay 
            });
            
            this.listViewName = result.listViewName;
            this.caseRecords = result.records;
            this.fieldApiNames = result.fieldApiNames;
            
            console.log('✅ Successfully fetched', result.records.length, 'records');
            
            // Reapply search filter if active
            this.applySearchFilter();
            
            if (this.searchTerm) {
                console.log('🔍 Search filter applied. Filtered records:', this.filteredCaseRecords.length);
            }
            
            // Refresh displayed records maintaining current scroll position
            const currentDisplayCount = this.displayedRecords.length;
            this.currentDisplayIndex = 0;
            this.displayedRecords = [];
            this.loadMoreRecords(currentDisplayCount || this.initialBatchSize);
            
            console.log('✅ Auto-refresh complete. Display count restored:', this.displayedRecords.length);
        } catch (error) {
            console.error('❌ Auto-refresh failed:', error);
            this.error = error;
        }
    }

    // Wire to get filtered list views
    @wire(getFilteredCaseListViews)
    wiredListViews(result) {
        this.wiredListViewResult = result;
        const { error, data } = result;
        if (data && Array.isArray(data)) {
            this.listViewOptions = data.map(lv => ({
                label: lv.label,
                value: lv.value,
                apiName: lv.apiName
            }));
            
            // Auto-select first list view if none selected
            if (!this.selectedListViewId && this.listViewOptions.length > 0) {
                this.selectedListViewId = this.listViewOptions[0].value;
                this.selectedListViewApiName = this.listViewOptions[0].apiName;
            }
            
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.listViewOptions = [];
            this.isInitializing = false;
        }
    }

    // Wire to get field set fields
    @wire(getFieldSetFields)
    wiredFieldSetFields(result) {
        this.wiredFieldSetResult = result;
        const { error, data } = result;
        if (data) {
            this.fieldApiNames = data;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.fieldApiNames = [];
        }
    }

    // Wire to get list view metadata using getListInfoByName
    @wire(getListInfoByName, {
        objectApiName: 'Case',
        listViewApiName: '$selectedListViewApiName'
    })
    wiredListInfo({ error, data }) {
        if (data) {
            console.log('📋 List view info loaded:', data.label);
            this.listViewName = data.label;
            // Now load the actual records
            this.loadListViewRecords();
        } else if (error) {
            console.error('❌ Error loading list view info:', error);
            this.error = error;
        }
    }

    async loadListViewRecords() {
        if (!this.selectedListViewId) {
            return;
        }

        this.isLoading = true;
        
        try {
            const result = await getListViewRecords({ 
                listViewId: this.selectedListViewId, 
                limitRecords: this.maxRecordsToDisplay 
            });
            
            this.caseRecords = result.records;
            this.fieldApiNames = result.fieldApiNames;
            
            console.log('✅ Successfully fetched', result.records.length, 'records');
            
            // Apply search filter or initialize displayed records
            if (this.searchTerm) {
                this.applySearchFilter();
            } else {
                this.filteredCaseRecords = this.caseRecords;
                this.currentDisplayIndex = 0;
                this.displayedRecords = [];
                this.loadMoreRecords(this.initialBatchSize);
            }
            
            this.isLoading = false;
            this.isInitializing = false;
            
            // Start auto-refresh after initial load
            if (this.selectedListViewId) {
                this.startAutoRefresh();
            }
        } catch (error) {
            console.error('Error fetching case records:', error);
            this.error = error;
            this.caseRecords = [];
            this.filteredCaseRecords = [];
            this.displayedRecords = [];
            this.isLoading = false;
            this.isInitializing = false;
        }
    }

    get hasRecords() {
        return this.displayedRecords && this.displayedRecords.length > 0;
    }
    
    get hasMoreRecords() {
        return this.currentDisplayIndex < this.filteredCaseRecords.length;
    }

    get enrichedCaseRecords() {
        return this.displayedRecords.map(caseItem => ({
            ...caseItem,
            isActive: caseItem.id === this.currentRecordId,
            rowClass: caseItem.id === this.currentRecordId ? 'case-row active-record' : 'case-row',
            displayFields: this.getDisplayFields(caseItem)
        }));
    }

    getDisplayFields(caseItem) {
        return this.fieldApiNames.map(fieldApiName => {
            const fieldValue = caseItem.fields[fieldApiName];
            return {
                key: fieldApiName,
                value: this.formatFieldValue(fieldValue),
                label: this.getFieldLabel(fieldApiName)
            };
        });
    }

    getFieldLabel(fieldApiName) {
        // Convert API names to labels (simple approach)
        if (fieldApiName.includes('.')) {
            const parts = fieldApiName.split('.');
            return parts[parts.length - 1].replace(/([A-Z])/g, ' $1').trim();
        }
        return fieldApiName.replace(/([A-Z])/g, ' $1').trim();
    }

    formatFieldValue(value) {
        if (value === null || value === undefined) {
            return '';
        }
        if (typeof value === 'boolean') {
            return value ? 'Yes' : 'No';
        }
        return String(value);
    }

    handleListViewChange(event) {
        const selectedValue = event.detail.value;
        this.selectedListViewId = selectedValue;
        
        // Find the selected list view option to get its API name
        const selectedOption = this.listViewOptions.find(opt => opt.value === selectedValue);
        if (selectedOption) {
            this.selectedListViewApiName = selectedOption.apiName;
        }
        
        this.isLoading = true;
        this.error = undefined;
        this.searchTerm = '';
        this.stopAutoRefresh();
        // The wire adapter will automatically trigger when selectedListViewApiName changes
    }
    
    loadMoreRecords(batchSize) {
        const endIndex = Math.min(this.currentDisplayIndex + batchSize, this.filteredCaseRecords.length);
        const newRecords = this.filteredCaseRecords.slice(this.currentDisplayIndex, endIndex);
        this.displayedRecords = [...this.displayedRecords, ...newRecords];
        this.currentDisplayIndex = endIndex;
    }
    
    handleScroll(event) {
        const container = event.target;
        const scrollThreshold = 100; // pixels from bottom
        
        if (container.scrollHeight - container.scrollTop - container.clientHeight < scrollThreshold) {
            // Near bottom, load more records if available
            if (this.hasMoreRecords && !this.isLoadingMore) {
                this.isLoadingMore = true;
                // Use setTimeout to avoid blocking UI
                setTimeout(() => {
                    this.loadMoreRecords(this.loadMoreBatchSize);
                    this.isLoadingMore = false;
                }, 100);
            }
        }
    }
    
    handleSearchChange(event) {
        this.searchTerm = event.target.value.toLowerCase();
        this.applySearchFilter();
    }
    
    applySearchFilter() {
        if (!this.searchTerm) {
            // No search term, show all records
            this.filteredCaseRecords = this.caseRecords;
        } else {
            // Filter records based on search term across all fieldset fields
            this.filteredCaseRecords = this.caseRecords.filter(caseRecord => {
                // Search across all fields in the fieldset
                return this.fieldApiNames.some(fieldApiName => {
                    const fieldValue = caseRecord.fields[fieldApiName];
                    if (fieldValue === null || fieldValue === undefined) {
                        return false;
                    }
                    // Convert to string and check if it includes the search term
                    return String(fieldValue).toLowerCase().includes(this.searchTerm);
                });
            });
        }
        
        // Reset displayed records and load first batch
        this.currentDisplayIndex = 0;
        this.displayedRecords = [];
        this.loadMoreRecords(this.initialBatchSize);
    }

    handleRecordClick(event) {
        const recordId = event.currentTarget.dataset.recordId;
        
        // Navigate to the record using workspace API for console
        if (typeof window !== 'undefined' && window.sforce && window.sforce.console) {
            window.sforce.console.openPrimaryTab(null, '/' + recordId, true, null, null);
        } else {
            // Fallback to standard navigation
            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: recordId,
                    objectApiName: 'Case',
                    actionName: 'view'
                }
            });
        }
    }
}