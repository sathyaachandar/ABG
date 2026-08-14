/**********************************************************************************************************
* Purpose        : This apex class used to start the price sheet PDF generation and initiate polling for
                   the result
* Created        : ABGMSA-255 | Rohith Kumar, CPS | 2025-11-10
***********************************************************************************************************/
public with sharing class GeneratePriceSheetZipController {
    // Class properties
    public String pollingRecordId { get; set; }
    public ApexPages.StandardSetController standardSetController { get; set; }
    public List<Id> sheetIds { get; set; }

    // Constructor
    public GeneratePriceSheetZipController(ApexPages.StandardSetController controller) {
        this.standardSetController = controller;
        this.sheetIds = new List<Id>();
        if(standardSetController.getSelected() != null){
             for (Price_Sheet__c sheet : (List<Price_Sheet__c>)standardSetController.getSelected()) {
                this.sheetIds.add(sheet.Id);
            }
        }
    }

    @AuraEnabled
    public static Asynchronous_Polling__c startJobFromLWC(List<Id> recordIds) {
        if (recordIds == null || recordIds.isEmpty()) {
            throw new AuraHandledException('No Price Sheets selected.');
        }

        try {
            Asynchronous_Polling__c request = new Asynchronous_Polling__c(
                Status__c = 'Queued'
            );
            // Create a record for polling mechanism to update the UI once async process completes processing.
            insert request;

            // Initiate the job.
            System.enqueueJob(new GeneratePriceSheetZipQueueable(recordIds, UserInfo.getUserId(), request.Id));

            return request;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    // Used to check the job status frequently to update back the result of async process in the UI.
    @RemoteAction
    @AuraEnabled 
    public static Asynchronous_Polling__c checkJobStatus(Id recordId) {
        return [SELECT Id, Status__c, Related_Id__c, Error_Message__c 
            FROM Asynchronous_Polling__c 
            WHERE Id = :recordId];
    }
}