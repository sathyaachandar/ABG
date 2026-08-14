public class Price_SheetCloneWithItemsController {

    private ApexPages.StandardController controller { get; set; }
    private Price_Sheet__c ps { get; set; }
    public ID newRecordId { get; set; }

    public Price_SheetCloneWithItemsController(ApexPages.StandardController controller) {
        this.controller = controller;
        ps = (Price_Sheet__c) controller.getRecord();
    }

    public PageReference cloneWithItems() {
        Savepoint sp = Database.setSavepoint();
        Price_Sheet__c newPO;

        try {
            ps = [SELECT Account__c, Brand__c, Effective_Date__c, Freight_Terms__c, Id, Name, Pass_Through__c, Price_Sheet_ID_Bathcraft_Org__c, Pricing__c, Truck_Load_Info__c FROM Price_Sheet__c WHERE Id = :ps.Id];
            newPO = ps.clone(false);
            newPO.Account__c = ps.Account__c;
            newPO.Brand__c = ps.Brand__c;
            newPO.Effective_Date__c = ps.Effective_Date__c;
            newPO.Freight_Terms__c = ps.Freight_Terms__c;
            newPO.Name = ps.Name;
            newPO.Pass_Through__c = ps.Pass_Through__c;
            newPO.Price_Sheet_ID_Bathcraft_Org__c = ps.Price_Sheet_ID_Bathcraft_Org__c;
            newPO.Pricing__c = ps.Pricing__c;
            newPO.Truck_Load_Info__c = ps.Truck_Load_Info__c;
            insert newPO;

            newRecordId = newPO.Id;

            List<Price_Sheet_Details__c> items = new List<Price_Sheet_Details__c>();
            for (Price_Sheet_Details__c psd : [SELECT CA_Price_Sheet__c, ERP_Part_Match__c, Brand__c, Description_del__c, Dimensions__c, Expired_Price__c, Group_CA_Price_Sheet_Lookup__c, Group_CA_Price_Sheet_Portal_User__c, Group_Price_Sheet_lookup__c, Group_Price_Sheet_Portal_URL__c, Group_Price_Sheet__c, Hand__c, Prime_Standard_Lead__c, Name, Net_Price__c, Net_Sheet__c, Part_Number__c FROM Price_Sheet_Details__c WHERE Net_Sheet__c = :ps.Id]) {
                Price_Sheet_Details__c newPSD = psd.clone(false);
                newPSD.Net_Sheet__c = newPO.Id;
                newPSD.Account__c = newPO.Account__c;
                newPSD.Brand__c = psd.Brand__c;
                newPSD.CA_Price_Sheet__c = psd.CA_Price_Sheet__c;
                newPSD.Description_del__c = psd.Description_del__c;
                newPSD.Dimensions__c = psd.Dimensions__c;
                newPSD.Expired_Price__c = psd.Expired_Price__c;
                newPSD.Group_CA_Price_Sheet_Lookup__c = psd.Group_CA_Price_Sheet_Lookup__c;
                newPSD.Group_CA_Price_Sheet_Portal_User__c = psd.Group_CA_Price_Sheet_Portal_User__c;
                newPSD.Group_Price_Sheet_lookup__c = psd.Group_Price_Sheet_lookup__c;
                newPSD.Group_Price_Sheet_Portal_URL__c = psd.Group_Price_Sheet_Portal_URL__c;
                newPSD.Group_Price_Sheet__c = psd.Group_Price_Sheet__c;
                newPSD.Hand__c = psd.Hand__c;
                newPSD.Prime_Standard_Lead__c = psd.Prime_Standard_Lead__c;
                newPSD.Name = psd.Name;
                newPSD.Net_Price__c = psd.Net_Price__c;
                newPSD.Part_Number__c = psd.Part_Number__c;
                newPSD.ERP_Part_Match__c = psd.ERP_Part_Match__c;
                items.add(newPSD);
            }
            insert items;

        } catch (Exception e) {
            Database.rollback(sp);
            ApexPages.addMessages(e);
            return null;
        }

        return null; // No need to return a PageReference as redirection is handled in the VF page
    }
}