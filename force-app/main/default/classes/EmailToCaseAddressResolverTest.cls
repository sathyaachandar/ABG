@IsTest
public class EmailToCaseAddressResolverTest {
    
    @IsTest
    static void testResolveAddress() {
        // Query some existing CMDT records
        List<EmailToCaseConfig__mdt> configs = [
            SELECT EmailAddress__c
            FROM EmailToCaseConfig__mdt
            WHERE EmailAddress__c != null
            LIMIT 1
        ];
        System.assertEquals(1, configs.size(), 'At least one CMDT record should exist for testing.');
        
        String firstEmail = configs[0].EmailAddress__c.toLowerCase();
        
        List<EmailToCaseAddressResolver.InputWrapper> inputs = new List<EmailToCaseAddressResolver.InputWrapper>();
        
        // Case 1: Exact match
        EmailToCaseAddressResolver.InputWrapper input1 = new EmailToCaseAddressResolver.InputWrapper();
        input1.toAddressString = firstEmail;
        input1.emailMessageId = null;
        inputs.add(input1);
        
        // Case 2: SAME valid email only (no extra addresses!)
        EmailToCaseAddressResolver.InputWrapper input2 = new EmailToCaseAddressResolver.InputWrapper();
        input2.toAddressString = firstEmail;
        input2.emailMessageId = null;
        inputs.add(input2);
        
        // Case 3: No match
        EmailToCaseAddressResolver.InputWrapper input3 = new EmailToCaseAddressResolver.InputWrapper();
        input3.toAddressString = 'nomatch@nowhere.com';
        input3.emailMessageId = null;
        inputs.add(input3);
        
        // Act
        Test.startTest();
        List<EmailToCaseAddressResolver.OutputWrapper> results = EmailToCaseAddressResolver.resolveAddress(inputs);
        Test.stopTest();
        
        // Assert
        System.assertEquals(3, results.size(), 'Should return 3 results');
        System.assertEquals(firstEmail, results[0].matchedAddress, 'Case 1 should match');
        System.assertEquals(firstEmail, results[1].matchedAddress, 'Case 2 should match');
        System.assertEquals(null, results[2].matchedAddress, 'Case 3 should have no match');
    }
    
    @IsTest
    static void testResolveAddressWithSiblingCases() {
        // Query existing CMDT records
        List<EmailToCaseConfig__mdt> configs = [
            SELECT EmailAddress__c
            FROM EmailToCaseConfig__mdt
            WHERE EmailAddress__c != null
            LIMIT 2
        ];
        System.assertEquals(2, configs.size(), 'At least two CMDT records required');
        
        String email1 = configs[0].EmailAddress__c.toLowerCase();
        String email2 = configs[1].EmailAddress__c.toLowerCase();
        
        // Test Contact
        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            Email = 'testcustomer@example.com'
        );
        insert testContact;
        
        // Two Cases
        List<Case> cases = new List<Case>{
            new Case(
                Subject = 'Test Email Subject',
                ContactId = testContact.Id,
                Origin = 'Email',
                Status = 'New'
            ),
                new Case(
                    Subject = 'Test Email Subject',
                    ContactId = testContact.Id,
                    Origin = 'Email',
                    Status = 'New'
                )
                };
                    insert cases;
        
        // EmailMessages (each with a SINGLE valid email)
        List<EmailMessage> emails = new List<EmailMessage>{
            new EmailMessage(
                ParentId = cases[0].Id,
                FromAddress = 'testcustomer@example.com',
                ToAddress = email1,
                Subject = 'Test Email Subject',
                TextBody = 'Test body',
                Incoming = true,
                Status = '0'
            ),
                new EmailMessage(
                    ParentId = cases[1].Id,
                    FromAddress = 'testcustomer@example.com',
                    ToAddress = email2,
                    Subject = 'Test Email Subject',
                    TextBody = 'Test body',
                    Incoming = true,
                    Status = '0'
                )
                };
                    insert emails;
        
        // Inputs (ONE email per input)
        List<EmailToCaseAddressResolver.InputWrapper> inputs = new List<EmailToCaseAddressResolver.InputWrapper>();
        
        EmailToCaseAddressResolver.InputWrapper input1 = new EmailToCaseAddressResolver.InputWrapper();
        input1.toAddressString = email1;
        input1.emailMessageId = emails[0].Id;
        inputs.add(input1);
        
        EmailToCaseAddressResolver.InputWrapper input2 = new EmailToCaseAddressResolver.InputWrapper();
        input2.toAddressString = email2;
        input2.emailMessageId = emails[1].Id;
        inputs.add(input2);
        
        // Act
        Test.startTest();
        List<EmailToCaseAddressResolver.OutputWrapper> results = EmailToCaseAddressResolver.resolveAddress(inputs);
        Test.stopTest();
        
        // Assert outputs
        System.assertEquals(2, results.size());
        System.assertEquals(email1, results[0].matchedAddress, 'First case should get email1');
        System.assertEquals(email2, results[1].matchedAddress, 'Second case should get email2');
        
        // Assert DB updates
        List<Case> updatedCases = [
            SELECT Email_To_Case_Address__c
            FROM Case
            WHERE Id IN :cases
            ORDER BY Id
        ];
        
        System.assertEquals(email1, updatedCases[0].Email_To_Case_Address__c);
        System.assertEquals(email2, updatedCases[1].Email_To_Case_Address__c);
    }
    
}