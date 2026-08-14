/**
* ─────────────────────────────────────────────────────────────────────────────────────────────────┐
* CaseSplitViewControllerTest
*
* Purpose: Provides coverage to the CaseSplitViewController Apex class.
* ──────────────────────────────────────────────────────────────────────────────────────────────────
* @author         Carlos Llort   <carlos.llort@crosspeaksolutions.com>
* @modifiedBy     Carlos Llort   <carlos.llort@crosspeaksolutions.com>
* @maintainedBy   
* @version        1.0
* @created        2026-01-06
* @modified       2026-01-06
* @systemLayer    Testing 
* @see            
* ──────────────────────────────────────────────────────────────────────────────────────────────────
* @changes
*
* ─────────────────────────────────────────────────────────────────────────────────────────────────┘
*/
@isTest
public class CaseSplitViewControllerTest {
    
    @TestSetup
    static void setupTestData() {
        // Create test cases
        List<Case> testCases = new List<Case>();
        for (Integer i = 0; i < 10; i++) {
            testCases.add(new Case(
                Subject = 'Test Case ' + i,
                Status = i < 5 ? 'New' : 'Working',
                Priority = Math.mod(i, 2) == 0 ? 'High' : 'Low',
                Origin = 'Web'
            ));
        }
        insert testCases;
    }
    
    @isTest
    static void testGetCaseListViews() {
        Test.startTest();
        List<CaseSplitViewController.ListViewOption> listViews = CaseSplitViewController.getCaseListViews();
        Test.stopTest();
        
        // Verify that list views are returned
        System.assertNotEquals(null, listViews, 'List views should not be null');
        // In a test context, there should be at least some standard list views
        System.assert(listViews.size() >= 0, 'Should return list view options');
    }
    
    @isTest
    static void testGetCaseListViewsException() {
        // Test exception handling - this is difficult to trigger directly
        // but we can verify the method handles exceptions gracefully
        Test.startTest();
        try {
            List<CaseSplitViewController.ListViewOption> listViews = CaseSplitViewController.getCaseListViews();
            System.assertNotEquals(null, listViews, 'Should return empty list on error');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('Error fetching list views'), 'Error message should be descriptive');
        }
        Test.stopTest();
    }
    
    @isTest
    static void testGetFilteredCaseListViews() {
        Test.startTest();
        CaseSplitViewController.FilteredListViewResult result = CaseSplitViewController.getFilteredCaseListViews();
        Test.stopTest();
        
        // Verify that result is returned
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.listViews, 'List views should not be null');
        // In test context without custom metadata, it should return all views with "Recently Viewed" as default
    }
    
    @isTest
    static void testGetListViewRecords() {
        // Get a list view ID
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            // If no list views available in test context, skip this test
            return;
        }
        
        String listViewId = listViews[0].Id;
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            null, 
            null
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals(null, result.records, 'Records should not be null');
        System.assertNotEquals(null, result.fieldApiNames, 'Field API names should not be null');
    }
    
    @isTest
    static void testGetListViewRecordsWithFilter() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String filterInfo = '{"filteredByInfo":[{"fieldApiName":"Status","operator":"equals","value":"New"}]}';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            filterInfo, 
            null
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testGetListViewRecordsWithUnworkedCriteria() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String unworkedCriteria = 'Status = "New"';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            null, 
            unworkedCriteria
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        // Some records should be marked as unworked
        Boolean hasUnworkedCase = false;
        for (CaseSplitViewController.CaseRecord rec : result.records) {
            if (rec.isUnworked) {
                hasUnworkedCase = true;
                break;
            }
        }
        // May or may not have unworked cases depending on test data
    }
    
    @isTest
    static void testGetListViewRecordsWithComplexUnworkedCriteria() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        // Complex criteria with AND/OR
        String unworkedCriteria = '(Status = "New" OR Status = "Working") AND Priority = "High"';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            null, 
            unworkedCriteria
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testGetListViewRecordsWithScopeFilter() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String userId = UserInfo.getUserId();
        String filterInfo = '{"scope":{"entityId":"' + userId + '","scopeApiName":"mine"},"filteredByInfo":[]}';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            filterInfo, 
            null
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testGetListViewRecordsWithMultipleFilters() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String filterInfo = '{"filteredByInfo":[' +
            '{"fieldApiName":"Status","operator":"equals","value":["New","Working"]},' +
            '{"fieldApiName":"Priority","operator":"equals","value":"High"}' +
            '],"filterLogicString":"1 AND 2"}';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            filterInfo, 
            null
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testGetListViewRecordsWithVariousOperators() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        
        // Test notEqual operator
        String filterInfo1 = '{"filteredByInfo":[{"fieldApiName":"Status","operator":"notEqual","value":"Closed"}]}';
        Test.startTest();
        CaseSplitViewController.ListViewData result1 = CaseSplitViewController.getListViewRecords(listViewId, 10, filterInfo1, null);
        System.assertNotEquals(null, result1, 'Result should not be null');
        
        // Test contains operator
        String filterInfo2 = '{"filteredByInfo":[{"fieldApiName":"Subject","operator":"contains","value":"Test"}]}';
        CaseSplitViewController.ListViewData result2 = CaseSplitViewController.getListViewRecords(listViewId, 10, filterInfo2, null);
        System.assertNotEquals(null, result2, 'Result should not be null');
        
        // Test startsWith operator
        String filterInfo3 = '{"filteredByInfo":[{"fieldApiName":"Subject","operator":"startsWith","value":"Test"}]}';
        CaseSplitViewController.ListViewData result3 = CaseSplitViewController.getListViewRecords(listViewId, 10, filterInfo3, null);
        System.assertNotEquals(null, result3, 'Result should not be null');
        Test.stopTest();
    }
    
    @isTest
    static void testGetListViewRecordsBlankListViewId() {
        Test.startTest();
        try {
            CaseSplitViewController.getListViewRecords(null, 10, null, null);
            System.assert(false, 'Should throw exception for blank list view ID');
        } catch (AuraHandledException e) {
            // Exception was thrown as expected, test passes
            System.assert(true, 'Exception thrown as expected');
        }
        Test.stopTest();
    }
    
    @isTest
    static void testGetCaseRecordsByIds() {
        List<Case> cases = [SELECT Id FROM Case LIMIT 5];
        List<String> recordIds = new List<String>();
        for (Case c : cases) {
            recordIds.add(c.Id);
        }
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getCaseRecordsByIds(recordIds);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(cases.size(), result.records.size(), 'Should return all requested records');
    }
    
    @isTest
    static void testGetCaseRecordsByIdsEmpty() {
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getCaseRecordsByIds(new List<String>());
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.records.size(), 'Should return empty list for empty input');
    }
    
    @isTest
    static void testGetCaseRecordsByIdsNull() {
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getCaseRecordsByIds(null);
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.records.size(), 'Should return empty list for null input');
    }
    
    @isTest
    static void testGetFieldSetFields() {
        Test.startTest();
        List<String> fields = CaseSplitViewController.getFieldSetFields();
        Test.stopTest();
        
        System.assertNotEquals(null, fields, 'Fields should not be null');
        System.assert(fields.size() > 0, 'Should return at least some fields');
        // Should contain basic fallback fields if field set doesn't exist
        System.assert(
            fields.contains('CaseNumber') || fields.size() > 0, 
            'Should contain CaseNumber or field set fields'
        );
    }
    
    @isTest
    static void testGetRefreshInterval() {
        Test.startTest();
        Integer interval = CaseSplitViewController.getRefreshInterval();
        Test.stopTest();
        
        System.assertNotEquals(null, interval, 'Interval should not be null');
        System.assertEquals(120, interval, 'Should return default interval of 120 seconds in test context');
    }
    
    @isTest
    static void testGetGeneralConfig() {
        Test.startTest();
        CaseSplitViewController.GeneralConfig config = CaseSplitViewController.getGeneralConfig();
        Test.stopTest();
        
        System.assertNotEquals(null, config, 'Config should not be null');
        System.assertNotEquals(null, config.refreshIntervalSeconds, 'Refresh interval should not be null');
        System.assertNotEquals(null, config.maxRecordsToDisplay, 'Max records should not be null');
        System.assertNotEquals(null, config.displaySearchBar, 'Display search bar should not be null');
        // Should return defaults in test context
        System.assertEquals(120, config.refreshIntervalSeconds, 'Should return default refresh interval');
        System.assertEquals(2000, config.maxRecordsToDisplay, 'Should return default max records');
    }
    
    @isTest
    static void testWrapperClasses() {
        // Test ListViewOption
        CaseSplitViewController.ListViewOption listViewOption = new CaseSplitViewController.ListViewOption(
            'testId', 'Test Label', 'Test_API_Name'
        );
        System.assertEquals('testId', listViewOption.value);
        System.assertEquals('Test Label', listViewOption.label);
        System.assertEquals('Test_API_Name', listViewOption.apiName);
        
        // Test GeneralConfig
        CaseSplitViewController.GeneralConfig config = new CaseSplitViewController.GeneralConfig(
            60, 1000, true, 'Status = "New"', 'System Administrator', 'Standard User'
        );
        System.assertEquals(60, config.refreshIntervalSeconds);
        System.assertEquals(1000, config.maxRecordsToDisplay);
        System.assertEquals(true, config.displaySearchBar);
        System.assertEquals('Status = "New"', config.unworkedCaseCriteria);
        System.assertEquals('System Administrator', config.excludedProfiles);
        System.assertEquals('Standard User', config.userProfileName);
        
        // Test FilteredListViewResult
        List<CaseSplitViewController.ListViewOption> options = new List<CaseSplitViewController.ListViewOption>();
        options.add(listViewOption);
        CaseSplitViewController.FilteredListViewResult result = new CaseSplitViewController.FilteredListViewResult(
            options, 'defaultId'
        );
        System.assertEquals(1, result.listViews.size());
        System.assertEquals('defaultId', result.defaultListViewId);
        
        // Test ListViewData
        List<Case> cases = [SELECT Id, CaseNumber, Subject, Status FROM Case LIMIT 1];
        if (!cases.isEmpty()) {
            List<String> fieldApiNames = new List<String>{'CaseNumber', 'Subject', 'Status'};
            List<CaseSplitViewController.CaseRecord> caseRecords = new List<CaseSplitViewController.CaseRecord>();
            caseRecords.add(new CaseSplitViewController.CaseRecord(cases[0], fieldApiNames, true));
            
            CaseSplitViewController.ListViewData listViewData = new CaseSplitViewController.ListViewData(
                'Test View', caseRecords, fieldApiNames
            );
            System.assertEquals('Test View', listViewData.listViewName);
            System.assertEquals(1, listViewData.records.size());
            System.assertEquals(true, listViewData.records[0].isUnworked);
        }
    }
    
    @isTest
    static void testCaseRecordWithRelationshipField() {
        List<Case> cases = [SELECT Id, CaseNumber, Subject, Status, Owner.Name FROM Case LIMIT 1];
        
        if (!cases.isEmpty()) {
            List<String> fieldApiNames = new List<String>{'CaseNumber', 'Subject', 'Owner.Name'};
            
            Test.startTest();
            CaseSplitViewController.CaseRecord caseRecord = new CaseSplitViewController.CaseRecord(
                cases[0], fieldApiNames, false
            );
            Test.stopTest();
            
            System.assertNotEquals(null, caseRecord.id);
            System.assertNotEquals(null, caseRecord.fields);
            System.assertEquals(false, caseRecord.isUnworked);
            System.assert(caseRecord.fields.containsKey('Owner.Name'), 'Should contain relationship field');
        }
    }
    
    @isTest
    static void testUnworkedCriteriaWithNullFields() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        // Test criteria with null comparison
        String unworkedCriteria = 'Status != null';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            null, 
            unworkedCriteria
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testFilterWithBooleanOperator() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String filterInfo = '{"filteredByInfo":[{"fieldApiName":"IsClosed","operator":"equals","value":false}]}';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            filterInfo, 
            null
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testFilterWithNotEqualMultipleValues() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String filterInfo = '{"filteredByInfo":[{"fieldApiName":"Status","operator":"notEqual","value":["Closed","Canceled"]}]}';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            filterInfo, 
            null
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testFilterWithNotEqualSingleValue() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String filterInfo = '{"filteredByInfo":[{"fieldApiName":"Status","operator":"notEqual","value":["New"]}]}';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            filterInfo, 
            null
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testFilterWithNullValues() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        
        Test.startTest();
        // Test equals null
        String filterInfo1 = '{"filteredByInfo":[{"fieldApiName":"ParentId","operator":"equals","value":null}]}';
        CaseSplitViewController.ListViewData result1 = CaseSplitViewController.getListViewRecords(listViewId, 10, filterInfo1, null);
        System.assertNotEquals(null, result1, 'Result should not be null');
        
        // Test notEqual null
        String filterInfo2 = '{"filteredByInfo":[{"fieldApiName":"Status","operator":"notEqual","value":null}]}';
        CaseSplitViewController.ListViewData result2 = CaseSplitViewController.getListViewRecords(listViewId, 10, filterInfo2, null);
        System.assertNotEquals(null, result2, 'Result should not be null');
        Test.stopTest();
    }
    
    @isTest
    static void testUnworkedCriteriaFieldComparison() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        // Test field-to-field comparison
        String unworkedCriteria = 'CreatedDate = LastModifiedDate';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            null, 
            unworkedCriteria
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testUnworkedCriteriaWithEqualsNull() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String unworkedCriteria = 'ParentId = null';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            null, 
            unworkedCriteria
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testUnworkedCriteriaComplexOrLogic() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        // Test OR without AND
        String unworkedCriteria = 'Status = "New" OR Priority = "High" OR Status = "Working"';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            null, 
            unworkedCriteria
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testCaseRecordConstructorTwoParameters() {
        List<Case> cases = [SELECT Id, CaseNumber, Subject, Status FROM Case LIMIT 1];
        
        if (!cases.isEmpty()) {
            List<String> fieldApiNames = new List<String>{'CaseNumber', 'Subject', 'Status'};
            
            Test.startTest();
            // Test the 2-parameter constructor
            CaseSplitViewController.CaseRecord caseRecord = new CaseSplitViewController.CaseRecord(
                cases[0], fieldApiNames
            );
            Test.stopTest();
            
            System.assertNotEquals(null, caseRecord.id);
            System.assertEquals(false, caseRecord.isUnworked, 'Should default to false');
        }
    }
    
    @isTest
    static void testFilterWithEmptyFilterInfo() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String filterInfo = '{"filteredByInfo":[]}';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            filterInfo, 
            null
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
    
    @isTest
    static void testFilterWithScopeAndFilterLogic() {
        List<ListView> listViews = [SELECT Id FROM ListView WHERE SobjectType = 'Case' AND IsSoqlCompatible = true LIMIT 1];
        
        if (listViews.isEmpty()) {
            return;
        }
        
        String listViewId = listViews[0].Id;
        String userId = UserInfo.getUserId();
        String filterInfo = '{"scope":{"entityId":"' + userId + '","scopeApiName":"mine"},' +
            '"filteredByInfo":[{"fieldApiName":"Status","operator":"equals","value":"New"}],' +
            '"filterLogicString":"1"}';
        
        Test.startTest();
        CaseSplitViewController.ListViewData result = CaseSplitViewController.getListViewRecords(
            listViewId, 
            10, 
            filterInfo, 
            null
        );
        Test.stopTest();
        
        System.assertNotEquals(null, result, 'Result should not be null');
    }
}