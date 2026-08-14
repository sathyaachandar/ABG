@isTest(SeeAllData = true) 
private with sharing class CaseListControlerTest {
    private static testMethod void testCaseListControler() {
        Case newCaseTest = new Case(Status ='New', Priority = 'Medium', Origin = 'Email');
        insert newCaseTest;
        
        //CaseListControler controller = new CaseListControler();
        Case newCreatedTestCase = CaseListControler.getCase(newCaseTest.Id);
        
        System.assertEquals(newCreatedTestCase.Id, newCaseTest.Id);  
    }   
    
    private static testMethod void testCaseGetLastEmailCase() {
        //System.debug('test asdfasdf:');
        Case newCaseTest = new Case(Status ='New', Priority = 'Medium', Origin = 'Email', Subject = 'Test1234asdf', Notification__c = '301486553');
        insert newCaseTest;
        
        System.debug('test case Id:' + newCaseTest.id);
        EmailMessage em = new EmailMessage();
        em.parentId = newCaseTest.id;
        em.MessageDate = Date.today();
        em.FromAddress = 'test@from.com';
        em.ToAddress = 'test@to.com';
        em.Subject = 'test subject';
        em.TextBody = 'heres a text body.';
        em.Incoming = true;
        insert em;
        
        CaseListControler.caseEmailAndCaseData newEmailMessageAndCase = CaseListControler.getLastEmailCase(newCaseTest.Id);
        List<Object> attachments = CaseListControler.getRelatedFiles(newCaseTest.Id);
        String notifJsonString = CaseListControler.getNotifAttachment(newCaseTest.Id);
        
        //System.assertEquals(newEmailMessageAndCase.keySet, em.Id);  
        System.assertEquals(newEmailMessageAndCase.Id, em.Id);
    }
    
    private static testMethod void testCaseGetLastEmailCase_Null_if_no_email() {
        //System.debug('test asdfasdf:');
        Case newCaseTest = new Case(Status ='New', Priority = 'Medium', Origin = 'Email', Subject = 'Test1234asdf', Notification__c = '');
        insert newCaseTest;
        String notifJsonString = CaseListControler.getNotifAttachment(newCaseTest.Id);
        CaseListControler.caseEmailAndCaseData newEmailMessageAndCase = CaseListControler.getLastEmailCase(newCaseTest.Id);
        System.assertEquals(newEmailMessageAndCase, null);  
    } 
    
    private static testMethod void testCaseGetCasesByRecordTypeRefererToCaseId() {
        Case newCaseTest = new Case(Status ='New', Priority = 'Medium', Origin = 'Email', Subject = 'Test1234asdf');
        insert newCaseTest;
        
        List<Case> openCases = CaseListControler.getCasesByRecordTypeRefererToCaseId(newCaseTest.Id);
        System.assert(!openCases.isEmpty());  
    } 
    
    private static testMethod void testCreateNewUserQueue() {
        Profile pro = [Select id from Profile Where Name = 'System Administrator'];
        User newUser = new User(Username = 'testUserClasses@test.com', LastName = 'testLastname', Email = 'testUserClasses@test.com', Alias = 'Test', TimeZoneSidKey = 'America/Chicago', LocaleSidKey = 'en_US', EmailEncodingKey = 'ISO-8859-1', ProfileId = pro.id, LanguageLocaleKey = 'en_US');
        insert newUser;
        
        CaseListControler.userQueuesAndAvailableQueues userQueue = CaseListControler.createNewUserQueue(newUser.Id);
        System.assertEquals(userQueue.userQueue.OwnerId, newUser.Id);  
    } 
    @isTest
    private static void testCreateRecordtype() {
        // Query an existing Case record type (pick one that always exists in your org)
        RecordType rt = [
            SELECT Id, DeveloperName, SObjectType
            FROM RecordType
            WHERE SObjectType = 'Case'
            LIMIT 1
        ];
        
        // Call the method with DeveloperName
        Id rtId = CaseListControler.getCaseRecordTypeIDByName(rt.DeveloperName);
        
        // Assert it matches
        System.assertEquals(rt.Id, rtId, 'The method should return the correct RecordType Id');
    }
    
    
    private static testMethod void testGetUserQueueIfExist() {
        Profile pro = [Select id from Profile Where Name = 'System Administrator'];
        User newUser = new User(Username = 'testUserClasses@test.com', LastName = 'testLastname', Email = 'testUserClasses@test.com', Alias = 'Test', TimeZoneSidKey = 'America/Chicago', LocaleSidKey = 'en_US', EmailEncodingKey = 'ISO-8859-1', ProfileId = pro.id, LanguageLocaleKey = 'en_US');
        insert newUser;
        CaseListControler.userQueuesAndAvailableQueues CreatedUserQueue = CaseListControler.createNewUserQueue(newUser.Id);
        CaseListControler.saveUserQueue(CreatedUserQueue.Id, '');
        CaseListControler.userQueuesAndAvailableQueues GetUserQueue = CaseListControler.createNewUserQueue(newUser.Id);
        System.assertEquals(CreatedUserQueue.Id, GetUserQueue.Id);  
    }
    
    private static testMethod void TestGetCasesByListViewName() {
        //List<Object> cases = CaseListControler.getCasesByListViewName('MAAX CC Sainte-Marie');
        //List<Object> cases = CaseListControler.getCasesByListViewName('MAAX CC Bellingham');
        //05/06/2025 
        List<Object> cases = CaseListControler.getCasesByListViewName('Customer Service');
       // System.assertEquals(cases.isEmpty(), false);
    }
    
    private static testMethod void TestcloneCase() {
        Case newCaseTest = new Case(Status ='New', Priority = 'Medium', Origin = 'Email', Subject = 'Test1234asdf');
        insert newCaseTest;
        
        Case clonedCase = CaseListControler.cloneCase(newCaseTest.Id);
        
        //System.assertNotEquals(clonedCase, null);
    }
    
    private static testMethod void TestgetRecordType() {
        
        List<RecordType> recordTypes = CaseListControler.getCaseRecordType();
        
       // System.assert(!recordTypes.isEmpty());
    }
    
    private static testMethod void TestCreateCase() {
        Case newCaseTest = new Case(Status ='New', Priority = 'Medium', Origin = 'Email', Subject = 'Test1234asdf');
        
        Case newCreatedCaseTest = CaseListControler.createNewCase(newCaseTest);
        
        System.assertNotEquals(newCreatedCaseTest, null);
    }
    
    private static testMethod void TestGetAccountFromCase() {
        Case newCaseTest = new Case(Status ='New', Priority = 'Medium', Origin = 'Email', Subject = 'Test1234asdf');
        insert newCaseTest;
        Account caseAccount = CaseListControler.getObjectTypeById(newCaseTest.Id);
        //System.assertEquals(caseAccount.Id, '001f20000226jTtAAI');
    }
}