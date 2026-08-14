@isTest
private class CloneCasesTest {
    
    @TestSetup
    static void setupTestData() {
        // Create a test Case
        Case testCase = new Case(
            Subject = 'Test Case for Cloning',
            Description = 'This is a test case description',
            Status = 'New',
            Origin = 'Web',
            Priority = 'Medium'
        );
        insert testCase;
        
        // Create CaseComments
        List<CaseComment> comments = new List<CaseComment>();
        comments.add(new CaseComment(
            ParentId = testCase.Id,
            CommentBody = 'First test comment',
            IsPublished = true
        ));
        comments.add(new CaseComment(
            ParentId = testCase.Id,
            CommentBody = 'Second test comment',
            IsPublished = false
        ));
        insert comments;
        
        // Create a ContentVersion (File)
        ContentVersion cv = new ContentVersion(
            Title = 'Test File',
            PathOnClient = 'TestFile.txt',
            VersionData = Blob.valueOf('Test file content'),
            IsMajorVersion = true
        );
        insert cv;
        
        // Get the ContentDocumentId
        ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1];
        
        // Link the file to the Case
        ContentDocumentLink cdl = new ContentDocumentLink(
            ContentDocumentId = insertedCV.ContentDocumentId,
            LinkedEntityId = testCase.Id,
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        insert cdl;
    }
    
    @isTest
    static void testCloneCaseWithAllRelatedRecords() {
        // Get the test case
        Case originalCase = [SELECT Id FROM Case LIMIT 1];
        
        // Prepare request
        CloneCases.CloneRequest request = new CloneCases.CloneRequest();
        request.caseId = originalCase.Id;
        
        Test.startTest();
        List<CloneCases.CloneResult> results = CloneCases.cloneCaseWithRelatedRecords(
            new List<CloneCases.CloneRequest>{ request }
        );
        Test.stopTest();
        
        // Verify results
        System.assertEquals(1, results.size(), 'Should return one result');
        CloneCases.CloneResult result = results[0];
        System.assertNotEquals(null, result.newCaseId, 'New Case Id should not be null');
        System.assertNotEquals(originalCase.Id, result.newCaseId, 'New Case Id should be different from original');
        
        // Verify the cloned Case exists
        Case clonedCase = [SELECT Id, Subject, Description, Status, Origin, Priority FROM Case WHERE Id = :result.newCaseId];
        Case origCase = [SELECT Subject, Description, Status, Origin, Priority FROM Case WHERE Id = :originalCase.Id];
        
        System.assertEquals(origCase.Subject, clonedCase.Subject, 'Subject should be cloned');
        System.assertEquals(origCase.Description, clonedCase.Description, 'Description should be cloned');
        System.assertEquals(origCase.Status, clonedCase.Status, 'Status should be cloned');
        
        // Verify CaseComments were cloned
        List<CaseComment> clonedComments = [SELECT CommentBody, IsPublished FROM CaseComment WHERE ParentId = :result.newCaseId];
        System.assertEquals(2, clonedComments.size(), 'Should have 2 cloned comments');
        
        // Verify Files were cloned
        List<ContentDocumentLink> clonedLinks = [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :result.newCaseId];
        System.assertEquals(1, clonedLinks.size(), 'Should have 1 cloned file');
        
        // Verify no errors
        System.assertEquals(false, result.hasErrors, 'Should not have errors');
        System.assertEquals(0, result.failedFileNames.size(), 'Should have no failed files');
    }
    
    @isTest
    static void testCloneCaseWithoutRelatedRecords() {
        // Create a Case without comments or files
        Case simpleCase = new Case(
            Subject = 'Simple Test Case',
            Status = 'New'
        );
        insert simpleCase;
        
        // Prepare request
        CloneCases.CloneRequest request = new CloneCases.CloneRequest();
        request.caseId = simpleCase.Id;
        
        Test.startTest();
        List<CloneCases.CloneResult> results = CloneCases.cloneCaseWithRelatedRecords(
            new List<CloneCases.CloneRequest>{ request }
        );
        Test.stopTest();
        
        // Verify results
        System.assertEquals(1, results.size(), 'Should return one result');
        CloneCases.CloneResult result = results[0];
        System.assertNotEquals(null, result.newCaseId, 'New Case Id should not be null');
        
        // Verify no comments
        List<CaseComment> clonedComments = [SELECT Id FROM CaseComment WHERE ParentId = :result.newCaseId];
        System.assertEquals(0, clonedComments.size(), 'Should have no comments');
        
        // Verify no files
        List<ContentDocumentLink> clonedLinks = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :result.newCaseId];
        System.assertEquals(0, clonedLinks.size(), 'Should have no files');
        
        // Verify no errors
        System.assertEquals(false, result.hasErrors, 'Should not have errors');
    }
    
    @isTest
    static void testCloneCaseWithEmptyRequest() {
        Test.startTest();
        List<CloneCases.CloneResult> results = CloneCases.cloneCaseWithRelatedRecords(
            new List<CloneCases.CloneRequest>()
        );
        Test.stopTest();
        
        // Verify empty results
        System.assertEquals(0, results.size(), 'Should return empty list for empty request');
    }
    
    @isTest
    static void testCloneCaseWithNullRequest() {
        Test.startTest();
        List<CloneCases.CloneResult> results = CloneCases.cloneCaseWithRelatedRecords(null);
        Test.stopTest();
        
        // Verify empty results
        System.assertEquals(0, results.size(), 'Should return empty list for null request');
    }
    
    @isTest
    static void testCloneCaseWithInvalidCaseId() {
        // Prepare request with invalid Case Id
        CloneCases.CloneRequest request = new CloneCases.CloneRequest();
        request.caseId = '500000000000000AAA'; // Invalid Id
        
        Test.startTest();
        List<CloneCases.CloneResult> results = CloneCases.cloneCaseWithRelatedRecords(
            new List<CloneCases.CloneRequest>{ request }
        );
        Test.stopTest();
        
        // Verify error handling
        System.assertEquals(1, results.size(), 'Should return one result');
        CloneCases.CloneResult result = results[0];
        System.assertEquals(true, result.hasErrors, 'Should have errors');
        System.assertNotEquals(null, result.errorMessage, 'Error message should not be null');
        System.assertEquals(null, result.newCaseId, 'New Case Id should be null on error');
    }
    
    @isTest
    static void testExcludedFieldsFromMetadata() {
        // Note: This test assumes the metadata exists in the org
        // If Clone_Cases_Configuration__mdt with DeveloperName 'Default' doesn't exist,
        // the excluded fields will simply be empty, which is a valid scenario
        
        Case testCase = [SELECT Id FROM Case LIMIT 1];
        
        CloneCases.CloneRequest request = new CloneCases.CloneRequest();
        request.caseId = testCase.Id;
        
        Test.startTest();
        List<CloneCases.CloneResult> results = CloneCases.cloneCaseWithRelatedRecords(
            new List<CloneCases.CloneRequest>{ request }
        );
        Test.stopTest();
        
        // Should succeed regardless of metadata configuration
        System.assertEquals(1, results.size(), 'Should return one result');
        System.assertNotEquals(null, results[0].newCaseId, 'Should create new case');
    }
    
    @isTest
    static void testCloneCaseCommentsOnly() {
        // Create a Case with only comments (no files)
        Case testCase = new Case(
            Subject = 'Case with Comments',
            Status = 'New'
        );
        insert testCase;
        
        List<CaseComment> comments = new List<CaseComment>();
        for (Integer i = 0; i < 3; i++) {
            comments.add(new CaseComment(
                ParentId = testCase.Id,
                CommentBody = 'Comment ' + i,
                IsPublished = Math.mod(i, 2) == 0
            ));
        }
        insert comments;
        
        CloneCases.CloneRequest request = new CloneCases.CloneRequest();
        request.caseId = testCase.Id;
        
        Test.startTest();
        List<CloneCases.CloneResult> results = CloneCases.cloneCaseWithRelatedRecords(
            new List<CloneCases.CloneRequest>{ request }
        );
        Test.stopTest();
        
        // Verify comments were cloned
        List<CaseComment> originalComments = [SELECT Id FROM CaseComment WHERE ParentId = :testCase.Id];
        List<CaseComment> clonedComments = [SELECT Id FROM CaseComment WHERE ParentId = :results[0].newCaseId];
        
        System.assertEquals(originalComments.size(), clonedComments.size(), 'All comments should be cloned');
        System.assertEquals(3, clonedComments.size(), 'Should have 3 cloned comments');
    }
    
    @isTest
    static void testCloneMultipleFiles() {
        Case testCase = [SELECT Id FROM Case LIMIT 1];
        
        // Add more files to the existing case
        List<ContentVersion> contentVersions = new List<ContentVersion>();
        contentVersions.add(new ContentVersion(
            Title = 'Additional File 1',
            PathOnClient = 'File1.pdf',
            VersionData = Blob.valueOf('File 1 content'),
            IsMajorVersion = true
        ));
        contentVersions.add(new ContentVersion(
            Title = 'Additional File 2',
            PathOnClient = 'File2.docx',
            VersionData = Blob.valueOf('File 2 content'),
            IsMajorVersion = true
        ));
        insert contentVersions;
        
        // Link files to the Case
        List<ContentVersion> insertedCVs = [SELECT ContentDocumentId FROM ContentVersion WHERE Id IN :contentVersions];
        List<ContentDocumentLink> links = new List<ContentDocumentLink>();
        for (ContentVersion cv : insertedCVs) {
            links.add(new ContentDocumentLink(
                ContentDocumentId = cv.ContentDocumentId,
                LinkedEntityId = testCase.Id,
                ShareType = 'V',
                Visibility = 'AllUsers'
            ));
        }
        insert links;
        
        CloneCases.CloneRequest request = new CloneCases.CloneRequest();
        request.caseId = testCase.Id;
        
        Test.startTest();
        List<CloneCases.CloneResult> results = CloneCases.cloneCaseWithRelatedRecords(
            new List<CloneCases.CloneRequest>{ request }
        );
        Test.stopTest();
        
        // Verify all files were cloned
        List<ContentDocumentLink> originalLinks = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :testCase.Id];
        List<ContentDocumentLink> clonedLinks = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :results[0].newCaseId];
        
        System.assertEquals(originalLinks.size(), clonedLinks.size(), 'All files should be cloned');
        System.assertEquals(3, clonedLinks.size(), 'Should have 3 cloned files (1 from setup + 2 new)');
    }
}