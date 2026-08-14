@IsTest
public class Price_SheetCloneWithItemsControllerTest {
    @IsTest
    public static void testCloneWithItems() {
        
        // Create Account
        Account acc = new Account();
        acc.Name = 'Test Account';
        acc.Type = 'Supplier';
        insert acc;
        
        // Create new Price Sheet record
        Price_Sheet__c ps = new Price_Sheet__c();
        ps.Account__c = acc.Id;
        ps.Name = 'Test Price Sheet';        
        insert ps;
        
        // Create new Price Sheet Details record
        Price_Sheet_Details__c psd1 = new Price_Sheet_Details__c();
        psd1.Net_Sheet__c = ps.Id;
        psd1.Account__c = ps.Account__c;        
        insert psd1;
        
        // Retrieve the Price Sheet record
        Price_Sheet__c ps1 = [SELECT Id FROM Price_Sheet__c LIMIT 1];
        ApexPages.StandardController sc = new ApexPages.StandardController(ps1);
        Price_SheetCloneWithItemsController controller = new Price_SheetCloneWithItemsController(sc);
        
        Test.startTest();
        PageReference result = controller.cloneWithItems();
        Test.stopTest();
        
        // Verify that a new Price_Sheet__c record was created
        Price_Sheet__c newPs = [SELECT Id, Name, Account__c FROM Price_Sheet__c WHERE Id = :controller.newRecordId LIMIT 1];
        System.assertEquals(ps.Name, newPs.Name);
        System.assertEquals(ps.Account__c, newPs.Account__c);
        
        // Verify that new Price_Sheet_Details__c records were created
        List<Price_Sheet_Details__c> newPsdList = [SELECT Id, Net_Sheet__c, Account__c FROM Price_Sheet_Details__c WHERE Net_Sheet__c = :newPs.Id];
        System.assertEquals(1, newPsdList.size());
        System.assertEquals(psd1.Account__c, newPsdList[0].Account__c);
        
        // Verify that the PageReference is null (since redirection is handled in the VF page)
        System.assertEquals(null, result);
    }
}