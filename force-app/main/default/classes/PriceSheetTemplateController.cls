/**********************************************************************************************************
* Purpose        : This apex class is used to pull the data and generate the Pricesheet PDF
* Created        : ABGMSA-255 | Rohith Kumar, CPS | 2025-11-05
* Test Class Name: PriceSheetTemplateControllerTests
***********************************************************************************************************/
public with sharing class PriceSheetTemplateController {
    public Price_Sheet__c priceSheet { get; set; }
    public List<Price_Sheet_Details__c> primeModels { get; set; }
    public List<Price_Sheet_Details__c> standardModels { get; set; }
    public List<Price_Sheet_PDF_Column_Config__mdt> dynamicFields { get; set; }
    public String logoUrl { get; set; }

    // --- ACCESS CHECK ---
    @AuraEnabled(cacheable=true)
    public static Boolean checkAccess() {
        return true;
    }

    public PriceSheetTemplateController(ApexPages.StandardController controller) {
        Id sheetId = controller.getId();
        this.primeModels = new List<Price_Sheet_Details__c>();
        this.standardModels = new List<Price_Sheet_Details__c>();
        
        try {
            this.dynamicFields = [SELECT Column_Label__c, Field_API_Name__c, Alignment__c, Display_Order__c 
                FROM Price_Sheet_PDF_Column_Config__mdt 
                ORDER BY Display_Order__c ASC];
        } catch (Exception e) {
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR, 'Could not load PDF Column Config metadata. ' + e.getMessage()));
            return;
        }
        
        if (this.dynamicFields.isEmpty()) {
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR, 'No PDF Column Config records found. Please create them in Setup.'));
            return;
        }

        Set<String> fieldPaths = new Set<String>();
        for (Price_Sheet_PDF_Column_Config__mdt col : this.dynamicFields) {
            fieldPaths.add(col.Field_API_Name__c);
        }

        fieldPaths.add('Prime_Standard_Lead__c');
        fieldPaths.add('DimWidth__c'); // Required for sorting Prime models
        String detailFields = String.join(new List<String>(fieldPaths), ',');
        
        try {
            // Query Price Sheet header data
            this.priceSheet = [SELECT Id, Division_Logo__c, Name, Pricing__c,
                                      Freight_Terms__c, Truck_Load_Info__c, Effective_Date__c,
                                      Rep_Agency__c, Account__r.Name
                               FROM Price_Sheet__c
                               WHERE Id = :sheetId
                               LIMIT 1];

            if (this.priceSheet != null) {
                this.logoUrl = extractLogoUrl(this.priceSheet.Division_Logo__c);
            }

            // Query Prime Models with database-level sorting: Name ASC, DimWidth ASC
            String primeQuery = 'SELECT ' + detailFields + 
                               ' FROM Price_Sheet_Details__c ' +
                               ' WHERE Net_Sheet__c = :sheetId ' +
                               ' AND Prime_Standard_Lead__c = \'Prime\' ' +
                               ' ORDER BY Name ASC NULLS LAST, DimWidth__c ASC NULLS LAST';
            this.primeModels = Database.query(primeQuery);
            
            // Query Standard/Non-Standard Models with database-level sorting: Lead Time DESC, Name ASC
            String standardQuery = 'SELECT ' + detailFields + 
                                  ' FROM Price_Sheet_Details__c ' +
                                  ' WHERE Net_Sheet__c = :sheetId ' +
                                  ' AND Prime_Standard_Lead__c != \'Prime\' ' +
                                  ' ORDER BY Prime_Standard_Lead__c DESC NULLS FIRST, Name ASC NULLS LAST';
            this.standardModels = Database.query(standardQuery);
            
        } catch (Exception e) {
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR, 'Error running query: ' + e.getMessage()));
        }
    }

    @TestVisible
    private static String extractLogoUrl(String htmlString) {
        if (String.isBlank(htmlString)) {
            return null;
        }
        Matcher m = Pattern.compile('src="(/resource/[^"]+)"').matcher(htmlString);
        if (m.find()) {
            String src = m.group(1);
            String baseUrl = System.URL.getOrgDomainUrl().toExternalForm();
            return baseUrl + src;
        }
        return null;
    }

    @AuraEnabled
    public static Map<String, String> getPriceSheetBase64(Id sheetId) {
        try {
            Price_Sheet__c ps = [SELECT Name, Rep_Agency__c FROM Price_Sheet__c WHERE Id = :sheetId LIMIT 1];

            String repAgency = (String.isNotBlank(ps.Rep_Agency__c)) ? ps.Rep_Agency__c + ' ' : '';
            String name = (String.isNotBlank(ps.Name)) ? ps.Name : 'PriceSheet';
            String fileName = repAgency + name + '_Price Sheet.pdf';

            PageReference pdfPage = Page.PriceSheetPDFTemplate;
            pdfPage.getParameters().put('id', sheetId);
            pdfPage.getParameters().put('shouldDownload', 'true');
            
            Blob pdfBlob;
            
            if (Test.isRunningTest()) { 
                pdfBlob = Blob.valueOf('Test PDF'); 
            } else {
                pdfBlob = pdfPage.getContentAsPDF();
            }
            
            Map<String, String> result = new Map<String, String>();
            result.put('fileName', fileName);
            result.put('base64', EncodingUtil.base64Encode(pdfBlob));
            
            return result;

        } catch (Exception e) {
            throw new AuraHandledException('Error generating PDF: ' + e.getMessage());
        }
    }
}