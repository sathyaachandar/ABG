global class FileSharingJob implements Database.Batchable<SObject>, Database.Stateful {

    global Date startDate;
    global Date endDate;

    // Constructor
    global FileSharingJob(Date sd, Date ed) {
        this.startDate = sd;
        this.endDate = ed;
    }

    global Database.QueryLocator start(Database.BatchableContext bc) {

        if (startDate == null) {
            // If no startDate provided, just return 1 record for testing or safe run
            return Database.getQueryLocator([
                SELECT Id, ContentDocumentId, LinkedEntityId
                FROM ContentDocumentLink where LinkedEntityId in (Select id from EmailMessage)
                LIMIT 1
            ]);
        }

        // Normal query using date range
        return Database.getQueryLocator([
            SELECT Id, ContentDocumentId, LinkedEntityId
            FROM ContentDocumentLink
            WHERE LinkedEntityId IN (
                SELECT Id 
                FROM EmailMessage 
                WHERE Legacy_Parent__c != null
                AND CreatedDate >= :startDate
                AND CreatedDate < :endDate
            )
        ]);
    }

    global void execute(Database.BatchableContext bc, List<ContentDocumentLink> scope) {

        if (scope.isEmpty()) return;

        Set<Id> emailIds = new Set<Id>();
        for (ContentDocumentLink cdl : scope) {
            emailIds.add(cdl.LinkedEntityId);
        }

        Map<Id, EmailMessage> emMap = new Map<Id, EmailMessage>(
            [SELECT Id, Legacy_Parent__c FROM EmailMessage WHERE Id IN :emailIds]
        );

        List<ContentDocumentLink> toInsert = new List<ContentDocumentLink>();

        for (ContentDocumentLink oldCdl : scope) {
            EmailMessage em = emMap.get(oldCdl.LinkedEntityId);
            if (em != null && em.Legacy_Parent__c != null) {
                ContentDocumentLink newCdl = new ContentDocumentLink(
                    ContentDocumentId = oldCdl.ContentDocumentId,
                    LinkedEntityId = em.Legacy_Parent__c,
                    ShareType = 'V',
                    Visibility = 'AllUsers'
                );
                toInsert.add(newCdl);
            }
        }

        if (!toInsert.isEmpty()) {
            // Partial insert to allow other records to succeed if some fail
            Database.SaveResult[] results = Database.insert(toInsert, false);
            for (Integer i = 0; i < results.size(); i++) {
                if (!results[i].isSuccess()) {
                    for (Database.Error err : results[i].getErrors()) {
                        System.debug('Error: ' + err.getMessage());
                    }
                }
            }
        }
    }

    global void finish(Database.BatchableContext bc) {
        System.debug('FileSharingJob completed.');
    }
}