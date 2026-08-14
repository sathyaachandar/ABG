({
    doInit : function(component, event, helper) {
        var action = component.get("c.fetchFiles");
        action.setParams({ recordId: component.get("v.recordId") });

        action.setCallback(this, function(response) {
            if (response.getState() === "SUCCESS") {
                var files = response.getReturnValue();
                files.forEach(f => f.selected = false); // add selected flag
                component.set("v.files", files);
            } else {
                component.set("v.error", "Failed to load files.");
            }
        });

        $A.enqueueAction(action);
    },

    toggleFilesSection : function(component) {
        component.set("v.isFilesVisible", !component.get("v.isFilesVisible"));
    },

    handleSelectFile : function(component, event) {
        var fileId = event.getSource().get("v.value");
        var isChecked = event.getSource().get("v.checked");
        var files = component.get("v.files") || [];
        var selectedFileIds = [];

        files.forEach(function(file) {
            if (file.ContentDocumentId === fileId) {
                file.selected = isChecked;
            }
            if (file.selected) {
                selectedFileIds.push(file.ContentDocumentId);
            }
        });

        var allSelected = files.length > 0 && files.every(f => f.selected);
        component.set("v.selectAll", allSelected);
        component.set("v.selectedFileIds", selectedFileIds);
        component.set("v.files", files);
    },

    handleSelectAll : function(component, event) {
        var isSelectAll = event.getSource().get("v.checked");
        var files = component.get("v.files") || [];
        var selectedFileIds = [];

        files.forEach(function(file) {
            file.selected = isSelectAll;
            if (isSelectAll) {
                selectedFileIds.push(file.ContentDocumentId);
            }
        });

        component.set("v.selectAll", isSelectAll);
        component.set("v.selectedFileIds", selectedFileIds);
        component.set("v.files", files);
    },

    printSelectedFiles : function(component) {
        var selectedFileIds = component.get("v.selectedFileIds");
        var allFiles = component.get("v.files");

        if (!selectedFileIds || selectedFileIds.length === 0) {
            $A.get("e.force:showToast").setParams({
                "title": "Error",
                "message": "Please select at least one file to print",
                "type": "error"
            }).fire();
            return;
        }

        var filesToPrint = allFiles.filter(file => selectedFileIds.includes(file.ContentDocumentId));
        var fileUrls = filesToPrint.map(file =>
            '/apex/previewDoc?versionId=' + file.VersionId +
            '&contentId=' + file.ContentDocumentId +
            '&ext=' + file.FileExtension
        );
		console.log('fileUrls'+fileUrls);
        $A.createComponent("c:filePreviewModal", { fileUrls: fileUrls }, function(content, status) {
            if (status === "SUCCESS") {
                component.find("overlayLib").showCustomModal({
                    header: "Preview & Print Files",
                    body: content,
                    showCloseButton: true,
                    cssClass: "slds-modal_large"
                });
            }
        });
    }
})