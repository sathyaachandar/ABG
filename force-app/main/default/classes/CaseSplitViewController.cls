/**
* ─────────────────────────────────────────────────────────────────────────────────────────────────┐
* CaseSplitViewController
*
* Purpose: To be used by the LWC component caseSplitView to fetch and filter Case List Views
* ──────────────────────────────────────────────────────────────────────────────────────────────────
* @author         Carlos Llort   <carlos.llort@crosspeaksolutions.com>
* @modifiedBy     Carlos Llort   <carlos.llort@crosspeaksolutions.com>
* @maintainedBy   
* @version        1.0
* @created        2025-12-12
* @modified       2025-12-12
* @systemLayer    Invocation 
* @see            
* ──────────────────────────────────────────────────────────────────────────────────────────────────
* @changes
*
*  16/02/2026 - Carlos Llort - Enhanced error handling and added debug logs for filter processing
* ─────────────────────────────────────────────────────────────────────────────────────────────────┘
*/

public with sharing class CaseSplitViewController {
    
    @AuraEnabled(cacheable=true)
    public static List<ListViewOption> getCaseListViews() {
        List<ListViewOption> listViewOptions = new List<ListViewOption>();
        
        try {
            // SOQL query for ListView - system object, no CRUD check needed
            List<ListView> listViews = [
                SELECT Id, Name, DeveloperName, SobjectType 
                FROM ListView 
                WHERE SobjectType = 'Case' 
                AND IsSoqlCompatible = true
                ORDER BY Name
            ];
            
            for (ListView lv : listViews) {
                listViewOptions.add(new ListViewOption(lv.Id, lv.Name, lv.DeveloperName));
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching list views: ' + e.getMessage());
        }
        
        return listViewOptions;
    }
    
    @AuraEnabled(cacheable=true)
    public static FilteredListViewResult getFilteredCaseListViews() {
        try {
            // Get current user's profile name
            User currentUser = [SELECT Profile.Name FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            String userProfileName = currentUser.Profile.Name;
            
            // Query all metadata records
            List<Case_Component_List_View_Config__mdt> configs = [
                SELECT List_View_Name__c, Profile_Names__c, Is_Default__c
                FROM Case_Component_List_View_Config__mdt
                WHERE Is_Default__c = true
            ];
            
            // Find the default list view name for this user's profile
            // Prioritize specific profile matches over "All"
            String defaultListViewName = null;
            String allProfileDefault = null;
            
            for (Case_Component_List_View_Config__mdt config : configs) {
                if (String.isNotBlank(config.Profile_Names__c) && String.isNotBlank(config.List_View_Name__c)) {
                    // Split comma-separated profile names
                    List<String> profileNames = config.Profile_Names__c.split(',');
                    
                    for (String profileName : profileNames) {
                        String trimmedProfile = profileName.trim();
                        
                        // Check for specific profile match (highest priority)
                        if (trimmedProfile.equalsIgnoreCase(userProfileName)) {
                            defaultListViewName = config.List_View_Name__c;
                            break;
                        }
                        
                        // Store "All" match as fallback
                        if (trimmedProfile.equalsIgnoreCase('All') && allProfileDefault == null) {
                            allProfileDefault = config.List_View_Name__c;
                        }
                    }
                    
                    // If we found a specific match, stop looking
                    if (defaultListViewName != null) {
                        break;
                    }
                }
            }
            
            // Use specific match if found, otherwise use "All" match
            if (defaultListViewName == null && allProfileDefault != null) {
                defaultListViewName = allProfileDefault;
            }
            
            // Query all list views
            List<ListView> allListViews = [
                SELECT Id, Name, DeveloperName, SobjectType 
                FROM ListView 
                WHERE SobjectType = 'Case' 
                AND IsSoqlCompatible = true
                ORDER BY Name
            ];
            
            // Return all list views and find the default by matching Name or DeveloperName
            List<ListViewOption> listViewOptions = new List<ListViewOption>();
            String defaultListViewId = null;
            
            for (ListView lv : allListViews) {
                listViewOptions.add(new ListViewOption(lv.Id, lv.Name, lv.DeveloperName));
                
                // Check if this list view matches the default (by Name or DeveloperName)
                if (defaultListViewName != null) {
                    if (lv.Name.equalsIgnoreCase(defaultListViewName) || 
                        lv.DeveloperName.equalsIgnoreCase(defaultListViewName)) {
                        defaultListViewId = lv.Id;
                    }
                }
            }
            
            return new FilteredListViewResult(listViewOptions, defaultListViewId);
            
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching filtered list views: ' + e.getMessage());
        }
    }
    
    @AuraEnabled
    public static ListViewData getListViewRecords(String listViewId, Integer limitRecords, String filterInfo, String unworkedCriteria) {
        if (String.isBlank(listViewId)) {
            throw new AuraHandledException('List View ID is required');
        }
        
        if (limitRecords == null || limitRecords <= 0) {
            limitRecords = 2000;
        }
        
        try {
            // Get list view metadata - system object, no CRUD check needed
            ListView listView = [
                SELECT Id, Name, SobjectType 
                FROM ListView 
                WHERE Id = :listViewId 
                LIMIT 1
            ];            
            // Get field set fields and labels
            FieldSetResult fieldSetResult = getFieldSetFieldsWithLabels();
            List<String> fieldApiNames = fieldSetResult.fieldApiNames;
            Map<String, String> fieldLabels = fieldSetResult.fieldLabels;
            
            // Build SOQL query - include fields from criteria
            Set<String> fieldsToQuery = new Set<String>{'Id'};
            fieldsToQuery.addAll(fieldApiNames);
            
            // Extract and add fields from unworked criteria
            if (String.isNotBlank(unworkedCriteria)) {
                Set<String> criteriaFields = extractFieldsFromCriteria(unworkedCriteria);
                fieldsToQuery.addAll(criteriaFields);
            }
            
            String soql = 'SELECT ' + String.join(new List<String>(fieldsToQuery), ', ') + ' FROM Case';
            
            // Parse and apply filter info if provided
            if (String.isNotBlank(filterInfo) && filterInfo != 'null') {
                String whereClause = buildWhereClause(filterInfo);
                if (String.isNotBlank(whereClause)) {
                    soql += ' WHERE ' + whereClause;
                }
            }
            
            soql += ' ORDER BY CreatedDate DESC LIMIT :limitRecords';
            
            System.debug('Final SOQL: ' + soql);
            
            List<Case> cases = Database.query(soql);
            
            // Transform to wrapper and evaluate unworked criteria
            List<CaseRecord> caseRecords = new List<CaseRecord>();
            
            for (Case c : cases) {
                Boolean isUnworked = false;
                if (String.isNotBlank(unworkedCriteria)) {
                    isUnworked = evaluateUnworkedCriteria(c, unworkedCriteria);
                }
                caseRecords.add(new CaseRecord(c, fieldApiNames, isUnworked));
            }
            
            System.debug('Queried ' + cases.size() + ' cases for list view: ' + listView.Name);
            
            return new ListViewData(listView.Name, caseRecords, fieldApiNames, fieldLabels);
            
        } catch (Exception e) {
            System.debug('Error in getListViewRecords: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            throw new AuraHandledException('Error fetching records: ' + e.getMessage());
        }
    }
    
    private static String buildWhereClause(String filterInfoJson) {
        try {
            System.debug('=== buildWhereClause START ===');
            System.debug('filterInfoJson: ' + filterInfoJson);
            
            Map<String, Object> filterInfo = (Map<String, Object>)JSON.deserializeUntyped(filterInfoJson);
            List<Object> filteredByInfo = (List<Object>)filterInfo.get('filteredByInfo');
            
            System.debug('filteredByInfo count: ' + (filteredByInfo != null ? filteredByInfo.size() : 0));
            
            List<String> scopeConditions = new List<String>();
            List<String> filterConditions = new List<String>();
            
            // Handle scope filters (ownership) - these go into a separate list
            Map<String, Object> scope = (Map<String, Object>)filterInfo.get('scope');
            if (scope != null && scope.get('entityId') != null) {
                String entityId = (String)scope.get('entityId');
                String scopeCondition = 'OwnerId = \'' + String.escapeSingleQuotes(entityId) + '\'';
                scopeConditions.add(scopeCondition);
                System.debug('Scope condition: ' + scopeCondition);
            }
            
            // Handle regular filters - these are indexed 1, 2, 3... in the filter logic
            if (filteredByInfo != null && !filteredByInfo.isEmpty()) {
                Integer filterIndex = 0;
                for (Object filterObj : filteredByInfo) {
                    filterIndex++;
                    Map<String, Object> filter = (Map<String, Object>)filterObj;
                    String fieldApiName = (String)filter.get('fieldApiName');
                    String operatorValue = (String)filter.get('operator');
                    Object value = filter.get('value');
                    
                    System.debug('Filter ' + filterIndex + ': field=' + fieldApiName + ', operator=' + operatorValue + ', value=' + value + ', valueType=' + (value != null ? String.valueOf(value).left(50) : 'null'));
                    
                    if (String.isBlank(fieldApiName)) {
                        System.debug('Filter ' + filterIndex + ' SKIPPED (blank fieldApiName)');
                        continue;
                    }
                    
                    String condition = buildCondition(fieldApiName, operatorValue, value);
                    System.debug('Filter ' + filterIndex + ' generated condition: ' + (String.isNotBlank(condition) ? condition : 'EMPTY STRING'));
                    
                    if (String.isNotBlank(condition)) {
                        filterConditions.add(condition);
                    }
                }
            }
            
            System.debug('Total filterConditions: ' + filterConditions.size());
            System.debug('filterConditions list: ' + filterConditions);
            
            if (scopeConditions.isEmpty() && filterConditions.isEmpty()) {
                System.debug('=== buildWhereClause END (EMPTY - no conditions) ===');
                return '';
            }
            
            // Apply filter logic if exists
            String filterLogicString = (String)filterInfo.get('filterLogicString');
            System.debug('filterLogicString: ' + filterLogicString);
            String filtersClause;
            
            if (String.isNotBlank(filterLogicString) && !filterConditions.isEmpty()) {
                // Replace 1, 2, 3... with actual filter conditions
                filtersClause = filterLogicString;
                for (Integer i = 0; i < filterConditions.size(); i++) {
                    filtersClause = filtersClause.replace(String.valueOf(i + 1), '(' + filterConditions[i] + ')');
                }
                System.debug('Applied filter logic: ' + filtersClause);
            } else if (!filterConditions.isEmpty()) {
                // Default to AND logic
                filtersClause = String.join(filterConditions, ' AND ');
                System.debug('Default AND logic: ' + filtersClause);
            } else {
                filtersClause = '';
            }
            
            // Combine scope and filters
            String finalWhereClause;
            if (!scopeConditions.isEmpty() && String.isNotBlank(filtersClause)) {
                finalWhereClause = scopeConditions[0] + ' AND (' + filtersClause + ')';
            } else if (!scopeConditions.isEmpty()) {
                finalWhereClause = scopeConditions[0];
            } else {
                finalWhereClause = filtersClause;
            }
            
            System.debug('=== buildWhereClause END ===');
            System.debug('Final WHERE clause: ' + finalWhereClause);
            
            return finalWhereClause;
            
        } catch (Exception e) {
            System.debug('ERROR in buildWhereClause: ' + e.getMessage());
            return '';
        }
    }
    
    private static Boolean evaluateUnworkedCriteria(Case caseRecord, String criteria) {
        if (String.isBlank(criteria)) {
            return false;
        }
        
        try {
            return evaluateExpression(caseRecord, criteria.trim());
        } catch (Exception e) {
            System.debug('Error evaluating unworked criteria: ' + e.getMessage());
            return false;
        }
    }
    
    private static Boolean evaluateExpression(Case caseRecord, String expression) {
        expression = expression.trim();
        
        // Handle OR logic (lowest precedence)
        if (expression.containsIgnoreCase(' OR ')) {
            List<String> orParts = expression.split('(?i) OR ');
            for (String part : orParts) {
                if (evaluateExpression(caseRecord, part.trim())) {
                    return true;
                }
            }
            return false;
        }
        
        // Handle AND logic (higher precedence)
        if (expression.containsIgnoreCase(' AND ')) {
            List<String> andParts = expression.split('(?i) AND ');
            for (String part : andParts) {
                if (!evaluateExpression(caseRecord, part.trim())) {
                    return false;
                }
            }
            return true;
        }
        
        // Single expression - evaluate it
        return evaluateSingleExpression(caseRecord, expression);
    }
    
    private static Boolean evaluateSingleExpression(Case caseRecord, String expression) {
        // Remove parentheses
        expression = expression.replaceAll('[\\(\\)]', '').trim();
        
        // Parse the expression (e.g., 'Status = "New"' or 'Status_Modified_Datetime__c != LastModifiedDate')
        if (expression.contains('!=')) {
            List<String> parts = expression.split('!=', 2);
            String fieldName = parts[0].trim();
            String value = parts[1].trim();
            
            Object fieldValue = getFieldValue(caseRecord, fieldName);
            
            if (value.equalsIgnoreCase('null')) {
                return fieldValue != null;
            }
            
            // Check if value is another field name (no quotes) or a literal value (with quotes)
            if (value.startsWith('"') || value.startsWith('\'')) {
                // It's a literal string value
                String compareValue = value.replaceAll('["\']', '').trim();
                return fieldValue != null && String.valueOf(fieldValue) != compareValue;
            } else {
                // It's a field reference - get the value from the other field
                Object otherFieldValue = getFieldValue(caseRecord, value);
                
                // Compare datetime or other field types
                if (fieldValue == null || otherFieldValue == null) {
                    return fieldValue != otherFieldValue; // One is null, other isn't
                }
                
                // For datetime comparison, convert to string
                String fieldStr = String.valueOf(fieldValue);
                String otherStr = String.valueOf(otherFieldValue);
                
                return fieldStr != otherStr;
            }
        } else if (expression.contains('=')) {
            List<String> parts = expression.split('=', 2);
            String fieldName = parts[0].trim();
            String value = parts[1].trim();
            
            Object fieldValue = getFieldValue(caseRecord, fieldName);
            
            if (value.equalsIgnoreCase('null')) {
                return fieldValue == null;
            }
            
            // Check if value is another field name (no quotes) or a literal value (with quotes)
            if (value.startsWith('"') || value.startsWith('\'')) {
                // It's a literal string value
                String compareValue = value.replaceAll('["\']', '').trim();
                return fieldValue != null && String.valueOf(fieldValue) == compareValue;
            } else {
                // It's a field reference - get the value from the other field
                Object otherFieldValue = getFieldValue(caseRecord, value);
                
                // Compare datetime or other field types
                if (fieldValue == null && otherFieldValue == null) {
                    return true; // Both null
                }
                if (fieldValue == null || otherFieldValue == null) {
                    return false; // One is null, other isn't
                }
                
                // For datetime comparison, convert to string
                String fieldStr = String.valueOf(fieldValue);
                String otherStr = String.valueOf(otherFieldValue);
                
                return fieldStr == otherStr;
            }
        }
        
        return false;
    }
    
    private static Object getFieldValue(Case caseRecord, String fieldName) {
        try {
            return caseRecord.get(fieldName);
        } catch (Exception e) {
            return null;
        }
    }
    
    private static Set<String> extractFieldsFromCriteria(String criteria) {
        Set<String> fields = new Set<String>();
        
        if (String.isBlank(criteria)) {
            return fields;
        }
        
        // Remove parentheses and quotes to isolate field names
        String cleaned = criteria;
        cleaned = cleaned.replace('(', ' ');
        cleaned = cleaned.replace(')', ' ');
        cleaned = cleaned.replaceAll('"[^"]*"', ' '); // Remove double-quoted values
        cleaned = cleaned.replaceAll('\'[^\']*\'', ' '); // Remove single-quoted values
        
        // Replace operators with spaces
        cleaned = cleaned.replace('!=', ' ');
        cleaned = cleaned.replace('=', ' ');
        cleaned = cleaned.replace(' AND ', ' ');
        cleaned = cleaned.replace(' OR ', ' ');
        cleaned = cleaned.replace(' and ', ' ');
        cleaned = cleaned.replace(' or ', ' ');
        
        // Split by whitespace
        List<String> tokens = cleaned.split('\\s+');
        
        Pattern fieldPattern = Pattern.compile('[a-zA-Z][a-zA-Z0-9_]*');
        
        for (String token : tokens) {
            token = token.trim();
            if (String.isBlank(token)) {
                continue;
            }
            
            // Field names typically contain letters, underscores, and end with __c for custom fields
            Matcher m = fieldPattern.matcher(token);
            if (m.matches()) {
                // Exclude common keywords
                String tokenLower = token.toLowerCase();
                if (tokenLower != 'null' && 
                    tokenLower != 'true' && 
                    tokenLower != 'false' &&
                    tokenLower != 'and' &&
                    tokenLower != 'or') {
                    fields.add(token);
                }
            }
        }
        
        return fields;
    }
    
    private static String buildCondition(String fieldApiName, String operatorValue, Object value) {
        System.debug('=== buildCondition CALLED ===');
        System.debug('buildCondition: field=' + fieldApiName + ', operator=' + operatorValue + ', value=' + value);
        
        // Normalize operator to lowercase for case-insensitive matching
        String operator = operatorValue != null ? operatorValue.toLowerCase() : '';
        
        if (operator == 'equals' || operator == 'equal') {
            // Handle array of values (from operandLabels)
            if (value instanceof List<Object>) {
                List<Object> values = (List<Object>)value;
                System.debug('Value is List with size: ' + values.size());
                if (values.isEmpty()) {
                    System.debug('Returning empty - values list is empty');
                    return '';
                }
                if (values.size() == 1) {
                    // Single value
                    Object singleValue = values[0];
                    if (singleValue instanceof String) {
                        return fieldApiName + ' = \'' + String.escapeSingleQuotes((String)singleValue) + '\'';
                    } else if (singleValue instanceof Boolean) {
                        return fieldApiName + ' = ' + singleValue;
                    }
                } else {
                    // Multiple values - use IN clause
                    List<String> quotedValues = new List<String>();
                    for (Object v : values) {
                        if (v instanceof String) {
                            quotedValues.add('\'' + String.escapeSingleQuotes((String)v) + '\'');
                        }
                    }
                    return fieldApiName + ' IN (' + String.join(quotedValues, ', ') + ')';
                }
            } else if (value instanceof String) {
                return fieldApiName + ' = \'' + String.escapeSingleQuotes((String)value) + '\'';
            } else if (value instanceof Boolean) {
                return fieldApiName + ' = ' + value;
            } else if (value == null) {
                return fieldApiName + ' = null';
            }
        } else if (operator == 'notequal' || operator == 'notequals') {
            System.debug('Operator is notEqual/NotEquals');
            // Handle array of values for NOT IN
            if (value instanceof List<Object>) {
                List<Object> values = (List<Object>)value;
                System.debug('Value is List with size: ' + values.size());
                if (values.isEmpty()) {
                    System.debug('Returning empty - values list is empty');
                    return '';
                }
                if (values.size() == 1) {
                    Object singleValue = values[0];
                    if (singleValue instanceof String) {
                        return fieldApiName + ' != \'' + String.escapeSingleQuotes((String)singleValue) + '\'';
                    }
                } else {
                    List<String> quotedValues = new List<String>();
                    for (Object v : values) {
                        if (v instanceof String) {
                            quotedValues.add('\'' + String.escapeSingleQuotes((String)v) + '\'');
                        }
                    }
                    return fieldApiName + ' NOT IN (' + String.join(quotedValues, ', ') + ')';
                }
            } else if (value instanceof String) {
                return fieldApiName + ' != \'' + String.escapeSingleQuotes((String)value) + '\'';
            } else if (value == null) {
                return fieldApiName + ' != null';
            }
        } else if (operator == 'lessthan') {
            return fieldApiName + ' < ' + value;
        } else if (operator == 'greaterthan') {
            return fieldApiName + ' > ' + value;
        } else if (operator == 'lessorequal' || operator == 'lessequal') {
            return fieldApiName + ' <= ' + value;
        } else if (operator == 'greaterorequal' || operator == 'greaterequal') {
            return fieldApiName + ' >= ' + value;
        } else if (operator == 'contains') {
            // Extract string value from List if needed
            String strValue;
            if (value instanceof List<Object>) {
                List<Object> values = (List<Object>)value;
                if (values.isEmpty()) return '';
                strValue = String.valueOf(values[0]);
            } else {
                strValue = (String)value;
            }
            return fieldApiName + ' LIKE \'%' + String.escapeSingleQuotes(strValue) + '%\'';
        } else if (operator == 'startswith') {
            // Extract string value from List if needed
            String strValue;
            if (value instanceof List<Object>) {
                List<Object> values = (List<Object>)value;
                if (values.isEmpty()) return '';
                strValue = String.valueOf(values[0]);
            } else {
                strValue = (String)value;
            }
            return fieldApiName + ' LIKE \'' + String.escapeSingleQuotes(strValue) + '%\'';
        } else if (operator == 'includes') {
            // Multi-select picklist - extract string value from List if needed
            String strValue;
            if (value instanceof List<Object>) {
                List<Object> values = (List<Object>)value;
                if (values.isEmpty()) return '';
                strValue = String.valueOf(values[0]);
            } else if (value instanceof String) {
                strValue = (String)value;
            } else {
                return '';
            }
            return fieldApiName + ' INCLUDES (\'' + String.escapeSingleQuotes(strValue) + '\')';
        } else if (operator == 'excludes') {
            // Multi-select picklist - extract string value from List if needed
            String strValue;
            if (value instanceof List<Object>) {
                List<Object> values = (List<Object>)value;
                if (values.isEmpty()) return '';
                strValue = String.valueOf(values[0]);
            } else if (value instanceof String) {
                strValue = (String)value;
            } else {
                return '';
            }
            return fieldApiName + ' EXCLUDES (\'' + String.escapeSingleQuotes(strValue) + '\')';
        }
        
        System.debug('Returning empty - no matching operator or value type');
        return '';
    }
    
    @AuraEnabled(cacheable=true)
    public static ListViewData getCaseRecordsByIds(List<String> recordIds) {
        if (recordIds == null || recordIds.isEmpty()) {
            FieldSetResult fieldSetResult = getFieldSetFieldsWithLabels();
            return new ListViewData('', new List<CaseRecord>(), fieldSetResult.fieldApiNames, fieldSetResult.fieldLabels);
        }
        
        try {
            // Get field set fields and labels
            FieldSetResult fieldSetResult = getFieldSetFieldsWithLabels();
            List<String> fieldApiNames = fieldSetResult.fieldApiNames;
            Map<String, String> fieldLabels = fieldSetResult.fieldLabels;
            
            // Query the full records with all fields from field set
            Set<String> fieldsToQuery = new Set<String>{'Id'};
            fieldsToQuery.addAll(fieldApiNames);
            
            String soql = 'SELECT ' + String.join(new List<String>(fieldsToQuery), ', ') + ' ' +
                          'FROM Case ' +
                          'WHERE Id IN :recordIds';
            
            List<Case> cases = Database.query(soql);
            
            // Transform to wrapper
            List<CaseRecord> caseRecords = new List<CaseRecord>();
            for (Case c : cases) {
                caseRecords.add(new CaseRecord(c, fieldApiNames));
            }
            
            return new ListViewData('', caseRecords, fieldApiNames, fieldLabels);
            
        } catch (Exception e) {
            throw new AuraHandledException('Error fetching records: ' + e.getMessage());
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static List<String> getFieldSetFields() {
        FieldSetResult result = getFieldSetFieldsWithLabels();
        return result.fieldApiNames;
    }
    
    @AuraEnabled(cacheable=true)
    public static FieldSetResult getFieldSetFieldsWithLabels() {
        List<String> fieldApiNames = new List<String>();
        Map<String, String> fieldLabels = new Map<String, String>();
        
        try {
            // Get the Default field set from Case object
            Schema.FieldSet fieldSet = Schema.SObjectType.Case.fieldSets.getMap().get('Default');
            
            if (fieldSet != null) {
                // Get Case object field map for field describes
                Map<String, Schema.SObjectField> fieldMap = Schema.SObjectType.Case.fields.getMap();
                
                for (Schema.FieldSetMember field : fieldSet.getFields()) {
                    String fieldPath = field.getFieldPath();
                    String fieldLabel = field.getLabel();
                    
                    // Check if this is a reference field that should be converted to relationship.Name
                    Schema.SObjectField sObjField = fieldMap.get(fieldPath);
                    if (sObjField != null) {
                        Schema.DescribeFieldResult fieldDescribe = sObjField.getDescribe();
                        Schema.DisplayType fieldType = fieldDescribe.getType();
                        
                        // If it's a reference field (lookup/master-detail), automatically query the Name field
                        if (fieldType == Schema.DisplayType.REFERENCE) {
                            String relationshipName = getRelationshipName(fieldPath, fieldDescribe);
                            if (relationshipName != null) {
                                // Query the related record's Name field instead of just the Id
                                String relationshipFieldPath = relationshipName + '.Name';
                                fieldApiNames.add(relationshipFieldPath);
                                // Store the original field label for this relationship query
                                fieldLabels.put(relationshipFieldPath, fieldLabel);
                                continue;
                            }
                        }
                    }
                    
                    // For non-reference fields or if conversion failed, use the original field path
                    fieldApiNames.add(fieldPath);
                    fieldLabels.put(fieldPath, fieldLabel);
                }
            }
            
            // Fallback to basic fields if field set doesn't exist
            if (fieldApiNames.isEmpty()) {
                fieldApiNames.add('CaseNumber');
                fieldLabels.put('CaseNumber', 'Case Number');
                fieldApiNames.add('Subject');
                fieldLabels.put('Subject', 'Subject');
                fieldApiNames.add('Status');
                fieldLabels.put('Status', 'Status');
                fieldApiNames.add('Priority');
                fieldLabels.put('Priority', 'Priority');
                fieldApiNames.add('Owner.Name');
                fieldLabels.put('Owner.Name', 'Case Owner');
            }
        } catch (Exception e) {
            // Fallback to basic fields on error
            fieldApiNames.add('CaseNumber');
            fieldLabels.put('CaseNumber', 'Case Number');
            fieldApiNames.add('Subject');
            fieldLabels.put('Subject', 'Subject');
            fieldApiNames.add('Status');
            fieldLabels.put('Status', 'Status');
            fieldApiNames.add('Priority');
            fieldLabels.put('Priority', 'Priority');
            fieldApiNames.add('Owner.Name');
            fieldLabels.put('Owner.Name', 'Case Owner');
        }
        
        return new FieldSetResult(fieldApiNames, fieldLabels);
    }
    
    /**
     * Helper method to get the relationship name from a reference field
     * Converts AccountId -> Account, ContactId -> Contact, Custom_Lookup__c -> Custom_Lookup__r
     */
    private static String getRelationshipName(String fieldApiName, Schema.DescribeFieldResult fieldDescribe) {
        List<Schema.sObjectType> references = fieldDescribe.getReferenceTo();
        if (references != null && !references.isEmpty()) {
            // For standard fields ending in Id, the relationship name is the field name without 'Id'
            if (fieldApiName.endsWith('Id') && !fieldApiName.endsWith('__c')) {
                return fieldApiName.substring(0, fieldApiName.length() - 2);
            }
            // For custom lookup fields ending in __c, replace with __r
            if (fieldApiName.endsWith('__c')) {
                return fieldApiName.substring(0, fieldApiName.length() - 3) + '__r';
            }
        }
        return null;
    }
    
    @AuraEnabled(cacheable=true)
    public static Integer getRefreshInterval() {
        try {
            // Query custom metadata for refresh interval
            List<Case_Component_General_Config__mdt> configs = [
                SELECT Seconds_to_autorefresh__c 
                FROM Case_Component_General_Config__mdt 
                LIMIT 1
            ];
            
            if (!configs.isEmpty() && configs[0].Seconds_to_autorefresh__c != null) {
                return Integer.valueOf(configs[0].Seconds_to_autorefresh__c);
            }
            
            // Default to 120 seconds if no config found
            return 120;
        } catch (Exception e) {
            // Return default on error
            return 120;
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static GeneralConfig getGeneralConfig() {
        try {
            // Get current user's profile name
            User currentUser = [SELECT Profile.Name FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            String userProfileName = currentUser.Profile.Name;
            
            // Query custom metadata for general configuration
            List<Case_Component_General_Config__mdt> configs = [
                SELECT Seconds_to_autorefresh__c, Max_records_to_display__c, Display_Search_Bar__c, Unworked_Case_Criteria__c, Excluded_Profiles__c
                FROM Case_Component_General_Config__mdt 
                LIMIT 1
            ];
            
            Integer refreshInterval = 120; // Default
            Integer maxRecords = 2000; // Default
            Boolean displaySearchBar = false; // Default
            String unworkedCriteria = null; // Default
            String excludedProfiles = null; // Default
            
            if (!configs.isEmpty()) {
                if (configs[0].Seconds_to_autorefresh__c != null) {
                    refreshInterval = Integer.valueOf(configs[0].Seconds_to_autorefresh__c);
                }
                if (configs[0].Max_records_to_display__c != null) {
                    maxRecords = Integer.valueOf(configs[0].Max_records_to_display__c);
                }
                if (configs[0].Display_Search_Bar__c != null) {
                    displaySearchBar = configs[0].Display_Search_Bar__c;
                }
                if (String.isNotBlank(configs[0].Unworked_Case_Criteria__c)) {
                    unworkedCriteria = configs[0].Unworked_Case_Criteria__c;
                }
                if (String.isNotBlank(configs[0].Excluded_Profiles__c)) {
                    excludedProfiles = configs[0].Excluded_Profiles__c;
                }
            }
            
            return new GeneralConfig(refreshInterval, maxRecords, displaySearchBar, unworkedCriteria, excludedProfiles, userProfileName);
        } catch (Exception e) {
            // Return defaults on error - get user profile for access check even on error
            String userProfileName = '';
            try {
                User currentUser = [SELECT Profile.Name FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
                userProfileName = currentUser.Profile.Name;
            } catch (Exception ex) {
                // Ignore
            }
            return new GeneralConfig(120, 2000, false, null, null, userProfileName);
        }
    }
    
    // Wrapper classes
    public class FieldSetResult {
        @AuraEnabled public List<String> fieldApiNames;
        @AuraEnabled public Map<String, String> fieldLabels;
        
        public FieldSetResult(List<String> fieldApiNames, Map<String, String> fieldLabels) {
            this.fieldApiNames = fieldApiNames;
            this.fieldLabels = fieldLabels;
        }
    }
    
    public class FilteredListViewResult {
        @AuraEnabled public List<ListViewOption> listViews;
        @AuraEnabled public String defaultListViewId;
        
        public FilteredListViewResult(List<ListViewOption> listViews, String defaultListViewId) {
            this.listViews = listViews;
            this.defaultListViewId = defaultListViewId;
        }
    }
    
    public class ListViewOption {
        @AuraEnabled public String value;
        @AuraEnabled public String label;
        @AuraEnabled public String apiName;
        
        public ListViewOption(String value, String label, String apiName) {
            this.value = value;
            this.label = label;
            this.apiName = apiName;
        }
    }
    
    public class GeneralConfig {
        @AuraEnabled public Integer refreshIntervalSeconds;
        @AuraEnabled public Integer maxRecordsToDisplay;
        @AuraEnabled public Boolean displaySearchBar;
        @AuraEnabled public String unworkedCaseCriteria;
        @AuraEnabled public String excludedProfiles;
        @AuraEnabled public String userProfileName;
        
        public GeneralConfig(Integer refreshIntervalSeconds, Integer maxRecordsToDisplay, Boolean displaySearchBar, String unworkedCaseCriteria, String excludedProfiles, String userProfileName) {
            this.refreshIntervalSeconds = refreshIntervalSeconds;
            this.maxRecordsToDisplay = maxRecordsToDisplay;
            this.displaySearchBar = displaySearchBar;
            this.unworkedCaseCriteria = unworkedCaseCriteria;
            this.excludedProfiles = excludedProfiles;
            this.userProfileName = userProfileName;
        }
    }
    
    public class ListViewData {
        @AuraEnabled public String listViewName;
        @AuraEnabled public List<CaseRecord> records;
        @AuraEnabled public List<String> fieldApiNames;
        @AuraEnabled public Map<String, String> fieldLabels;
        
        public ListViewData(String listViewName, List<CaseRecord> records, List<String> fieldApiNames) {
            this.listViewName = listViewName;
            this.records = records;
            this.fieldApiNames = fieldApiNames;
            this.fieldLabels = new Map<String, String>();
        }
        
        public ListViewData(String listViewName, List<CaseRecord> records, List<String> fieldApiNames, Map<String, String> fieldLabels) {
            this.listViewName = listViewName;
            this.records = records;
            this.fieldApiNames = fieldApiNames;
            this.fieldLabels = fieldLabels;
        }
    }
    
    public class CaseRecord {
        @AuraEnabled public String id;
        @AuraEnabled public Map<String, Object> fields;
        @AuraEnabled public Boolean isUnworked;
        
        public CaseRecord(SObject caseObj, List<String> fieldApiNames) {
            this(caseObj, fieldApiNames, false);
        }
        
        public CaseRecord(SObject caseObj, List<String> fieldApiNames, Boolean isUnworked) {
            this.id = (String)caseObj.get('Id');
            this.fields = new Map<String, Object>();
            this.isUnworked = isUnworked;
            
            for (String fieldApiName : fieldApiNames) {
                Object fieldValue = getFieldValue(caseObj, fieldApiName);
                this.fields.put(fieldApiName, fieldValue);
            }
        }
        
        private Object getFieldValue(SObject obj, String fieldPath) {
            if (fieldPath.contains('.')) {
                // Handle relationship fields like Owner.Name
                List<String> parts = fieldPath.split('\\.');
                SObject currentObj = obj;
                
                for (Integer i = 0; i < parts.size() - 1; i++) {
                    currentObj = currentObj.getSObject(parts[i]);
                    if (currentObj == null) {
                        return null;
                    }
                }
                
                return currentObj.get(parts[parts.size() - 1]);
            } else {
                return obj.get(fieldPath);
            }
        }
    }
}