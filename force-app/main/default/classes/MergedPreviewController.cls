public class MergedPreviewController {
    public String filesJson { get; set; }
    
    public MergedPreviewController() {
        filesJson = ApexPages.currentPage().getParameters().get('files');
    }
}