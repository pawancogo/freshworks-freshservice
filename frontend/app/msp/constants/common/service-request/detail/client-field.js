const DEBOUNCE_MS = 300;

const WORKSPACE_SEARCH_CONFIG = {
	getLink: (itemId, hasGlobalWorkspace, searchTerm) => {
		const applicableWorkspaceUrl = `catalog/service-items/${itemId}/applicable-workspaces`;
		const params = new URLSearchParams({
			active: true
		});
		if(searchTerm) {
			params.append('q', encodeURIComponent(searchTerm));
		}
		if(hasGlobalWorkspace) {
			params.append('all_workspaces', true);
		}
		return `${applicableWorkspaceUrl}?${params.toString()}`;
	},
	targetPath: 'applicable_workspace_ids'
};

export {
	DEBOUNCE_MS,
	WORKSPACE_SEARCH_CONFIG
};