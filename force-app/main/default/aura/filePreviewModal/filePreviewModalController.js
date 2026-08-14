({
    zoomIn: function(component) {
        var zoom = component.get("v.zoomLevel");
        zoom = Math.min(zoom + 25, 200); // Cap at 200%
        component.set("v.zoomLevel", zoom);
    },
    
    zoomOut: function(component) {
        var zoom = component.get("v.zoomLevel");
        zoom = Math.max(zoom - 25, 25); // Minimum 25%
        component.set("v.zoomLevel", zoom);
    },
    
    nextFile: function(component) {
        var currentIndex = component.get("v.currentFileIndex");
        var fileCount = component.get("v.fileUrls").length;
    
        if (currentIndex < fileCount - 1) {
            var newIndex = currentIndex + 1;
            component.set("v.currentFileIndex", newIndex);
    
            // Load the new file into iframe
            var newUrl = component.get("v.fileUrls")[newIndex];
            var iframe = document.querySelector('.preview-iframe');
            if (iframe) {
                iframe.src = newUrl;
            }
        }
    },
    
    previousFile: function(component) {
        var currentIndex = component.get("v.currentFileIndex");
    
        if (currentIndex > 0) {
            var newIndex = currentIndex - 1;
            component.set("v.currentFileIndex", newIndex);
    
            // Load the new file into iframe
            var newUrl = component.get("v.fileUrls")[newIndex];
            var iframe = document.querySelector('.preview-iframe');
            if (iframe) {
                iframe.src = newUrl;
            }
        }
    },    
  
toggleViewMode: function(component) {
    const currentMode = component.get("v.viewMode");
    const newMode = currentMode === "single" ? "all" : "single";
    component.set("v.viewMode", newMode);

    if (newMode === "single") {
        component.set("v.previewAllInitialized", false);
        return;
    }

    // Preview All mode logic
    component.set("v.previewAllInitialized", true);

    const fileUrls = component.get("v.fileUrls");
    const files = fileUrls.map(url => {
        try {
            const urlObj = new URL(url, window.location.origin);
            return {
                versionId: urlObj.searchParams.get("versionId"),
                contentId: urlObj.searchParams.get("contentId") || "",
                ext: urlObj.searchParams.get("ext") || url.split(".").pop().split("?")[0].toLowerCase()
            };
        } catch (e) {
            console.error("Failed parsing file URL:", url);
            return null;
        }
    }).filter(f => f && f.versionId);

    if (files.length === 0) {
        console.warn("No valid files found to preview.");
        return;
    }

    const filesJson = encodeURIComponent(JSON.stringify(files));
    const vfUrl = "/apex/MergedPrintPage?files=" + filesJson;

    setTimeout(() => {
        const iframe = component.find("mergedPreviewFrame");
        if (iframe && iframe.getElement()) {
            iframe.getElement().src = vfUrl;
        } else {
            console.warn("mergedPreviewFrame not found in DOM");
        }
    }, 100);
}


,
    
    printCurrentFile: function(component) {
        var currentIndex = component.get("v.currentFileIndex");
        var fileUrls = component.get("v.fileUrls");
        var url = fileUrls[currentIndex];
        var iframeSelector = component.get("v.viewMode") === "single" 
            ? '.preview-iframe' 
            : '.preview-iframe-all';
        
        var iframe = document.querySelectorAll(iframeSelector)[currentIndex];
  
        if (!iframe) return;
  
        function handleMessage(event) {
            if (event.data && event.data.status === 'readyToPrint') {
                iframe.contentWindow.postMessage({ action: 'print' }, '*');
                window.removeEventListener('message', handleMessage);
            }
        }
  
        window.addEventListener('message', handleMessage);
  
        if (iframe.src !== url) {
            iframe.src = url;
        } else {
            iframe.contentWindow.postMessage({ action: 'print' }, '*');
            window.removeEventListener('message', handleMessage);
        }
    },
  
    printAllFiles: function(component) {
    var iframeCmp = component.find("mergedPreviewFrame");
    if (!iframeCmp || !iframeCmp.getElement()) {
        console.error("Preview iframe not found.");
        return;
    }

    var iframeElem = iframeCmp.getElement();

    // Optional: listen for readyToPrint event
    function handleMessage(event) {
        if (event.data && event.data.status === 'readyToPrint') {
            iframeElem.contentWindow.postMessage({ action: 'print' }, '*');
            window.removeEventListener('message', handleMessage);
        }
    }

    window.addEventListener('message', handleMessage);

    // Trigger print request (if ready)
    try {
        iframeElem.contentWindow.postMessage({ action: 'print' }, '*');
    } catch (e) {
        console.warn('iframe not yet ready', e);
    }
}


    
    
    
    
    
  })