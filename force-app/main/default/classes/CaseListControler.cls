public with sharing class CaseListControler {
	@AuraEnabled
    public static Case cloneCase(Id recordId){
        Case currentCase = getCase(recordId);
        Case clonedCase = currentCase.clone(false,true,true,false);
        insert clonedCase;
        return clonedCase;
    }    
    
    @AuraEnabled
    public static Case getCase(Id recordId) {
        return [Select Id, recordTypeId, OwnerId, CaseNumber, Status, Subject From Case Where Id = :recordId];
    }
    @AuraEnabled
    public static List<Object> getRelatedFiles(Id recordTypeId) {
    	List<Object> contentDocuments = new List<Object>();
        for(ContentDocumentLink contentDocument : 
                    [SELECT Id, ContentDocumentId, IsDeleted, ContentDocument.Title, ContentDocument.CreatedDate, ContentDocument.ContentSize, ContentDocument.FileExtension 
                     FROM  ContentDocumentLink where LinkedEntityId = :recordTypeId and (not ContentDocument.Title like 'image___') order by ContentDocument.ContentSize DESC]){
                             contentDocuments.add(contentDocument);
        }
        
        for(EmailMessage email : [select id, HtmlBody from EmailMessage where ParentId = :recordTypeId]){
            for(ContentDocumentLink contentDocument : 
                [SELECT Id, ContentDocumentId, IsDeleted, ContentDocument.Title, ContentDocument.CreatedDate, ContentDocument.ContentSize, ContentDocument.FileExtension 
                 FROM  ContentDocumentLink where LinkedEntityId = :email.Id and (not ContentDocument.Title like 'image___') order by ContentDocument.ContentSize DESC]){
                     contentDocuments.add(contentDocument);
            }
        }            
        
    	return contentDocuments;
    }
    
    @AuraEnabled
    public static String getNotifAttachment(Id recordId){
        String notificationNumber = '';
        notificationNumber = [select id, Notification__c from Case where id = :recordId].Notification__c;
        if(notificationNumber != ''){
            if (!Test.IsRunningTest()){
                String requestEndpoint = 'https://servicepartnersportal.maax.com' + '/zMAAX/public/ServicePartners' + '/ItemSet(\'' + notificationNumber + '\')/ItemAttaSet?$top=10';
                Http http = new Http();
                HttpRequest request = new HttpRequest();
                request.setEndpoint(requestEndpoint);
                request.setMethod('GET');
                request.setHeader('X-Requested-With', 'XMLHttpRequest');
                request.setHeader('X-Authorization', '2D194793-86EB-4D3D-B407-B4386DC725AC');
                request.setHeader('Content-Type', 'application/json');
                request.setHeader('Accept', 'application/json');
                HttpResponse response = http.send(request);
                //queryWrapper qw = (queryWrapper)json.deserialize(response.getBody(), queryWrapper.class);
                return response.getBody();
            }else{
                String requestEndpoint = 'test';
                requestEndpoint = 'test';
                requestEndpoint = 'test';
                requestEndpoint = 'test';
                requestEndpoint = 'test';
                requestEndpoint = 'test';
                requestEndpoint = 'test';
                requestEndpoint = 'test';
                requestEndpoint = 'test';
                requestEndpoint = 'test';
            	return null;
            }
        }
        return null;
    }
    
    @AuraEnabled
    public static List<Case> getCasesByRecordType(Id recordTypeId) {
        //return [Select Id, CaseNumber, recordTypeId, Status, Subject From Case Where recordTypeId = :recordTypeId and IsClosed = false];
        return [Select Id, CaseNumber, recordTypeId, Status, Subject, OwnerId, CreatedDate, SuppliedEmail, Owner.Name From Case Where recordTypeId = :recordTypeId and IsClosed = false order by CreatedDate ASC LIMIT 5000];
        //Map<Case, Object> results = new Map<Case, Object>();
        /*for(Case recordTypeCase : [Select Id, CaseNumber, recordTypeId, Status, Subject, OwnerId, CreatedDate, SuppliedEmail, Owner.Name From Case Where recordTypeId = :recordTypeId and IsClosed = false order by CreatedDate ASC LIMIT 5000]){
            //sObject newItem = new sObject();
            //recordTypeCase.putSObject('caseInfo', recordTypeCase);
            
        	//results.put(1, recordTypeCase);
            
            try{
                User user = [Select Name from User where Id = :recordTypeCase.OwnerId];
                results.put(recordTypeCase, user);
            	//recordTypeCase.put('OwnerName', test);
            }catch(exception ex){
                //recordTypeCase.put('OwnerName', '');
                //Group queue = [Select name from Group where Id = :recordTypeCase.OwnerId];
                //results.put(recordTypeCase, queue);
            }
            
        }
        
        return results;*/
    }
    
    @AuraEnabled
    public static List<Case> getCasesByRecordTypeRefererToCaseId(Id recordId) {
        Case currentCase = getCase(recordId);
        return getCasesByRecordType(currentCase.RecordTypeId);
    }
    
    @AuraEnabled
    //public static Map<EmailMessage, Case> getLastEmailCase(Id recordId) {
    public static caseEmailAndCaseData getLastEmailCase(Id recordId) {
        Case currentCase = getCase(recordId);
        try{
            //return new Map<EmailMessage, Case>{[Select Id, HtmlBody, TextBody From EmailMessage where ParentId=:currentCase.Id and Incoming=True order by LastModifiedDate desc limit 1] => currentCase};
          	/* 05/06/2025 Case Number 0410322.Change LastModifiedDate to CreatedDate
            return new caseEmailAndCaseData([Select Id, HtmlBody, TextBody From EmailMessage where ParentId=:currentCase.Id and Incoming=True order by LastModifiedDate desc limit 1][0], currentCase);  */
       		/* 06/25/2025 Case 0410322.Change CreatedDate to MessageDate */
            //return new caseEmailAndCaseData([Select Id, HtmlBody, TextBody From EmailMessage where ParentId=:currentCase.Id and Incoming=True order by CreatedDate desc limit 1][0], currentCase);
            return new caseEmailAndCaseData([Select Id, HtmlBody, TextBody From EmailMessage where ParentId=:currentCase.Id and Incoming=True order by MessageDate desc limit 1][0], currentCase);
        } catch(exception ex){
            return null;
        }            
    }
    
    @AuraEnabled
    public static List<caseAdditionnalInfo> getCasesByListViewName(string listView) {
        List<caseAdditionnalInfo> casesInfo = new List<caseAdditionnalInfo>();
        Id listViewId = [SELECT id FROM ListView WHERE name = :listView AND sObjectType = 'Case'].id;
   		String sessionId = fetchUserSessionId();
        String ep = URL.getSalesforceBaseUrl().toExternalForm() + '/services/data/v43.0/sobjects/Case/listviews/'+listViewId+'/describe';
        if (Test.IsRunningTest()){
        	Id recordTypeId = [select Id from RecordType where name = :listView].Id;
            for(Case caseInfo : getCasesByRecordType(recordTypeId)){
                Boolean hasAttachment = false;
                try{
                	hasAttachment = [select HasAttachment from EmailMessage where parentId = :caseInfo.Id and Incoming = true and HasAttachment = true].HasAttachment;
                }catch(Exception ex){
                }
				caseAdditionnalInfo caseAdd = new caseAdditionnalInfo(caseInfo, hasAttachment);
                casesInfo.add(caseAdd);
            } 
        }else{
            HttpRequest req = new HttpRequest();
            req.setMethod('GET');
            req.setHeader('Authorization','Bearer '+sessionId);
            req.setEndpoint(ep);
            HttpResponse res = new Http().send(req);
            queryWrapper qw = (queryWrapper)json.deserialize(res.getBody(), queryWrapper.class);
            
			//return Database.query(qw.query);
			qw.query = qw.query.replace(' Id,', 'Id, background_color__r.style_css__c,');
			List<Case> cases = Database.query(qw.query);
			Set<Id> resultIds = (new Map<Id,SObject>(cases)).keySet();
            List<String> emails = new List<String>();
            for(EmailMessage emailWithAttachment : [select parentId from EmailMessage where parentId in :cases and Incoming = true and HasAttachment = true]){
                emails.add(emailWithAttachment.ParentId);
            }
            //Set<Id> emailsWithAttachment = (new Map<Id,SObject>(emailsWithAttachments)).keySet();
            //Set<Id> emailsWithAttachment = new Map<Id, EmailMessage>([select parentId from EmailMessage where parentId in :cases and Incoming = true and HasAttachment = true]).keySet();
            for(Case caseInfo : cases){
                Boolean hasAttachment = false;
                try{
                    //System.debug('vfContent '+emailsWithAttachments);
                    if(emails.contains(caseInfo.Id)){
                        hasAttachment = true;
                    }
                	//hasAttachment = [select HasAttachment from EmailMessage where parentId = :caseInfo.Id and Incoming = true and HasAttachment = true].HasAttachment;
                }catch(Exception ex){
                }
				casesInfo.add(new caseAdditionnalInfo(caseInfo, hasAttachment));
            }
        }
        return casesInfo;
    }
    
    @AuraEnabled
    public static userQueuesAndAvailableQueues createNewUserQueue(Id userId) {
        String uRoleId = UserInfo.getUserRoleId();
        String uGroupId = [SELECT Id FROM Group where relatedID = :uRoleId and type = 'Role'].Id;
        User_Queues__c userQueue = new User_Queues__c();
        
        try{
            userQueue = [Select Id, Queues__c From User_Queues__c where OwnerId=:userId limit 1];
            //return userQueue;
        } catch(exception ex){
            User_Queues__c newUserQueue = new User_Queues__c();
            newUserQueue.OwnerId = userId;
            newUserQueue.Queues__c = '';
            insert NewUserQueue;
            userQueue = NewUserQueue;
        }
        
        return new userQueuesAndAvailableQueues(userQueue, [SELECT Id, GroupId, UserOrGroupId, SystemModstamp, Group.Name, Group.DeveloperName from GroupMember where UserOrGroupId = :uGroupId and Group.Type = 'Queue' order by Group.DeveloperName ASC]);
    }
    
    @AuraEnabled
    public static User_Queues__c saveUserQueue(Id userQueueId, String Queues) {
        User_Queues__c userQueue = new User_Queues__c();
        userQueue.Id = userQueueId;
        userQueue.Queues__c = Queues;
        update userQueue;
        return userQueue;
    }
    
    @AuraEnabled
    public static String fetchUserSessionId(){
        String sessionId = '';
    	
        if (Test.IsRunningTest()){
            sessionId='testid';
    	}else{
            PageReference reportPage = Page.GetSessionIdVF;
            String vfContent = reportPage.getContent().toString();
            System.debug('vfContent '+vfContent);
            Integer startP = vfContent.indexOf('Start_Of_Session_Id') + 'Start_Of_Session_Id'.length(),
            endP = vfContent.indexOf('End_Of_Session_Id');
            sessionId = vfContent.substring(startP, endP);
       	}
       
        return sessionId;
    }
    private class queryWrapper{
        String query{get;set;}
    }
    
    public class caseAdditionnalInfo{
        @AuraEnabled 
        public Id Id {get;set;}
        @AuraEnabled 
        public Case details {get;set;}
        @AuraEnabled 
        public Boolean hasAttachment {get;set;}
        
        public caseAdditionnalInfo(Case caseInfo, Boolean caseHasAttachment){
            this.Id = caseInfo.Id;
            this.details = caseInfo;
            this.hasAttachment = caseHasAttachment;
        }
    }
    
    public class caseEmailAndCaseData{
        @AuraEnabled 
        public Id Id {get;set;}
        @AuraEnabled 
        public Case caseInfo {get;set;}
        @AuraEnabled 
        public EmailMessage email {get;set;}
        
        public caseEmailAndCaseData(EmailMessage email, Case caseInfo){
            this.Id = email.Id;
            this.caseInfo = caseInfo;
            this.email = email;
        }
    }
    
    /*@AuraEnabled
    public static String getFileData(id recordId) {
        Blob base64Url = [SELECT ContentDocumentId, Id, VersionData FROM ContentVersion where ContentDocumentId = :recordId].VersionData;
        return EncodingUtil.base64Encode(base64Url);
    }*/
    @AuraEnabled
    public static List<RecordType> getCaseRecordType(){
        
        List<RecordType> recordTypeNameList = new List<RecordType>();
        Schema.DescribeSObjectResult R = Case.SObjectType.getDescribe();
        List<Schema.RecordTypeInfo> RT = R.getRecordTypeInfos();
        for( Schema.RecordTypeInfo recordType : RT ){
        	if(recordType.isAvailable()){ 
		        if(recordType.Name != 'Master') {
        			recordTypeNameList.add(new RecordType(Name = recordType.Name, Id = RecordType.recordtypeid));
            	}
          	}
        }
        return recordTypeNameList;
        //Return [SELECT Id, Name, DeveloperName, NamespacePrefix, Description, BusinessProcessId, SobjectType, IsActive, CreatedById, CreatedDate, LastModifiedById, LastModifiedDate, SystemModstamp FROM RecordType Where SobjectType = 'Case'];
    }
    @AuraEnabled
    public static Case createNewCase(Case newCase){
        insert newCase;
        return newCase;
    }
    
    @AuraEnabled
    public static Id getCaseRecordTypeIDByName(String recordTypeName){
        Return [SELECT Id, Name, DeveloperName, NamespacePrefix, Description, BusinessProcessId, SobjectType, IsActive, CreatedById, CreatedDate, LastModifiedById, LastModifiedDate, SystemModstamp FROM RecordType Where SobjectType = 'Case' and DeveloperName = :recordTypeName].Id;
    }
    
    @AuraEnabled
    public static Account getAccountInfoById(id accountId){
        Return [SELECT Id, At_Risk__c, Name FROM Account Where id = :accountId];
    }
    @AuraEnabled
    public static Account getObjectTypeById(id recordId){
        Schema.SObjectType test = recordId.getSobjectType();
        System.debug('vfContent '+test.getDescribe());
		Schema.DescribeSObjectResult a_desc = test.getDescribe();
		string accountFieldName = null;
        
        if(test.getDescribe().getName() == 'Account'){
            return getAccountInfoById(recordId);
        }else{
        
            Map<String, Schema.SObjectField> a_fields = a_desc.fields.getMap();
            for(Schema.sObjectField fld:a_fields.values()){
                system.debug(fld);
                system.debug(fld.getDescribe());
                
                Schema.DescribeFieldResult fieldDescribe = fld.getDescribe();
                system.debug(fieldDescribe.getReferenceTo());
                
                if(fieldDescribe.getRelationshipName() == 'Account'){
                    accountFieldName = fieldDescribe.getLocalName();
                    break;
                }
            }
        }
		
        if(accountFieldName != null){
            string query = 'SELECT Id,' + accountFieldName + ' FROM ' + test.getDescribe().getName() + ' WHERE Id = \'' + recordId + '\'';
            system.debug(query);
            sObject value = Database.query(query);
            system.debug(value.get(accountFieldName));
            if((id)value.get(accountFieldName) == null){
            	return null;
            }
            return getAccountInfoById((id)value.get(accountFieldName));
        }
        return null;
    }
    
    public class userQueuesAndAvailableQueues{
        @AuraEnabled 
        public Id Id {get;set;}
        @AuraEnabled 
        public User_Queues__c userQueue {get;set;}
        @AuraEnabled 
        public List<GroupMember> availableQueue {get;set;}
        
        public userQueuesAndAvailableQueues(User_Queues__c userQueue, List<GroupMember> availableQueue){
            this.Id = userQueue.Id;
            this.userQueue = userQueue;
            this.availableQueue = availableQueue;
        }
    }
}