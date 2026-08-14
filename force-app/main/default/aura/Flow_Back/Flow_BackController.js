({
    goBack : function(component, event, helper) {
        let recordId = component.get("v.recordId");
        console.log("Record ID: ", recordId);

        if (recordId.startsWith("0WO"))  {
            console.error("Record ID is undefined or null.");
            location.assign("/lightning/o/WorkOrder/list?filterName=__Recent");
        } else if (recordId.startsWith("a2F")) {
            location.assign("/lightning/o/Work_Order_Asset__c/list?filterName=__Recent");
        } else if (recordId.startsWith("500")) {
            location.assign("/lightning/o/Case/list?filterName=__Recent");
        } else {
            console.error("Unexpected recordId format: ", recordId);
            history.back(); // Default to history back if none of the conditions match
        }
    }
});