@isTest
private class FileControllerTest {
    
    @TestSetup
    static void setupTestData() {
        // Create a test account
        Account testAccount = new Account(Name = 'Test Account');
        insert testAccount;
        
        // Create test content documents
        ContentVersion cv1 = new ContentVersion(
            Title = 'Test PDF',
            PathOnClient = 'TestPDF.pdf',
            VersionData = Blob.valueOf('Test PDF Content'),
            IsMajorVersion = true
        );
        ContentVersion cv2 = new ContentVersion(
            Title = 'Test Image',
            PathOnClient = 'TestImage.jpg',
            VersionData = Blob.valueOf('Test Image Content'),
            IsMajorVersion = true
        );
        ContentVersion cv3 = new ContentVersion(
            Title = 'Test Word Doc',
            PathOnClient = 'TestDoc.docx',
            VersionData = Blob.valueOf('Test Word Content'),
            IsMajorVersion = true
        );
        ContentVersion cv4 = new ContentVersion(
            Title = 'Invalid File',
            PathOnClient = 'InvalidFile.exe',
            VersionData = Blob.valueOf('Invalid Content'),
            IsMajorVersion = true
        );
        
        insert new List<ContentVersion>{cv1, cv2, cv3, cv4};
        
        // Get the ContentDocumentIds
        List<ContentVersion> contentVersions = [
            SELECT ContentDocumentId 
            FROM ContentVersion 
            WHERE Id IN :new List<Id>{cv1.Id, cv2.Id, cv3.Id, cv4.Id}
        ];
        
        // Link documents to the test account
        List<ContentDocumentLink> links = new List<ContentDocumentLink>();
        for (ContentVersion cv : contentVersions) {
            links.add(new ContentDocumentLink(
                LinkedEntityId = testAccount.Id,
                ContentDocumentId = cv.ContentDocumentId,
                ShareType = 'V'
            ));
        }
        insert links;
    }
    
    @isTest
    static void testFetchFiles() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        List<FileController.FileWrapper> results = FileController.fetchFiles(testAccount.Id);
        Test.stopTest();
        
        // Verify that only PDF, Image and Word files are returned (not the invalid file)
        System.assertEquals(3, results.size(), 'Should return 3 valid files');
        
        // Verify the file types
        Set<String> returnedExtensions = new Set<String>();
        for (FileController.FileWrapper wrapper : results) {
            returnedExtensions.add(wrapper.FileExtension.toLowerCase());
        }
        
        Set<String> expectedExtensions = new Set<String>{'pdf', 'jpg', 'docx'};
        System.assert(returnedExtensions.containsAll(expectedExtensions), 
                     'Should contain all expected file extensions');
        
        // Verify wrapper fields are populated
        for (FileController.FileWrapper wrapper : results) {
            System.assertNotEquals(null, wrapper.ContentDocumentId, 'ContentDocumentId should not be null');
            System.assertNotEquals(null, wrapper.Title, 'Title should not be null');
            System.assertNotEquals(null, wrapper.ViewUrl, 'ViewUrl should not be null');
            System.assertNotEquals(null, wrapper.VersionId, 'VersionId should not be null');
            System.assertNotEquals(null, wrapper.FileExtension, 'FileExtension should not be null');
            System.assertNotEquals(null, wrapper.ContentSizeKB, 'ContentSizeKB should not be null');
        }
    }
    
    @isTest
    static void testFetchFilesWithNoFiles() {
        // Create an account with no files
        Account emptyAccount = new Account(Name = 'Empty Account');
        insert emptyAccount;
        
        Test.startTest();
        List<FileController.FileWrapper> results = FileController.fetchFiles(emptyAccount.Id);
        Test.stopTest();
        
        System.assertEquals(0, results.size(), 'Should return empty list for account with no files');
    }
    
    @isTest
    static void testGetRelatedFilesByRecordId() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        Map<ID, String> results = FileController.getRelatedFilesByRecordId(testAccount.Id);
        Test.stopTest();
        
        // Verify only PDF files are returned
        System.assertEquals(1, results.size(), 'Should return only PDF files');
        
        // Verify the PDF file is included
        ContentVersion pdfVersion = [
            SELECT ContentDocumentId, Title 
            FROM ContentVersion 
            WHERE Title = 'Test PDF'
            LIMIT 1
        ];
        
        System.assert(results.containsKey(pdfVersion.ContentDocumentId), 
                     'Should contain the PDF document');
        System.assertEquals('Test PDF', results.get(pdfVersion.ContentDocumentId), 
                          'Title should match');
    }
    
    @isTest
    static void testGetRelatedFilesByRecordIdWithNoPDFs() {
        // Create an account with no PDFs
        Account noPdfAccount = new Account(Name = 'No PDF Account');
        insert noPdfAccount;
        
        // Add a non-PDF file
        ContentVersion cv = new ContentVersion(
            Title = 'Test JPG',
            PathOnClient = 'Test.jpg',
            VersionData = Blob.valueOf('Test Content'),
            IsMajorVersion = true
        );
        insert cv;
        
        ContentVersion insertedCv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        ContentDocumentLink link = new ContentDocumentLink(
            LinkedEntityId = noPdfAccount.Id,
            ContentDocumentId = insertedCv.ContentDocumentId,
            ShareType = 'V'
        );
        insert link;
        
        Test.startTest();
        Map<ID, String> results = FileController.getRelatedFilesByRecordId(noPdfAccount.Id);
        Test.stopTest();
        
        System.assertEquals(0, results.size(), 'Should return empty map when no PDFs exist');
    }
    
    @isTest
    static void testFileWrapperClass() {
        // Test the wrapper class constructor and properties
        FileController.FileWrapper wrapper = new FileController.FileWrapper(
            '123', 
            'Test File', 
            'http://example.com', 
            '456', 
            'pdf', 
            '1024'
        );
        
        System.assertEquals('123', wrapper.ContentDocumentId, 'ContentDocumentId should match');
        System.assertEquals('Test File', wrapper.Title, 'Title should match');
        System.assertEquals('http://example.com', wrapper.ViewUrl, 'ViewUrl should match');
        System.assertEquals('456', wrapper.VersionId, 'VersionId should match');
        System.assertEquals('pdf', wrapper.FileExtension, 'FileExtension should match');
        System.assertEquals('1024', wrapper.ContentSizeKB, 'ContentSizeKB should match');
    }
}