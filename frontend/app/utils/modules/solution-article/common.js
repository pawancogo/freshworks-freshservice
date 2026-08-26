function getFilteredPortalOptions({ folderModel, workspaceListItems, store, applyFolderFilters = false }) {
    let workspaceId = null;
    let filteredPortalOptions = [];
    if (folderModel.categoryId) {
        let category = store.peekRecord('category', folderModel.categoryId)
        workspaceId = category.workspaceId;
    }
    if (!workspaceId) {
        return [];
    }
    let workspace = workspaceListItems.find(workspace => workspace.id === workspaceId);
    filteredPortalOptions = workspace?.supportPortals.map(portal => ({
        id: Number(portal.id),
        label: portal.name,
        logo: portal.logo
    })) || [];
    if (applyFolderFilters) {
        filteredPortalOptions = filteredPortalOptions.filter(portal => folderModel.portalIds.includes((Number(portal.id))));
    }
    return filteredPortalOptions;
}

export { getFilteredPortalOptions };