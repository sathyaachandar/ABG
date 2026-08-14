@isTest
private class PreviewDocControllerTest {
    
    @TestSetup
    static void setupTestData() {
        // Create test content versions for different file types
        ContentVersion pdfFile = new ContentVersion(
            Title = 'Test PDF',
            PathOnClient = 'TestFile.pdf',
            VersionData = Blob.valueOf('Test PDF Content'),
            IsMajorVersion = true
        );
        
        ContentVersion docxFile = new ContentVersion(
            Title = 'Test DOCX',
            PathOnClient = 'TestFile.docx',
            VersionData = Blob.valueOf('Test DOCX Content'),
            IsMajorVersion = true
        );
        
        ContentVersion jpgFile = new ContentVersion(
            Title = 'Test JPG',
            PathOnClient = 'TestFile.jpg',
            VersionData = Blob.valueOf('Test JPG Content'),
            IsMajorVersion = true
        );
        
        ContentVersion pngFile = new ContentVersion(
            Title = 'Test PNG',
            PathOnClient = 'TestFile.png',
            VersionData = Blob.valueOf('Test PNG Content'),
            IsMajorVersion = true
        );
        
        insert new List<ContentVersion>{pdfFile, docxFile, jpgFile, pngFile};
    }
    
    private static ContentVersion getContentVersion(String title) {
        return [SELECT Id, ContentDocumentId, VersionData FROM ContentVersion WHERE Title = :title LIMIT 1];
    }
    
    private static void setupCurrentPage(String versionId, String contentId, String ext) {
        // Create a mock page reference
        PageReference pageRef = Page.previewDoc;
        pageRef.getParameters().put('versionId', versionId);
        if (contentId != null) pageRef.getParameters().put('contentId', contentId);
        if (ext != null) pageRef.getParameters().put('ext', ext);
        pageRef.getHeaders().put('Host', 'test.salesforce.com');
        Test.setCurrentPage(pageRef);
    }
    
    @isTest
    static void testConstructorWithPDF() {
        ContentVersion pdfFile = getContentVersion('Test PDF');
        
        setupCurrentPage(pdfFile.Id, pdfFile.ContentDocumentId, 'pdf');
        
        Test.startTest();
        PreviewDocController controller = new PreviewDocController();
        Test.stopTest();
        
        System.assertEquals(pdfFile.Id, controller.versionId, 'Version ID should match');
        System.assertEquals(pdfFile.ContentDocumentId, controller.contentId, 'Content ID should match');
        System.assertEquals('pdf', controller.extension, 'Extension should be lowercase');
    }
    
    @isTest
    static void testGetBase64Image() {
        ContentVersion pdfFile = getContentVersion('Test PDF');
        
        setupCurrentPage(pdfFile.Id, null, null);
        
        Test.startTest();
        PreviewDocController controller = new PreviewDocController();
        String base64Data = controller.getBase64Image();
        Test.stopTest();
        
        System.assertNotEquals(null, base64Data, 'Base64 data should not be null');
        // Correct way to compare base64 encoded data
        String expectedBase64 = EncodingUtil.base64Encode(pdfFile.VersionData);
        System.assertEquals(expectedBase64, base64Data, 'Base64 data should match file content');
    }
    
    @isTest
    static void testGetBaseUrlForPDF() {
        ContentVersion pdfFile = getContentVersion('Test PDF');
        
        setupCurrentPage(pdfFile.Id, pdfFile.ContentDocumentId, 'pdf');
        
        Test.startTest();
        PreviewDocController controller = new PreviewDocController();
        String baseUrl = controller.getBaseUrl();
        Test.stopTest();
        
        String expectedUrl = '/sfc/servlet.shepherd/version/renditionDownload?rendition=JPGZ'
            + '&versionId=' + pdfFile.Id
            + '&operationContext=CHATTER'
            + '&contentId=' + pdfFile.ContentDocumentId
            + '&page=';
        
        System.assertEquals(expectedUrl, baseUrl, 'PDF base URL should be constructed correctly');
    }
    
    @isTest
    static void testGetImageUrlsForDocument() {
        ContentVersion pdfFile = getContentVersion('Test PDF');
        
        setupCurrentPage(pdfFile.Id, pdfFile.ContentDocumentId, 'pdf');
        
        Test.startTest();
        PreviewDocController controller = new PreviewDocController();
        List<String> imageUrls = controller.getImageUrls();
        Test.stopTest();
        
        System.assertEquals(10, imageUrls.size(), 'Should generate URLs for 10 pages');
        System.assert(imageUrls[0].startsWith('https://test.salesforce.com'), 
                     'URL should include the host');
        System.assert(imageUrls[0].contains('page=0'), 'First URL should be for page 0');
    }
    
    @isTest
    static void testGetIsDoc() {
        // Test with document types
        Set<String> docTypes = new Set<String>{'pdf', 'doc', 'docx', 'rtf', 'odt', 'ppt', 'pptx'};
        
        for (String ext : docTypes) {
            PreviewDocController controller = new PreviewDocController();
            controller.extension = ext;
            System.assert(controller.getIsDoc(), ext + ' should be considered a document');
        }
        
        // Test with non-document types
        Set<String> nonDocTypes = new Set<String>{'jpg', 'png', 'gif', 'txt', null, ''};
        
        for (String ext : nonDocTypes) {
            PreviewDocController controller = new PreviewDocController();
            controller.extension = ext;
            System.assert(!controller.getIsDoc(), ext + ' should not be considered a document');
        }
    }
    
    @isTest
    static void testGetLightningOrigin() {
        Test.startTest();
        PreviewDocController controller = new PreviewDocController();
        String lightningOrigin = controller.getLightningOrigin();
        Test.stopTest();
        
        String orgDomain = URL.getOrgDomainUrl().toExternalForm();
        String expected = orgDomain.replace('.my.salesforce.com', '.lightning.force.com');
        
        System.assertEquals(expected, lightningOrigin, 'Lightning origin URL should be transformed correctly');
    }
}