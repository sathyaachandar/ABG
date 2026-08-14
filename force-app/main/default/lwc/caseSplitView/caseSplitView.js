import { LightningElement, wire, track } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import { getRecord } from 'lightning/uiRecordApi';
import { getListInfoByName } from 'lightning/uiListsApi';
import getFilteredCaseListViews from '@salesforce/apex/CaseSplitViewController.getFilteredCaseListViews';
import getListViewRecords from '@salesforce/apex/CaseSplitViewController.getListViewRecords';
import getFieldSetFields from '@salesforce/apex/CaseSplitViewController.getFieldSetFields';
import getGeneralConfig from '@salesforce/apex/CaseSplitViewController.getGeneralConfig';
import CASE_OBJECT from '@salesforce/schema/Case';

export default class CaseSplitView extends NavigationMixin(LightningElement) {
    selectedListViewId = '';
    selectedListViewApiName = '';
    @track selectedListViewApiNames = [];
    listViewFilterInfo = null;
    storedFilterInfo = null;
    listViewOrderInfo = [];
    unworkedCriteria = null;
    listViewOptions = [];
    caseRecords = []; // All fetched records
    filteredCaseRecords = []; // Records after search filter
    displayedRecords = []; // Records currently displayed
    fieldApiNames = [];
    fieldLabels = {}; // Map of field API names to labels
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
    wiredListInfoResult;
    maxRecordsToDisplay = 2000;
    displaySearchBar = false;
    searchTerm = '';
    initialBatchSize = 200;
    loadMoreBatchSize = 100;
    currentDisplayIndex = 0;
    hasAccess = true;
    accessDeniedMessage = 'You do not have access to this component.';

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

    // Wire to detect when the current Case record is updated via LDS
    @wire(getRecord, {
        recordId: '$currentRecordId',
        fields: ['Case.Id', 'Case.Status', 'Case.LastModifiedDate']
    })
    wiredCurrentRecord(result) {
        if (result.data) {
            console.log('🔔 Current Case record updated via LDS:', result.data.id);
            // Refresh the list view when the current record changes
            this.refreshData();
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
            this.unworkedCriteria = config.unworkedCaseCriteria || null;
            
            // Check if user's profile is in excluded profiles list
            if (config.excludedProfiles && config.userProfileName) {
                const excludedProfilesList = config.excludedProfiles
                    .split(',')
                    .map(profile => profile.trim().toLowerCase());
                const userProfile = config.userProfileName.trim().toLowerCase();
                
                if (excludedProfilesList.includes(userProfile)) {
                    this.hasAccess = false;
                    console.log('🚫 Access denied for profile:', config.userProfileName);
                    this.isInitializing = false;
                    return;
                }
            }
            
            this.hasAccess = true;
            console.log('⚙️ General config loaded:', {
                refreshInterval: this.refreshIntervalSeconds,
                maxRecords: this.maxRecordsToDisplay,
                displaySearchBar: this.displaySearchBar,
                unworkedCriteria: this.unworkedCriteria,
                hasAccess: this.hasAccess
            });
        } catch (error) {
            console.error('❌ Error loading general config:', error);
            // Default to 120 seconds, 2000 records, and no search bar on error
            this.refreshIntervalSeconds = 120;
            this.maxRecordsToDisplay = 2000;
            this.displaySearchBar = false;
            this.unworkedCriteria = null;
            this.hasAccess = true; // Default to allowing access on error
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
        if (!this.selectedListViewId || !this.selectedListViewApiName || !this.storedFilterInfo) {
            return;
        }

        console.log('🔄 Auto-refresh started at:', new Date().toLocaleTimeString());
        console.log('📋 Refreshing list view:', this.listViewName);

        try {
            // Directly re-fetch the data using the stored filter info
            await this.loadListViewRecordsWithFilter(this.storedFilterInfo);
            
            console.log('✅ Auto-refresh complete');
        } catch (error) {
            console.error('❌ Auto-refresh failed:', error);
            this.error = error;
        }
    }

    // Wire to get list info with filters
    @wire(getListInfoByName, {
        objectApiName: 'Case',
        listViewApiName: '$selectedListViewApiName'
    })
    wiredListInfo(result) {
        this.wiredListInfoResult = result;
        const { error, data } = result;
        
        if (data && this.selectedListViewApiName) {
            console.log('✅ List info received for:', this.selectedListViewApiName, data);
            
            // Extract and transform filter information
            // getListInfoByName returns operandLabels (array) instead of value
            const transformedFilters = (data.filteredByInfo || []).map(filter => ({
                fieldApiName: filter.fieldApiName,
                operator: filter.operator,
                value: filter.operandLabels || filter.value // Use operandLabels if available
            }));
            
            // Extract scope information (ownership filters)
            let scopeFilter = null;
            if (data.scope && data.scope.entity && data.scope.entity.id) {
                scopeFilter = {
                    scopeApiName: data.scope.apiName,
                    entityId: data.scope.entity.id,
                    entityLabel: data.scope.entity.label
                };
                console.log('🎯 Scope filter found:', scopeFilter);
            }
            
            // Extract ordering information
            this.listViewOrderInfo = data.orderedByInfo || [];
            if (this.listViewOrderInfo.length > 0) {
                console.log('📊 Order info found:', this.listViewOrderInfo);
            }
            
            const filterInfo = {
                filteredByInfo: transformedFilters,
                filterLogicString: data.filterLogicString || null,
                scope: scopeFilter
            };
            
            // Store filter info for auto-refresh
            this.storedFilterInfo = filterInfo;
            
            console.log('🔍 Filter info:', filterInfo);
            
            // Now load the records with the filter
            this.loadListViewRecordsWithFilter(filterInfo);
        } else if (error) {
            console.error('❌ Error loading list info:', error);
        }
    }

    // Wire to get filtered list views
    @wire(getFilteredCaseListViews)
    wiredListViews(result) {
        this.wiredListViewResult = result;
        const { error, data } = result;
        if (data && data.listViews && Array.isArray(data.listViews)) {
            console.log('📋 List view data received:', data);
            this.listViewOptions = data.listViews.map(lv => ({
                label: lv.label,
                value: lv.value,
                apiName: lv.apiName
            }));
            
            // Auto-select default list view from metadata or first list view if none selected
            if (!this.selectedListViewId && this.listViewOptions.length > 0) {
                // Use the default from metadata if provided
                if (data.defaultListViewId) {
                    const defaultOption = this.listViewOptions.find(lv => lv.value === data.defaultListViewId);
                    if (defaultOption) {
                        this.selectedListViewId = defaultOption.value;
                        this.selectedListViewApiName = defaultOption.apiName;
                        this.selectedListViewApiNames = [defaultOption.apiName];
                        console.log('🎯 Auto-selected DEFAULT list view from metadata:', {
                            id: this.selectedListViewId,
                            apiName: this.selectedListViewApiName,
                            apiNamesArray: this.selectedListViewApiNames
                        });
                    } else {
                        // Fallback to first if default not found
                        this.selectedListViewId = this.listViewOptions[0].value;
                        this.selectedListViewApiName = this.listViewOptions[0].apiName;
                        this.selectedListViewApiNames = [this.listViewOptions[0].apiName];
                        console.log('⚠️ Default list view not found, using first:', this.selectedListViewId);
                    }
                } else {
                    // No default specified, use first
                    this.selectedListViewId = this.listViewOptions[0].value;
                    this.selectedListViewApiName = this.listViewOptions[0].apiName;
                    this.selectedListViewApiNames = [this.listViewOptions[0].apiName];
                    console.log('🎯 Auto-selected first list view (no default specified):', {
                        id: this.selectedListViewId,
                        apiName: this.selectedListViewApiName,
                        apiNamesArray: this.selectedListViewApiNames
                    });
                }
                
                // Setting selectedListViewApiName will trigger @wire(getListInfoByName) automatically
            }
            
            this.error = undefined;
        } else if (error) {
            console.error('❌ Error loading list views:', error);
            this.error = error;
            this.listViewOptions = [];
            this.isInitializing = false;
        }
    }

    // Method to load list view records with filter from wire
    async loadListViewRecordsWithFilter(filterInfo) {
        if (!this.selectedListViewId) {
            return;
        }

        this.isLoading = true;
        
        try {
            console.log('📋 Loading records with filter for list view:', this.selectedListViewApiName);
            console.log('🛠️ Unworked criteria:', this.unworkedCriteria);
            
            // Get field set fields
            this.fieldApiNames = await getFieldSetFields();
            
            // Now call Apex with the filter info and unworked criteria
            const result = await getListViewRecords({ 
                listViewId: this.selectedListViewId, 
                limitRecords: this.maxRecordsToDisplay,
                filterInfo: JSON.stringify(filterInfo),
                unworkedCriteria: this.unworkedCriteria
            });
            
            this.listViewName = result.listViewName;
            this.caseRecords = result.records;
            this.fieldApiNames = result.fieldApiNames;
            this.fieldLabels = result.fieldLabels || {};
            
            // Log unworked cases
            const unworkedCount = this.caseRecords.filter(r => r.isUnworked === true).length;
            if (unworkedCount > 0) {
                console.log('⚠️ Found ' + unworkedCount + ' unworked cases');
            }
            
            // Apply list view ordering
            if (this.listViewOrderInfo && this.listViewOrderInfo.length > 0) {
                this.caseRecords = this.sortRecords(this.caseRecords, this.listViewOrderInfo);
                console.log('✅ Records sorted by:', this.listViewOrderInfo.map(o => o.fieldApiName).join(', '));
            }
            
            console.log('✅ Successfully fetched', result.records.length, 'records with filters');
            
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
            this.error = undefined;
            
            // Start auto-refresh after initial load
            if (this.selectedListViewId) {
                this.startAutoRefresh();
            }
        } catch (error) {
            console.error('❌ Error fetching case records:', error);
            this.error = error;
            this.caseRecords = [];
            this.filteredCaseRecords = [];
            this.displayedRecords = [];
            this.isLoading = false;
            this.isInitializing = false;
        }
    }

    get showSpinner() {
        return this.isInitializing || this.isLoading;
    }

    get hasRecords() {
        return this.displayedRecords && this.displayedRecords.length > 0;
    }
    
    get hasMoreRecords() {
        return this.currentDisplayIndex < this.filteredCaseRecords.length;
    }

    get enrichedCaseRecords() {
        return this.displayedRecords.map(caseItem => {
            const isActive = caseItem.id === this.currentRecordId;
            const isUnworked = caseItem.isUnworked === true;
            
            let rowClass = 'case-row';
            if (isActive) {
                rowClass = 'case-row active-record';
            } else if (isUnworked) {
                rowClass = 'case-row unworked-case';
            }
            
            return {
                ...caseItem,
                isActive: isActive,
                isUnworked: isUnworked,
                rowClass: rowClass,
                displayFields: this.getDisplayFields(caseItem)
            };
        });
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
        // Use the field label from the Apex response if available
        if (this.fieldLabels && this.fieldLabels[fieldApiName]) {
            return this.fieldLabels[fieldApiName];
        }
        
        // Fallback to parsing API name if label not found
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
        // Check if value is a datetime string and format it
        if (typeof value === 'string' && this.isDateTime(value)) {
            return this.formatDateTime(value);
        }
        return String(value);
    }
    
    /**
     * Check if a string value is a datetime in Salesforce ISO format
     */
    isDateTime(value) {
        // Salesforce datetime format: 2026-02-13T21:00:00.000Z or 2026-02-13T21:00:00.000+0000
        const dateTimePattern = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{3})?([+-]\d{4}|Z)?$/;
        return dateTimePattern.test(value);
    }
    
    /**
     * Format a datetime string to a user-friendly format: MM/DD/YYYY h:mmAM/PM
     */
    formatDateTime(value) {
        try {
            const date = new Date(value);
            
            // Check if date is valid
            if (isNaN(date.getTime())) {
                return value;
            }
            
            // Format as "MM/DD/YYYY h:mmAM/PM"
            const month = String(date.getMonth() + 1).padStart(2, '0');
            const day = String(date.getDate()).padStart(2, '0');
            const year = date.getFullYear();
            let hours = date.getHours();
            const minutes = String(date.getMinutes()).padStart(2, '0');
            const ampm = hours >= 12 ? 'PM' : 'AM';
            
            // Convert to 12-hour format
            hours = hours % 12;
            hours = hours ? hours : 12; // 0 should be 12
            
            return `${month}/${day}/${year} ${hours}:${minutes}${ampm}`;
        } catch (error) {
            console.error('Error formatting datetime:', error);
            return value;
        }
    }
    
    sortRecords(records, orderInfo) {
        if (!records || records.length === 0 || !orderInfo || orderInfo.length === 0) {
            return records;
        }
        
        // Create a copy to avoid mutating original
        const sortedRecords = [...records];
        
        sortedRecords.sort((a, b) => {
            // Apply sorting for each order criterion
            for (const order of orderInfo) {
                const fieldApiName = order.fieldApiName;
                const isAscending = order.isAscending;
                
                // Get field values from both records
                const aValue = a.fields[fieldApiName];
                const bValue = b.fields[fieldApiName];
                
                // Handle null values - nulls go to the end
                if (aValue === null || aValue === undefined) {
                    if (bValue === null || bValue === undefined) continue;
                    return 1;
                }
                if (bValue === null || bValue === undefined) {
                    return -1;
                }
                
                // Compare values
                let comparison = 0;
                
                if (typeof aValue === 'string' && typeof bValue === 'string') {
                    comparison = aValue.localeCompare(bValue);
                } else if (typeof aValue === 'number' && typeof bValue === 'number') {
                    comparison = aValue - bValue;
                } else if (aValue instanceof Date && bValue instanceof Date) {
                    comparison = aValue.getTime() - bValue.getTime();
                } else {
                    // Fallback to string comparison
                    comparison = String(aValue).localeCompare(String(bValue));
                }
                
                // Apply sort direction
                if (comparison !== 0) {
                    return isAscending ? comparison : -comparison;
                }
                
                // If equal, continue to next sort criterion
            }
            
            return 0;
        });
        
        return sortedRecords;
    }

    handleListViewChange(event) {
        const selectedValue = event.detail.value;
        this.selectedListViewId = selectedValue;
        
        // Find the selected list view option to get its API name
        const selectedOption = this.listViewOptions.find(opt => opt.value === selectedValue);
        if (selectedOption) {
            this.selectedListViewApiName = selectedOption.apiName;
            this.selectedListViewApiNames = [selectedOption.apiName];
            console.log('🔄 List view changed to:', {
                label: selectedOption.label,
                id: selectedValue,
                apiName: selectedOption.apiName
            });
        }
        
        this.error = undefined;
        this.searchTerm = '';
        this.stopAutoRefresh();
        
        // Setting selectedListViewApiName will trigger the @wire(getListInfoByName) automatically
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