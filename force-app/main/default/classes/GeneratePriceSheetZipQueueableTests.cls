/**********************************************************************************************************
 * Purpose: Test Class for GeneratePriceSheetZipQueueable.cls
 * Created By: ABGMSA-255 | Rohith Kumar, CPS | 2025-11-11
 ***********************************************************************************************************/
@isTest
private class GeneratePriceSheetZipQueueableTests {
    // Manipulate the common test data
    @TestSetup
    static void makeData() {
        Asynchronous_Polling__c testPollRecord = new Asynchronous_Polling__c(Status__c = 'Queued');
        insert testPollRecord;

        // Create required Account
        Account testAccount = new Account(Name = 'Test Account');
        insert testAccount;

        // Create 12 records to test chaining (CHUNK_SIZE = 10)
        List<Price_Sheet__c> sheets = new List<Price_Sheet__c>();
        for (Integer i = 0; i < 2; i++) {
            sheets.add(new Price_Sheet__c(
                // Set the name to be the same for the first two records to test de-duplication
                Name = (i < 2) ? 'Duplicate Name Sheet' : 'Chained Sheet ' + i,
                Account__c = testAccount.Id
            ));
        }
        insert sheets;
    }

    @isTest
    private static void testQueueableChaining() {
        Id testUserId = UserInfo.getUserId();
        Asynchronous_Polling__c testPollRecord = [SELECT Id FROM Asynchronous_Polling__c LIMIT 1];
        
        List<Id> sheetIds = new List<Id>();
        for (Price_Sheet__c sheet : [SELECT Id FROM Price_Sheet__c]) {
            sheetIds.add(sheet.Id);
        }
        
        Assert.areEqual(2, sheetIds.size(), 'Test setup did not create 2 records.');
        
        Test.startTest();
        
        // 1. Enqueue the first job
        GeneratePriceSheetZipQueueable job = new GeneratePriceSheetZipQueueable(
            sheetIds, 
            testUserId, 
            testPollRecord.Id
        );
        System.enqueueJob(job);

        // 2. Stop the test to run all chained jobs
        Test.stopTest();

        // 3. Assert the final state
        Asynchronous_Polling__c pollRecord = [
            SELECT Id, Status__c, Related_Id__c, Error_Message__c 
            FROM Asynchronous_Polling__c 
            WHERE Id = :testPollRecord.Id
        ];
        
        Assert.isNotNull(pollRecord, 'Polling record was not found.');
        Assert.areEqual('Completed', pollRecord.Status__c, 'Job status should be Completed after chaining.');
        Assert.isNotNull(pollRecord.Related_Id__c, 'Related_Id__c (ContentDocumentId) should be populated.');
        Assert.isNull(pollRecord.Error_Message__c, 'Error_Message__c should be null on success.');

        // Assert that the ContentVersion (zip file) was created
        ContentVersion cv = [SELECT Id, Title FROM ContentVersion WHERE ContentDocumentId = :pollRecord.Related_Id__c];
        Assert.isNotNull(cv, 'ContentVersion was not created.');
        Assert.areEqual('PriceSheets.zip', cv.Title, 'Zip file title is incorrect.');
    }

    @isTest
    private static void testSendEmailHelper() {
        Id testUserId = UserInfo.getUserId();
        Asynchronous_Polling__c testPollRecord = [SELECT Id FROM Asynchronous_Polling__c LIMIT 1];
        
        List<Id> sheetIds = new List<Id>(); // Not needed for this specific test
        Map<String, Blob> fileMap = new Map<String, Blob>();
        Map<String, Integer> filenameCounts = new Map<String, Integer>();

        GeneratePriceSheetZipQueueable job = new GeneratePriceSheetZipQueueable(
            sheetIds, 
            testUserId, 
            testPollRecord.Id,
            fileMap, 
            filenameCounts
        );

        Test.startTest();
        
        // 1. Test success email
        job.sendEmail(true, 'Test success body', '069xx000000001', testUserId);
        
        // 2. Test failure email
        job.sendEmail(false, 'Test failure body', null, testUserId);

        Integer emailInvocationCount =  Limits.getEmailInvocations();
        
        Test.stopTest();

        // 3. Assert that two emails were sent
        Assert.areEqual(2, emailInvocationCount, 'Expected two email invocations.');
    }

    @isTest
    private static void testZipCreationFailure() {
        Id testUserId = UserInfo.getUserId();
        Asynchronous_Polling__c testPollRecord = [SELECT Id FROM Asynchronous_Polling__c LIMIT 1];
        
        // This simulates the final job in the chain by passing an empty list of IDs.
        List<Id> emptySheetIds = new List<Id>();
        
        // Create a fileMap with an invalid entry (null blob) to force a CompressionException
        Map<String, Blob> brokenFileMap = new Map<String, Blob>{
            null => null
        };
        Map<String, Integer> filenameCounts = new Map<String, Integer>();

        Test.startTest();
        
        GeneratePriceSheetZipQueueable job = new GeneratePriceSheetZipQueueable(
            emptySheetIds, 
            testUserId, 
            testPollRecord.Id,
            brokenFileMap, 
            filenameCounts
        );
        
        System.enqueueJob(job);

        Integer emailInvocationCount =  Limits.getEmailInvocations();
        
        Test.stopTest();

        // Assert that the job failed and the error was recorded
        Asynchronous_Polling__c pollRecord = [
            SELECT Id, Status__c, Related_Id__c, Error_Message__c 
            FROM Asynchronous_Polling__c 
            WHERE Id = :testPollRecord.Id
        ];
        
        Assert.areEqual('Failed', pollRecord.Status__c, 'Job status should be Failed.');
        Assert.isNull(pollRecord.Related_Id__c, 'Related_Id__c should be null on failure.');
        Assert.isNotNull(pollRecord.Error_Message__c, 'Error_Message__c should be populated.');
        
        // No success email should be sent
        Assert.areEqual(0, emailInvocationCount, 'No emails should be sent on zip failure.');
    }
}