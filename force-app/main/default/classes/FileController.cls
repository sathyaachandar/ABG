public with sharing class FileController {
    
    @AuraEnabled(cacheable=true)
    public static List<FileWrapper> fetchFiles(Id recordId) {
        List<FileWrapper> results = new List<FileWrapper>();
		 // Step 1: Collect Case + related EmailMessage IDs
    	Set<Id> relatedIds = new Set<Id>{recordId};

    	// Fetch EmailMessage records related to the Case
    	for (EmailMessage em : [SELECT Id FROM EmailMessage WHERE ParentId = :recordId OR Legacy_Parent__c = :recordId]) {
        	relatedIds.add(em.Id);
    	}
        
        // Step 1: Get the document links
        List<ContentDocumentLink> links = [
            SELECT ContentDocumentId,
            ContentDocument.Title,
            ContentDocument.FileExtension,
            ContentDocument.LatestPublishedVersionId,
            ContentDocument.LatestPublishedVersion.ContentSize
            FROM ContentDocumentLink
            WHERE LinkedEntityId IN :relatedIds
        ];
        Set<Id> processedDocIds = new Set<Id>();
        
        // Step 2: Filter PDF, Image, and Word document files
        Set<String> allowedExtensions = new Set<String>{
            'pdf', 'jpg', 'jpeg', 'png', 'gif', 'doc', 'docx'
                };
                    
                    for (ContentDocumentLink link : links) {
                        if (processedDocIds.contains(link.ContentDocumentId)) {
        					continue;
    					}
    					processedDocIds.add(link.ContentDocumentId);
                        String ext = link.ContentDocument.FileExtension?.toLowerCase();
                        if (!allowedExtensions.contains(ext)) {
                            continue; // Skip non-matching files
                        }
                        
                        String versionId = link.ContentDocument.LatestPublishedVersionId;
                        
                        // Get ContentSize in KB
                        Integer sizeBytes = link.ContentDocument.LatestPublishedVersion.ContentSize;
                        Integer sizeKB = sizeBytes != null ? (Integer)Math.round((Decimal.valueOf(sizeBytes) / 1024)) : 0;
                        
                        String previewUrl = '/sfc/servlet.shepherd/version/renditionDownload?rendition=THUMB720BY480&versionId=' + versionId + '&operationContext=CHATTER&contentId=' + link.ContentDocumentId;
                        
                        results.add(new FileWrapper(
                            link.ContentDocumentId,
                            link.ContentDocument.Title,
                            previewUrl,
                            versionId,
                            ext,
                            String.valueOf(sizeKB)
                        ));
                    }
        
        return results;
    }
    
    
    @AuraEnabled(cacheable=true)
    public static Map<ID, String> getRelatedFilesByRecordId(String recordId) {
        List<ContentDocumentLink> files = [
            SELECT ContentDocumentId 
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :recordId
        ];
        
        List<ID> fileIDs = new List<ID>();
        for (ContentDocumentLink docLink : files) {
            fileIDs.add(docLink.ContentDocumentId);
        }
        
        List<ContentVersion> docs = [
            SELECT ContentDocumentId, FileExtension, Title 
            FROM ContentVersion 
            WHERE ContentDocumentId IN :fileIDs AND FileExtension = 'pdf'
        ];
        
        Map<ID, String> mapIdTitle = new Map<ID, String>();
        for (ContentVersion docLink : docs) {
            mapIdTitle.put(docLink.ContentDocumentId, docLink.Title);
        }
        
        return mapIdTitle;
    }
    
    public class FileWrapper {
        @AuraEnabled public String ContentDocumentId;
        @AuraEnabled public String Title;
        @AuraEnabled public String ViewUrl;
        @AuraEnabled public String VersionId;
        @AuraEnabled public String FileExtension;
        @AuraEnabled public String ContentSizeKB;
        
        public FileWrapper(String id, String title, String viewUrl, String versionId, String extension, String sizeKB) {
            this.ContentDocumentId = id;
            this.Title = title;
            this.ViewUrl = viewUrl;
            this.VersionId = versionId;
            this.FileExtension = extension;
            this.ContentSizeKB = sizeKB;
        }
    }
}