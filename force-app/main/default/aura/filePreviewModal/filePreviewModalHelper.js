({
    updateCurrentUrl: function(component) {
        var currentIndex = component.get("v.currentIndex");
        var fileUrls = component.get("v.fileUrls");
        if (fileUrls && fileUrls.length > 0 && currentIndex < fileUrls.length) {
            component.set("v.currentUrl", fileUrls[currentIndex]);
        }
    },
    loadMergedIframe: function(component) {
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
            console.error("Invalid URL:", url);
            return null;
        }
    }).filter(f => f && f.versionId);

    if (!files.length) {
        console.warn("No valid files.");
        return;
    }

    const filesJson = encodeURIComponent(JSON.stringify(files));
    const vfUrl = "/apex/MergedPrintPage?files=" + filesJson;
    component.set("v.mergedFrameUrl", vfUrl);
}


})