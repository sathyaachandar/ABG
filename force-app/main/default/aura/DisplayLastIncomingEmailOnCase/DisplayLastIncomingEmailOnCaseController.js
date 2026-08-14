({
    doInit : function(component, event, helper) {
        console.log("doInit");
        var newRecordId = component.get("v.recordId");
        var action = component.get("c.getLastEmailCase");
        action.setParams({
            "recordId": newRecordId
        });
               
        action.setCallback(this, function(response) {
            console.log("Callback started");
            component.set("v.truthy", false);
            component.set("v.ownedCase", false);
            var state = response.getState();
            console.log("State:", state);
            if (state === "SUCCESS") {
                console.log("SUCCESS state");
                var returnValue = response.getReturnValue();
                console.log("Return value:", returnValue);
                if(returnValue !== null){
                    console.log("Return value is not null - setting truthy to true");
                    component.set("v.truthy", true);
                    var result = returnValue;
                    console.log("Email ID:", result.Id);
                    component.set("v.emailId", result.Id);
                    
                    console.log("Getting current user ID...");
                    var userId = $A.get("$SObjectType.CurrentUser.Id");
                    console.log("Current User ID:", userId);
                    console.log("Case Owner ID:", result.caseInfo.OwnerId);
                    
                    if(userId === result.caseInfo.OwnerId){
                        console.log("User owns case - setting ownedCase to true");
                        component.set("v.ownedCase", true);
                    }
                    if(!result.email.HtmlBody){
                        console.log("No HTML body, using text body");
                        component.set("v.haveNotHtmlBody", true);
                        component.set("v.TextBody", result.email.TextBody);
                    }
                    console.log("Callback processing complete");
            	} else {
                    console.log("Return value is NULL");
                }
            }
            else {
                console.log("Failed with state: " + state);
            }
        });
        $A.enqueueAction(action);
    },
    doInit2 : function(component, event, helper) {
        console.log("doInit 2 event");

    }
})