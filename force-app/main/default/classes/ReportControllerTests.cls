/**********************************************************************************************************
 * Purpose: Test Class for ReportController.cls
 * Created By: ABGMSA-255 | Rohith Kumar, CPS | 2025-11-26
 ***********************************************************************************************************/
@isTest
private with sharing class ReportControllerTests {

    // MOCK RUNNER
    public class MockReportRunner implements ReportController.IReportRunner {
        private Reports.ReportResults mockResults;
        public MockReportRunner(Reports.ReportResults results) {
            this.mockResults = results;
        }
        public Reports.ReportResults runReport(String reportId, Boolean includeDetails) {
            return this.mockResults;
        }
    }

    @isTest
    static void testProcessReportRow_DirectLogic() {
        // 1. Setup Dummy Data
        String psPrefix = Price_Sheet__c.SObjectType.getDescribe().getKeyPrefix();
        // Ensure prefix is not null (mock it if necessary, but Describe usually works)
        if(psPrefix == null) psPrefix = 'a00'; 
        
        String validId = psPrefix + '000000000001';
        
        // Simulating a row with two columns: "Subject" (Text) and "CUST_ID" (ID)
        List<Object> cellValues = new List<Object>{ 'Subject Test', validId };
        List<String> cellLabels = new List<String>{ 'Subject Test', 'PS-001' };
        List<String> fieldApiNames = new List<String>{ 'Subject', 'CUST_ID' };
        List<Boolean> isIdColumnList = new List<Boolean>{ false, true };

        // 2. Call the private helper method directly
        Test.startTest();
        Map<String, Object> result = ReportController.processReportRow(
            cellValues, 
            cellLabels, 
            fieldApiNames, 
            isIdColumnList, 
            psPrefix
        );
        Test.stopTest();

        // 3. Assertions
        Assert.areEqual(validId, result.get('Id'), 'Logic should extract the Record ID based on prefix');
        Assert.areEqual('/' + validId, result.get('CUST_ID'), 'ID column should be URL formatted');
        Assert.areEqual('PS-001', result.get('CUST_ID_Label'), 'ID Label should be set');
        Assert.areEqual('Subject Test', result.get('Subject'), 'Text column should map correctly');
    }

    @isTest
    static void testGetReportData_Structure() {
        // Mock JSON returning columns but empty rows
        String jsonResults = 
        '{' +
        '   "reportMetadata": {' +
        '       "reportFormat": "TABULAR",' +
        '       "detailColumns": ["Subject", "CUST_ID"],' +
        '       "hasDetailRows": true,' +
        '       "groupingsDown": [],' + 
        '       "groupingsAcross": []' + 
        '   },' +
        '   "reportExtendedMetadata": {' +
        '       "detailColumnInfo": {' +
        '           "CUST_ID": { "label": "Price Sheet ID" },' +
        '           "Subject": { "label": "Subject" }' +
        '       }' +
        '   },' +
        '   "factMap": {' +
        '       "T!T": {' +
        '           "aggregates": [],' +  
        '           "rows": []' + 
        '       }' +
        '   }' +
        '}';

        Reports.ReportResults mockResultsObj =
            (Reports.ReportResults) JSON.deserialize(jsonResults, Reports.ReportResults.class);
        
        ReportController.setReportRunner(new MockReportRunner(mockResultsObj));

        Test.startTest();
        ReportController.ReportDataWrapper wrapper = ReportController.getReportData('00OFAKE');
        Test.stopTest();

        // Validate Columns
        Assert.isNotNull(wrapper.columns);
        Assert.areEqual(2, wrapper.columns.size(), 'Should parse 2 columns');
        Assert.areEqual('text', wrapper.columns[0].get('type'));
        Assert.areEqual('url', wrapper.columns[1].get('type'));
    }

    @isTest
    static void testGetReportFolders() {
        Test.startTest();
        List<ReportController.LabelValueWrapper> results = ReportController.getReportFolders();
        Test.stopTest();
        Assert.isNotNull(results, 'Should return a list (empty or populated)');
    }

    @isTest
    static void testGetTabularReports() {
        String fakeFolderId = '00l000000000000';
        Test.startTest();
        List<ReportController.LabelValueWrapper> results = ReportController.getTabularReportsInFolder(fakeFolderId);
        Test.stopTest();
        Assert.isNotNull(results, 'Should return a list');
    }

    @isTest
    static void testGetReportData_ExceptionHandling() {
        ReportController.setReportRunner(null); // Use default runner
        Boolean caught = false;
        Test.startTest();
        try {
            // This will fail because the ID is invalid
            ReportController.getReportData('BAD_ID');
        } catch (AuraHandledException e) {
            caught = true;
        }
        Test.stopTest();
        Assert.isTrue(caught, 'Should catch exceptions and throw AuraHandledException');
    }
}