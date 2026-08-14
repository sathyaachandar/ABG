/**
* ─────────────────────────────────────────────────────────────────────────────────────────────────┐
* CloneCases
*
* Purpose: To be used by a Flow to clone cases and their related objects
* ──────────────────────────────────────────────────────────────────────────────────────────────────
* @author         Carlos Llort   <carlos.llort@crosspeaksolutions.com>
* @modifiedBy     Carlos Llort   <carlos.llort@crosspeaksolutions.com>
* @maintainedBy   
* @version        1.0
* @created        2025-11-14
* @modified       2024-11-14
* @systemLayer    Invocation 
* @see            
* ──────────────────────────────────────────────────────────────────────────────────────────────────
* @changes
*
* ─────────────────────────────────────────────────────────────────────────────────────────────────┘
*/

public with sharing class CloneCases {
    
    /**
     * Invocable method to clone a Case and its related records
     */
    @InvocableMethod(label='Clone Case with Related Records' description='Clones a Case, its Comments, and Files')
    public static List<CloneResult> cloneCaseWithRelatedRecords(List<CloneRequest> requests) {
        List<CloneResult> results = new List<CloneResult>();
        
        if (requests == null || requests.isEmpty()) {
            return results;
        }
        
        CloneRequest request = requests[0];
        CloneResult result = new CloneResult();
        
        try {
            // Get configuration from metadata
            Clone_Cases_Configuration__mdt config = getConfiguration();
            Set<String> excludedFields = getExcludedFields(config);
            String newCaseStatus = config != null && String.isNotBlank(config.New_Case_Status__c) ? config.New_Case_Status__c : null;
            
            // Clone the Case
            Id newCaseId = cloneCase(request.caseId, excludedFields, newCaseStatus);
            result.newCaseId = newCaseId;
            
            // Clone Case Comments
            cloneCaseComments(request.caseId, newCaseId);
            
            // Clone Files
            List<String> fileErrors = cloneFiles(request.caseId, newCaseId);
            result.failedFileNames = fileErrors;
            result.hasErrors = !fileErrors.isEmpty();
            
            if (result.hasErrors) {
                result.errorMessage = 'Some files could not be cloned: ' + String.join(fileErrors, ', ');
            }
            
        } catch (Exception e) {
            result.hasErrors = true;
            result.errorMessage = 'Error cloning case: ' + e.getMessage();
        }
        
        results.add(result);
        return results;
    }
    
    /**
     * Retrieves configuration from Clone_Cases_Configuration__mdt
     */
    private static Clone_Cases_Configuration__mdt getConfiguration() {
        List<Clone_Cases_Configuration__mdt> configs = [
            SELECT Excluded_Fields__c, New_Case_Status__c
            FROM Clone_Cases_Configuration__mdt 
            WHERE DeveloperName = 'Default' 
            LIMIT 1
        ];
        
        return !configs.isEmpty() ? configs[0] : null;
    }
    
    /**
     * Retrieves excluded fields from Clone_Cases_Configuration__mdt
     */
    private static Set<String> getExcludedFields(Clone_Cases_Configuration__mdt config) {
        Set<String> excludedFields = new Set<String>();
        
        if (config != null && String.isNotBlank(config.Excluded_Fields__c)) {
            List<String> fieldList = config.Excluded_Fields__c.split(',');
            for (String field : fieldList) {
                excludedFields.add(field.trim());
            }
        }
        
        return excludedFields;
    }
    
    /**
     * Clones a Case record excluding specified fields
     */
    private static Id cloneCase(Id caseId, Set<String> excludedFields, String newCaseStatus) {
        // Get all fields for Case object
        Map<String, Schema.SObjectField> fieldMap = Schema.SObjectType.Case.fields.getMap();
        List<String> fieldsToQuery = new List<String>();
        
        for (String fieldName : fieldMap.keySet()) {
            Schema.SObjectField field = fieldMap.get(fieldName);
            Schema.DescribeFieldResult fieldDescribe = field.getDescribe();
            
            // Skip non-creatable fields and excluded fields
            if (fieldDescribe.isCreateable() && !excludedFields.contains(fieldDescribe.getName())) {
                fieldsToQuery.add(fieldDescribe.getName());
            }
        }
        
        // Query the original Case
        String queryString = 'SELECT ' + String.join(fieldsToQuery, ', ') + ' FROM Case WHERE Id = :caseId LIMIT 1';
        Case originalCase = Database.query(queryString);
        
        // Clone the Case
        Case clonedCase = originalCase.clone(false, true, false, false);
        
        // Override Status if specified in metadata
        if (String.isNotBlank(newCaseStatus)) {
            clonedCase.Status = newCaseStatus;
        }
        
        insert clonedCase;
        
        return clonedCase.Id;
    }
    
    /**
     * Clones CaseComment records from original Case to new Case
     */
    private static void cloneCaseComments(Id originalCaseId, Id newCaseId) {
        List<CaseComment> originalComments = [
            SELECT CommentBody, IsPublished, CreatedById
            FROM CaseComment 
            WHERE ParentId = :originalCaseId
        ];
        
        if (originalComments.isEmpty()) {
            return;
        }
        
        List<CaseComment> clonedComments = new List<CaseComment>();
        for (CaseComment comment : originalComments) {
            CaseComment clonedComment = comment.clone(false, true, false, false);
            clonedComment.ParentId = newCaseId;
            clonedComments.add(clonedComment);
        }
        
        if (!clonedComments.isEmpty()) {
            Database.insert(clonedComments, false);
        }
    }
    
    /**
     * Clones Files (ContentVersion) from original Case to new Case
     */
    private static List<String> cloneFiles(Id originalCaseId, Id newCaseId) {
        List<String> failedFileNames = new List<String>();
        
        // Get ContentDocumentLinks for the original Case
        List<ContentDocumentLink> originalLinks = [
            SELECT ContentDocumentId, ContentDocument.LatestPublishedVersionId
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :originalCaseId
        ];
        
        if (originalLinks.isEmpty()) {
            return failedFileNames;
        }
        
        // Get ContentVersionIds
        Set<Id> contentVersionIds = new Set<Id>();
        for (ContentDocumentLink link : originalLinks) {
            if (link.ContentDocument.LatestPublishedVersionId != null) {
                contentVersionIds.add(link.ContentDocument.LatestPublishedVersionId);
            }
        }
        
        if (contentVersionIds.isEmpty()) {
            return failedFileNames;
        }
        
        // Query ContentVersions
        List<ContentVersion> originalVersions = [
            SELECT Title, VersionData, PathOnClient, FileType, FileExtension, 
                   Description, TagCsv, ContentDocumentId
            FROM ContentVersion 
            WHERE Id IN :contentVersionIds
        ];
        
        // Clone ContentVersions
        List<ContentVersion> clonedVersions = new List<ContentVersion>();
        Map<Integer, String> indexToTitleMap = new Map<Integer, String>();
        
        for (Integer i = 0; i < originalVersions.size(); i++) {
            ContentVersion original = originalVersions[i];
            ContentVersion cloned = new ContentVersion();
            cloned.Title = original.Title;
            cloned.VersionData = original.VersionData;
            cloned.PathOnClient = original.PathOnClient;
            cloned.Description = original.Description;
            cloned.TagCsv = original.TagCsv;
            
            clonedVersions.add(cloned);
            indexToTitleMap.put(i, original.Title);
        }
        
        // Insert ContentVersions with partial success
        Database.SaveResult[] saveResults = Database.insert(clonedVersions, false);
        
        List<Id> successfulContentDocumentIds = new List<Id>();
        for (Integer i = 0; i < saveResults.size(); i++) {
            if (saveResults[i].isSuccess()) {
                successfulContentDocumentIds.add(clonedVersions[i].Id);
            } else {
                failedFileNames.add(indexToTitleMap.get(i));
            }
        }
        
        if (successfulContentDocumentIds.isEmpty()) {
            return failedFileNames;
        }
        
        // Query to get ContentDocumentIds for successfully created ContentVersions
        List<ContentVersion> insertedVersions = [
            SELECT ContentDocumentId 
            FROM ContentVersion 
            WHERE Id IN :successfulContentDocumentIds
        ];
        
        // Create ContentDocumentLinks for the new Case
        List<ContentDocumentLink> newLinks = new List<ContentDocumentLink>();
        for (ContentVersion cv : insertedVersions) {
            ContentDocumentLink newLink = new ContentDocumentLink();
            newLink.ContentDocumentId = cv.ContentDocumentId;
            newLink.LinkedEntityId = newCaseId;
            newLink.ShareType = 'V';
            newLink.Visibility = 'AllUsers';
            newLinks.add(newLink);
        }
        
        if (!newLinks.isEmpty()) {
            Database.SaveResult[] linkResults = Database.insert(newLinks, false);
            
            // Track files that failed to link
            for (Integer i = 0; i < linkResults.size(); i++) {
                if (!linkResults[i].isSuccess()) {
                    // Find the corresponding title from insertedVersions
                    Id contentDocId = newLinks[i].ContentDocumentId;
                    for (ContentVersion cv : insertedVersions) {
                        if (cv.ContentDocumentId == contentDocId) {
                            // Find original title
                            for (ContentVersion original : originalVersions) {
                                if (original.ContentDocumentId == contentDocId) {
                                    failedFileNames.add(original.Title);
                                    break;
                                }
                            }
                            break;
                        }
                    }
                }
            }
        }
        
        return failedFileNames;
    }
    
    /**
     * Input wrapper class for the invocable method
     */
    public class CloneRequest {
        @InvocableVariable(label='Case Id' description='The Id of the Case to clone' required=true)
        public Id caseId;
    }
    
    /**
     * Output wrapper class for the invocable method
     */
    public class CloneResult {
        @InvocableVariable(label='New Case Id' description='The Id of the newly created Case')
        public Id newCaseId;
        
        @InvocableVariable(label='Has Errors' description='Indicates if there were any errors during cloning')
        public Boolean hasErrors = false;
        
        @InvocableVariable(label='Error Message' description='Details about any errors that occurred')
        public String errorMessage;
        
        @InvocableVariable(label='Failed File Names' description='List of file names that could not be cloned')
        public List<String> failedFileNames = new List<String>();
    }
}