public class EmailToCaseAddressResolver {

    public class InputWrapper {
        @InvocableVariable
        public String toAddressString;

        @InvocableVariable
        public String ccAddressString;

        @InvocableVariable
        public Id emailMessageId;
    }

    public class OutputWrapper {
        @InvocableVariable
        public String matchedAddress;
    }

    @InvocableMethod(label='Resolve Email-to-Case Address from To and CC')
    public static List<OutputWrapper> resolveAddress(List<InputWrapper> inputList) {
        // Load all valid email addresses from metadata
        Set<String> validEmailSet = new Set<String>();
        Map<String,String> aliasWithEmail = new Map<String,String>();
        //[ABGMSA-588]
        Set<String> validAliasEmailSet = new Set<String>();
        for (EmailToCaseConfig__mdt m : [
            SELECT EmailAddress__c, Alias_Email_Addresses__c FROM EmailToCaseConfig__mdt WHERE EmailAddress__c != null
        ]) {
            validEmailSet.add(m.EmailAddress__c.trim().toLowerCase());
            
            //[ABGMSA-588]
            if(String.isNotBlank(m.Alias_Email_Addresses__c)){
                for(String alias: m.Alias_Email_Addresses__c.split(',')){
                    String cleanedAlias = alias.trim().toLowerCase();
                    if(String.isNotBlank(cleanedAlias)){
                        validAliasEmailSet.add(cleanedAlias);
                        aliasWithEmail.put(cleanedAlias,m.EmailAddress__c);
                    }
                }
            }
        }

        List<OutputWrapper> outputList = new List<OutputWrapper>();

        for (InputWrapper input : inputList) {
            OutputWrapper result = new OutputWrapper();
            Set<String> allAddresses = new Set<String>();

            // Combine both To and CC addresses
            String combined = '';
            if (String.isNotBlank(input.toAddressString)) combined += input.toAddressString + ';';
            if (String.isNotBlank(input.ccAddressString)) combined += input.ccAddressString;

            // Split by semicolon or comma
            if (String.isNotBlank(combined)) {
                List<String> splitAddresses = combined.split('[;,]');
                for (String addr : splitAddresses) {
                    String cleaned = addr.trim().toLowerCase();
                    if (cleaned != '') allAddresses.add(cleaned);
                }
            }

            // Query for already-assigned addresses from sibling Cases
            Set<String> alreadyUsedAddresses = new Set<String>();
            Id currentCaseId = null;
            
            if (input.emailMessageId != null) {
                try {
                    // Get current email details
                    EmailMessage currentEmail = [
                        SELECT FromAddress, Subject, CreatedDate, ParentId 
                        FROM EmailMessage 
                        WHERE Id = :input.emailMessageId 
                        LIMIT 1
                    ];
                    
                    currentCaseId = currentEmail.ParentId;

                    // Find ALL sibling Cases (including current) with matching email characteristics
                    List<Case> allRelatedCases = [
                        SELECT Id, Email_To_Case_Address__c 
                        FROM Case 
                        WHERE Id IN (
                            SELECT ParentId FROM EmailMessage 
                            WHERE FromAddress = :currentEmail.FromAddress
                            AND Subject = :currentEmail.Subject
                            AND CreatedDate = :currentEmail.CreatedDate
                        )
                        FOR UPDATE
                    ];

                    // Collect already-assigned addresses and assign to current case if needed
                    for (Case c : allRelatedCases) {
                        if (String.isNotBlank(c.Email_To_Case_Address__c)) {
                            alreadyUsedAddresses.add(c.Email_To_Case_Address__c.trim().toLowerCase());
                        }
                    }
                } catch (Exception e) {
                    // If query fails, proceed without exclusions
                    System.debug('Error querying sibling cases: ' + e.getMessage());
                }
            }

            // Find first valid address match that hasn't been used
            List<Case> casesToUpdate = new List<Case>();
            for (String addr : allAddresses) {
                
                //[ABGMSA-588]
                if ((validEmailSet.contains(addr)) && !alreadyUsedAddresses.contains(addr)) {
                    result.matchedAddress = addr;
                }else if(validAliasEmailSet.contains(addr) && !alreadyUsedAddresses.contains(aliasWithEmail.get(addr))){
                    result.matchedAddress = aliasWithEmail.get(addr);
                }else{
                    continue;
                }
                    // Immediately update the Case to claim this address (prevents race conditions)
                    if (currentCaseId != null) {
                        try {
                            Case caseToUpdate = new Case(
                                Id = currentCaseId,
                                Email_To_Case_Address__c = result.matchedAddress
                            );
                            casesToUpdate.add(caseToUpdate);
                        } catch (Exception e) {
                            System.debug('Error updating case with matched address: ' + e.getMessage());
                        }
                    }
                    
                    break;
                
                }
            		update casesToUpdate;
					outputList.add(result);
            
        }

        return outputList;
    }
}