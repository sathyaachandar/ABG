/**********************************************************************************************************
* Purpose        : This apex queueable class is used to generate the PDFs for the Price Sheets in chunks
                   and zip them together.
* Created        : ABGMSA-255 | Rohith Kumar, CPS | 2025-11-10
***********************************************************************************************************/
public class GeneratePriceSheetZipQueueable implements Queueable, Database.AllowsCallouts {
    private List<Id> priceSheetIds;
    private Id userId;
    private Map<String, Blob> fileMap;
    private Map<String, Integer> filenameCounts;
    private Id pollingRecordId; // ID of the tracking record
    
    // Constructor for the FIRST job
    public GeneratePriceSheetZipQueueable(List<Id> priceSheetIds, Id userId, Id pollingRecordId) {
        this.priceSheetIds = priceSheetIds;
        this.userId = userId;
        this.pollingRecordId = pollingRecordId;
        this.fileMap = new Map<String, Blob>();
        this.filenameCounts = new Map<String, Integer>();
    }

    // Constructor for the CHAINED jobs
    public GeneratePriceSheetZipQueueable(List<Id> priceSheetIds, Id userId, Id pollingRecordId, Map<String, Blob> fileMap, Map<String, Integer> filenameCounts) {
        this.priceSheetIds = priceSheetIds;
        this.userId = userId;
        this.pollingRecordId = pollingRecordId;
        this.fileMap = fileMap;
        this.filenameCounts = filenameCounts;
    }

    public void sendEmail(Boolean success, String body, String fileId, Id recipientId) {
        String currentUserFirstName = UserInfo.getFirstName();
        String currentUserEmail = UserInfo.getUserEmail();
        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setTargetObjectId(recipientId);
        email.setToAddresses(new List<String>{ currentUserEmail });
        email.setSubject(success ? 'Your Price Sheet Zip File is Ready' : 'Price Sheet Zip Failed');

        // Email body generation
        String greeting = 'Hi ' + currentUserFirstName + ',\n\n';
        String thankMessage = '\n\nThank You.';
        email.setPlainTextBody(greeting + body + thankMessage);
        email.setSaveAsActivity(false);
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ email });
    }

    public void execute(QueueableContext context) {
        // Update the polling record status to 'Processing' once the job started.
        if (this.fileMap.isEmpty()) {
            try {
                Asynchronous_Polling__c request = new Asynchronous_Polling__c(Id = this.pollingRecordId, Status__c = 'Processing');
                update request;
            } catch (Exception e) {
                System.debug('Error updating status to Processing: ' + e.getMessage());
            }
        }

        // Processes 10 records/PDFs per transaction
        final Integer CHUNK_SIZE = 10;
        List<Id> idsToProcess = new List<Id>();
        while (!priceSheetIds.isEmpty() && idsToProcess.size() < CHUNK_SIZE) {
            idsToProcess.add(priceSheetIds.remove(0));
        }
        
        if (!idsToProcess.isEmpty()) {
            Map<Id, Price_Sheet__c> sheetMap = new Map<Id, Price_Sheet__c>([
                SELECT Id, Name, Rep_Agency__c 
                FROM Price_Sheet__c 
                WHERE Id IN :idsToProcess
            ]);
            
            for (Id sheetId : idsToProcess) {
                Price_Sheet__c sheet = sheetMap.get(sheetId);
                String repAgency = (String.isNotBlank(sheet.Rep_Agency__c)) ? sheet.Rep_Agency__c + ' ' : '';
                String name = (String.isNotBlank(sheet.Name)) ? sheet.Name : 'PriceSheet';
                String baseFileName = repAgency + name + '_Price Sheet';
                String unsupportedFileSystemCharactersRegex = '[\\\\/:*?"<>|]';

                // Replacing special characters from the file name that are not accepted by file system, into underscore(_)
                baseFileName = baseFileName.replaceAll(unsupportedFileSystemCharactersRegex, '_');
                // Removing multiple contiguous underscores into one.
                baseFileName = baseFileName.replaceAll('_+', '_');

                String finalFileName;
                Integer counter = filenameCounts.get(baseFileName);
                if (counter != null) {
                    // Avoiding duplicate file name issue
                    finalFileName = baseFileName + ' (' + counter + ').pdf';
                    filenameCounts.put(baseFileName, counter + 1);
                } else {
                    filenameCounts.put(baseFileName, 1);
                    finalFileName = baseFileName + '.pdf';
                }

                try {
                    PageReference priceSheetPDF = Page.PriceSheetPDFTemplate;
                    priceSheetPDF.getParameters().put('id', sheetId);
                    Blob pdfBlob = Test.isRunningTest() ? Blob.valueOf('Test') : priceSheetPDF.getContentAsPDF();

                    // Creating the folder structure for the zip file
                    if(String.isNotBlank(repAgency)) {
                        // Replacing special characters from the folder name that are not accepted by file system, into underscore(_)
                        repAgency = repAgency.replaceAll(unsupportedFileSystemCharactersRegex, '_');
                        // Removing multiple contiguous underscores into one.
                        repAgency = repAgency.replaceAll('_+', '_');

                        finalFileName = repAgency.trim() + '/' + finalFileName;
                    }
                    
                    fileMap.put(finalFileName, pdfBlob);
                } catch (Exception e) {
                    System.debug('Failed to generate PDF for ' + sheetId + ': ' + e.getMessage());
                    fileMap.put('ERROR_for_' + sheetId + '.txt', Blob.valueOf('PDF Failed: ' + e.getMessage()));
                }
            }
        }

        if (!priceSheetIds.isEmpty()) {
            // Chaining of the job if records are remaining to be processed
            try {
                System.enqueueJob(new GeneratePriceSheetZipQueueable(priceSheetIds, userId, pollingRecordId, fileMap, filenameCounts));
            } catch (Exception e) {
                // Handle limits or errors during chaining
                updateJobStatus('Failed', null, 'The Price Sheet export failed. Error: ' + e.getMessage());
            }
        } else {
            // Final job that compress the PDFs into a zip file
            Blob zipBlob;
            try {
                Compression.ZipWriter writer = new Compression.ZipWriter();
                for (String fileName : fileMap.keySet()) {
                    writer.addEntry(fileName, fileMap.get(fileName));
                }
                zipBlob = writer.getArchive();
            } catch (Exception e) {
                updateJobStatus('Failed', null, 'Failed to create zip file: ' + e.getMessage());
                return;
            }

            // Storing the zip file into content version
            ContentVersion cv = new ContentVersion();
            cv.Title = 'PriceSheets.zip';
            cv.PathOnClient = 'PriceSheets.zip';
            cv.VersionData = zipBlob;
            insert cv;
            cv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
            String fileId = cv.ContentDocumentId;

            // Update the polling record status
            updateJobStatus('Completed', fileId, null);

            // Generating the direct download url
            String downloadUrl = URL.getOrgDomainUrl().toExternalForm() + '/sfc/servlet.shepherd/document/download/' + fileId;
            String body = 'Your Price Sheet export is complete. You can download the zip file here:\n\n' + downloadUrl;
            sendEmail(true, body, fileId, userId);
        }
    }

    // Method to update the polling record
    private void updateJobStatus(String status, String fileId, String errorMessage) {
        Asynchronous_Polling__c request = new Asynchronous_Polling__c(
            Id = this.pollingRecordId,
            Status__c = status,
            Related_Id__c = fileId, 
            Error_Message__c = errorMessage
        );
        update request;
    }
}