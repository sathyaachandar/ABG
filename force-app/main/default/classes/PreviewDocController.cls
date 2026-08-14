/**
* ------------------------------------------------------------------------
* Class Name     : PreviewDocController
* Author         : Gokul Mari
* Created Date   : June 12, 2025
* Jira : ABGLLC-828
* Description    : 
*    This Apex controller is used by the Visualforce page to preview 
*    Salesforce Files (PDF, DOCX, PNG, JPG, etc.) in a print-friendly format.
*    For PDFs and DOCX files, it dynamically constructs image URLs per page.
*    For image files, it renders the original image directly.
* ------------------------------------------------------------------------
*/
public class PreviewDocController {
    public String versionId { get; set; }
    public String contentId { get; set; }
    public String extension { get; set; }
    
    public PreviewDocController() {
        versionId = ApexPages.currentPage().getParameters().get('versionId');
        contentId = ApexPages.currentPage().getParameters().get('contentId');
        extension = ApexPages.currentPage().getParameters().get('ext')?.toLowerCase();
    }
    public String getBase64Image() {
    ContentVersion cv = [SELECT VersionData FROM ContentVersion WHERE Id = :versionId LIMIT 1];
    return EncodingUtil.base64Encode(cv.VersionData);
	}
    
    public String getBaseUrl() {
        if (extension == 'pdf' || extension == 'docx') {
            return '/sfc/servlet.shepherd/version/renditionDownload?rendition=JPGZ'
                + '&versionId=' + versionId
                + '&operationContext=CHATTER'
                + '&contentId=' + contentId
                + '&page=';
        } else {
            // For PNG/JPG etc. — no page param needed
            return '/sfc/servlet.shepherd/version/renditionDownload?rendition=ORIGINAL_JPG_PNG_PDF'
                + '&versionId=' + versionId;
        }
    }
    public List<String> getImageUrls() {
    List<String> urls = new List<String>();
    
    String host = ApexPages.currentPage().getHeaders().get('Host'); // e.g., "americanbathgroupllc--abgfull.sandbox.my.salesforce.com"
    String protocol = 'https://'; // or 'http://' based on your org
    String base = protocol + host;

    if (getisDoc()) {
        Integer pageCount = 10; // or dynamic if you can calculate it
        for (Integer i = 0; i < pageCount; i++) {
            urls.add(base + getBaseUrl() + i);
        }
    } else {
        urls.add(base + getBaseUrl());
    }

    return urls;
}


    
    public Boolean getIsDoc() {
    	Set<String> docExtensions = new Set<String>{'pdf', 'doc', 'docx', 'rtf', 'odt', 'ppt', 'pptx'};
    	return docExtensions.contains(extension != null ? extension.toLowerCase() : '');
	}

    public String getLightningOrigin() {
        String origin = URL.getOrgDomainUrl().toExternalForm(); // e.g., https://yourdomain.my.salesforce.com
        return origin.replace('.my.salesforce.com', '.lightning.force.com');
    }
}