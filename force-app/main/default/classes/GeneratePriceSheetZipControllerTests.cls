/**********************************************************************************************************
 * Purpose: Test Class for GeneratePriceSheetZipController.cls
 * Created By: ABGMSA-255 | Rohith Kumar, CPS | 2025-11-11
 ***********************************************************************************************************/
@isTest
private class GeneratePriceSheetZipControllerTests {

    // Manipulate common data for testing.
    @TestSetup
    static void makeData() {
        // Create required Account
        Account testAccount = new Account(Name = 'Test Account');
        insert testAccount;

        // Create Price Sheets to be selected
        List<Price_Sheet__c> sheets = new List<Price_Sheet__c>{
            new Price_Sheet__c(Name = 'Sheet 1', Account__c = testAccount.Id),
            new Price_Sheet__c(Name = 'Sheet 2', Account__c = testAccount.Id)
        };
        insert sheets;
    }

    @isTest
    private static void testConstructorPopulatesIds() {
        List<Price_Sheet__c> sheets = [SELECT Id, Name FROM Price_Sheet__c];
        
        // 1. Mock the StandardSetController with selected records
        ApexPages.StandardSetController ssc = new ApexPages.StandardSetController(sheets);
        ssc.setSelected(sheets);

        Test.startTest();
        // 2. Initialize the controller
        GeneratePriceSheetZipController controller = new GeneratePriceSheetZipController(ssc);
        Test.stopTest();
        
        // 3. Assertions
        Assert.isNotNull(controller.sheetIds, 'Sheet IDs list should be initialized.');
        Assert.areEqual(2, controller.sheetIds.size(), 'Controller did not correctly capture selected record IDs.');
    }

    @isTest
    private static void testConstructorWithEmptySelection() {
        List<Price_Sheet__c> sheets = new List<Price_Sheet__c>();
        
        ApexPages.StandardSetController ssc = new ApexPages.StandardSetController(sheets);
        // We do NOT set selected here to simulate empty selection or default state

        Test.startTest();
        GeneratePriceSheetZipController controller = new GeneratePriceSheetZipController(ssc);
        Test.stopTest();
        
        Assert.isNotNull(controller.sheetIds, 'Sheet IDs list should be initialized even if empty.');
        Assert.isTrue(controller.sheetIds.isEmpty(), 'Sheet IDs should be empty.');
    }

    @isTest
    private static void testStartJobFromLWCShouldEnqueueJob() {
        List<Price_Sheet__c> sheets = [SELECT Id FROM Price_Sheet__c];
        List<Id> sheetIds = new List<Id>();
        for(Price_Sheet__c ps : sheets) {
            sheetIds.add(ps.Id);
        }

        Test.startTest();
        Asynchronous_Polling__c result = GeneratePriceSheetZipController.startJobFromLWC(sheetIds);
        Test.stopTest();

        Assert.isNotNull(result, 'LWC Result should not be null');
        Assert.isNotNull(result.Id, 'LWC Result should have an ID');
        
        Asynchronous_Polling__c poll = [SELECT Id, Status__c FROM Asynchronous_Polling__c WHERE Id = :result.Id];
        Assert.isNotNull(poll, 'Polling record should exist in DB');
    }

    @isTest
    private static void testStartJobFromLWCShouldThrowExceptionWhenNoRecords() {
        List<Id> emptyIds = new List<Id>();
        Boolean exceptionCaught = false;

        Test.startTest();
        try {
            GeneratePriceSheetZipController.startJobFromLWC(emptyIds);
        } catch (AuraHandledException e) {
            exceptionCaught = true;
        }
        Test.stopTest();

        Assert.isTrue(exceptionCaught, 'Should throw AuraHandledException when no records selected');
    }

    @isTest
    private static void testCheckJobStatusShouldReturnRecord() {
        // 1. Create a mock polling record
        Asynchronous_Polling__c poll = new Asynchronous_Polling__c(
            Status__c = 'Processing',
            Error_Message__c = 'Test error'
        );
        insert poll;

        Test.startTest();
        
        // 2. Call the static remote action
        Asynchronous_Polling__c result = GeneratePriceSheetZipController.checkJobStatus(poll.Id);
        
        Test.stopTest();

        // 3. Assert the results
        Assert.isNotNull(result, 'Result from checkJobStatus should not be null.');
        Assert.areEqual(poll.Id, result.Id, 'Incorrect record was returned.');
        Assert.areEqual('Processing', result.Status__c, 'Status was not retrieved correctly.');
        Assert.areEqual('Test error', result.Error_Message__c, 'Error_Message__c was not retrieved correctly.');
    }
}