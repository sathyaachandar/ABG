({
    updatePaginatedFiles: function(component) {
        var allFiles = component.get("v.files") || [];
        var pageSize = component.get("v.pageSize");
        var page = component.get("v.currentPage");

        var start = (page - 1) * pageSize;
        var end = start + pageSize;

        var paginated = allFiles.slice(start, end);
        component.set("v.paginatedFiles", paginated);
    }
})