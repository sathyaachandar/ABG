@IsTest
private class FileSharingJobTest {

    @TestSetup
    static void setupTestData() {
        // Create 1 Case
        Case c = new Case(Subject = 'Test Case', Status='New', Origin='Email');
        insert c;

        // Create 1 EmailMessage linked to Case
        EmailMessage em = new EmailMessage(
            Subject='Test Email',
            TextBody='Body',
            Status='3',
            Legacy_Parent__c = c.Id,
            FromAddress='test@example.com',
            ToAddress='recipient@example.com'
        );
        insert em;

        // Create 1 ContentVersion (auto ContentDocument)
        ContentVersion cv = new ContentVersion(
            Title='Test Doc',
            PathOnClient='TestDoc.txt',
            VersionData=Blob.valueOf('Test content'),
            IsMajorVersion=true
        );
        insert cv;

        // Link ContentDocument to EmailMessage
        ContentVersion insertedCv = [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        insert new ContentDocumentLink(
            ContentDocumentId = insertedCv.ContentDocumentId,
            LinkedEntityId = em.Id,
            ShareType='V',
            Visibility='AllUsers'
        );
    }

    @IsTest
    static void testBatchWithNullStartDate() {
        // Pass null to simulate default run
        Test.startTest();
        FileSharingJob job = new FileSharingJob(null, null);
        Database.executeBatch(job, 1); // limit 1 for test
        Test.stopTest();

        // Verify ContentDocumentLink created for Case
        Integer countLinks = [SELECT COUNT() FROM ContentDocumentLink WHERE LinkedEntityId IN (SELECT Id FROM Case)];
        System.assertEquals(1, countLinks, '1 ContentDocumentLink should be created for Case');
    }
}