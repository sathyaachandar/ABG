@isTest
private class MergedPreviewControllerTest {

    @isTest
    static void testConstructorWithFilesParameter() {
        // Setup test data
        String testJson = '[{"id":"0691x000001XyQzAAK","name":"TestFile.pdf","url":"/path/to/file"}]';
        
        // Set up page parameters
        PageReference pageRef = Page.MergedPreviewPage; // Replace with your actual VF page name
        Test.setCurrentPage(pageRef);
        ApexPages.currentPage().getParameters().put('files', testJson);
        
        Test.startTest();
        MergedPreviewController controller = new MergedPreviewController();
        Test.stopTest();
        
        // Verify results
        System.assertEquals(testJson, controller.filesJson, 'filesJson should match the parameter value');
    }
    
    @isTest
    static void testConstructorWithoutFilesParameter() {
        // Set up page with no parameters
        PageReference pageRef = Page.MergedPreviewPage;
        Test.setCurrentPage(pageRef);
        
        Test.startTest();
        MergedPreviewController controller = new MergedPreviewController();
        Test.stopTest();
        
        // Verify results
        System.assertEquals(null, controller.filesJson, 'filesJson should be null when no parameter is provided');
    }
    
    @isTest
    static void testConstructorWithEmptyFilesParameter() {
        // Set up page with empty parameter
        PageReference pageRef = Page.MergedPreviewPage;
        Test.setCurrentPage(pageRef);
        ApexPages.currentPage().getParameters().put('files', '');
        
        Test.startTest();
        MergedPreviewController controller = new MergedPreviewController();
        Test.stopTest();
        
        // Verify results
        System.assertEquals('', controller.filesJson, 'filesJson should be empty string when empty parameter is provided');
    }
    
    @isTest
    static void testConstructorWithMalformedJson() {
        // Setup test data with malformed JSON
        String testJson = '[{"id":"0691x000001XyQzAAK","name":"TestFile.pdf"'; // Missing closing bracket
        
        // Set up page parameters
        PageReference pageRef = Page.MergedPreviewPage;
        Test.setCurrentPage(pageRef);
        ApexPages.currentPage().getParameters().put('files', testJson);
        
        Test.startTest();
        MergedPreviewController controller = new MergedPreviewController();
        Test.stopTest();
        
        // Verify the controller still assigns the value even if it's malformed JSON
        System.assertEquals(testJson, controller.filesJson, 'filesJson should still be assigned even with malformed JSON');
    }
    
    @isTest
    static void testConstructorWithMultipleFiles() {
        // Setup test data with multiple files
        String testJson = '[{"id":"0691x000001XyQzAAK","name":"File1.pdf","url":"/path/to/file1"},' +
                         '{"id":"0691x000001XyQzAAL","name":"File2.pdf","url":"/path/to/file2"}]';
        
        // Set up page parameters
        PageReference pageRef = Page.MergedPreviewPage;
        Test.setCurrentPage(pageRef);
        ApexPages.currentPage().getParameters().put('files', testJson);
        
        Test.startTest();
        MergedPreviewController controller = new MergedPreviewController();
        Test.stopTest();
        
        // Verify results
        System.assertEquals(testJson, controller.filesJson, 'filesJson should handle multiple files');
    }
}