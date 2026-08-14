/**********************************************************************************************************
* Purpose        : This apex class is used to handle the report running and data retrieval.
* Created        : ABGMSA-255 | Rohith Kumar, CPS | 2025-11-10
***********************************************************************************************************/
public with sharing class ReportController {

    // Interface & Default Runner
    public interface IReportRunner {
        Reports.ReportResults runReport(String reportId, Boolean includeDetails);
    }

    public class DefaultReportRunner implements IReportRunner {
        public Reports.ReportResults runReport(String reportId, Boolean includeDetails) {
            return Reports.ReportManager.runReport(reportId, includeDetails);
        }
    }

    @TestVisible
    private static IReportRunner reportRunner = new DefaultReportRunner();

    @TestVisible
    public static void setReportRunner(IReportRunner runner) {
        reportRunner = (runner == null) ? new DefaultReportRunner() : runner;
    }

    // Data Wrappers
    public class LabelValueWrapper {
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String value { get; set; }
        public LabelValueWrapper(String label, String value) {
            this.label = label;
            this.value = value;
        }
    }

    public class ReportDataWrapper {
        @AuraEnabled public List<Map<String, Object>> columns { get; set; }
        @AuraEnabled public List<Map<String, Object>> data { get; set; }
        public ReportDataWrapper() {
            this.columns = new List<Map<String, Object>>();
            this.data = new List<Map<String, Object>>();
        }
    }

    // Controller Methods
    @AuraEnabled(cacheable=true)
    public static List<LabelValueWrapper> getReportFolders() {
        List<LabelValueWrapper> options = new List<LabelValueWrapper>();
        // No Try-Catch needed for simple queries
        for (Folder f : [SELECT Id, Name FROM Folder WHERE Type = 'Report' ORDER BY Name]) {
            if (String.isNotBlank(f.Name)) {
                options.add(new LabelValueWrapper(f.Name, f.Id));
            }
        }
        return options;
    }

    @AuraEnabled(cacheable=true)
    public static List<LabelValueWrapper> getTabularReportsInFolder(String folderId) {
        List<LabelValueWrapper> options = new List<LabelValueWrapper>();
        for (Report r : [SELECT Id, Name FROM Report WHERE OwnerId = :folderId AND Format = 'Tabular' ORDER BY Name]) {
            if (String.isNotBlank(r.Name)) {
                options.add(new LabelValueWrapper(r.Name, r.Id));
            }
        }
        return options;
    }

    @AuraEnabled
    public static ReportDataWrapper getReportData(String reportId) {
        ReportDataWrapper wrapper = new ReportDataWrapper();

        try {
            // 1. Run Report
            Reports.ReportResults results = reportRunner.runReport(reportId, true);
            Reports.ReportMetadata metadata = results.getReportMetadata();
            Reports.ReportExtendedMetadata extendedMetadata = results.getReportExtendedMetadata();

            Map<String, Reports.DetailColumn> columnDetailsMap =
                (extendedMetadata != null && extendedMetadata.getDetailColumnInfo() != null)
                ? extendedMetadata.getDetailColumnInfo()
                : new Map<String, Reports.DetailColumn>();

            List<String> fieldApiNames = new List<String>();
            List<Boolean> isIdColumnList = new List<Boolean>();

            // 2. Build Columns
            if (metadata != null && metadata.getDetailColumns() != null) {
                for (String apiName : metadata.getDetailColumns()) {
                    Reports.DetailColumn colDetail = columnDetailsMap.get(apiName);
                    String label = (colDetail != null) ? colDetail.getLabel() : apiName;

                    Boolean isIdColumn = apiName != null && 
                        (apiName.endsWithIgnoreCase('Id') || apiName.equalsIgnoreCase('CUST_ID') || apiName.endsWithIgnoreCase('Price_Sheet_SAFE_ID__c'));

                    isIdColumnList.add(isIdColumn);
                    fieldApiNames.add(apiName);

                    Map<String, Object> col = new Map<String, Object>();
                    col.put('label', label);
                    col.put('fieldName', apiName);

                    if (isIdColumn) {
                        col.put('type', 'url');
                        col.put('typeAttributes', new Map<String, Object>{
                            'label' => new Map<String, Object>{ 'fieldName' => apiName + '_Label' },
                            'target' => '_blank'
                        });
                    } else {
                        col.put('type', 'text');
                    }
                    wrapper.columns.add(col);
                }
            }

            // 3. Get Rows
            Reports.ReportFactWithDetails factMap = null;
            if (results.getFactMap() != null && results.getFactMap().containsKey('T!T')) {
                Object factObj = results.getFactMap().get('T!T');
                if (factObj instanceof Reports.ReportFactWithDetails) {
                    factMap = (Reports.ReportFactWithDetails) factObj;
                }
            }

            // 4. Process Rows
            if (factMap != null && factMap.getRows() != null) {
                String psPrefix = Price_Sheet__c.SObjectType.getDescribe().getKeyPrefix();

                for (Reports.ReportDetailRow row : factMap.getRows()) {
                    // Extract values and labels into simple lists to pass to helper
                    List<Object> values = new List<Object>();
                    List<String> labels = new List<String>();
                    
                    for(Reports.ReportDataCell cell : row.getDataCells()) {
                        values.add(cell != null ? cell.getValue() : null);
                        labels.add(cell != null ? cell.getLabel() : null);
                    }

                    // Call the helper
                    Map<String, Object> rowData = processReportRow(
                        values, 
                        labels, 
                        fieldApiNames, 
                        isIdColumnList, 
                        psPrefix
                    );

                    if (rowData.containsKey('Id')) {
                        wrapper.data.add(rowData);
                    }
                }
            }
            return wrapper;

        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    //Helper method to process a single row.
    @TestVisible
    private static Map<String, Object> processReportRow(
        List<Object> cellValues, 
        List<String> cellLabels, 
        List<String> fieldApiNames, 
        List<Boolean> isIdColumnList,
        String psPrefix
    ) {
        Map<String, Object> rowData = new Map<String, Object>();
        String recordId = null;

        for (Integer i = 0; i < fieldApiNames.size(); i++) {
            if (i >= cellValues.size()) break;

            String fieldName = fieldApiNames.get(i);
            Boolean isIdCol = isIdColumnList.get(i);
            Object valObj = cellValues.get(i);
            String labelStr = cellLabels.get(i);

            if (isIdCol) {
                rowData.put(fieldName, '/' + String.valueOf(valObj));
                rowData.put(fieldName + '_Label', labelStr);
            } else {
                rowData.put(fieldName, labelStr);
            }

            // ID Recognition Logic
            if (isIdCol && valObj != null && psPrefix != null) {
                String valStr = String.valueOf(valObj);
                if (valStr.startsWith(psPrefix)) {
                    recordId = valStr;
                } else {
                    try {
                        Id castId = (Id) valStr;
                        if (String.valueOf(castId).startsWith(psPrefix)) {
                            recordId = String.valueOf(castId);
                        }
                    } catch (Exception ignore) {}
                }
            }
        }

        if (recordId != null) {
            rowData.put('Id', recordId);
        }
        return rowData;
    }
}