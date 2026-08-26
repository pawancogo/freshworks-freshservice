const MODULE_CONFIG = {
	module: 'workspace',
	moduleCapitalized: 'Workspace',
	modulePlural: 'workspaces',
	modulePluralCapitalized: 'Workspaces',
	useTranslationForDefaultView: true,
	viewRoute: 'clients.view.show',
	queryHashKey: 'clientsListQueryHash',
	selectedViewIdKey: 'clientsListSelectedView',
	viewIdKey: 'view',
	apiViewIdKey: 'filter',
	defaultView: 'all',
	allEntityView: 'all',
	queryParams: ['per_page', 'page', 'order_by', 'order_type', 'query_hash', 'default_query'],
	linkParams: { per_page: undefined, page: undefined, order_by: undefined, order_type: undefined, query_hash: undefined, default_query: undefined },
	moduleTableHeader: 'workspace-table-header',
	tableHeadersKey: 'clientsListTableHeaders',
	pageParamsPrefKey: 'clientsListPageParams',
	viewQueryFormKey: 'clientsListViewQueryFormExpanded',
	tableColumnWidthsKey: 'clientsListTableColumnWidths',
	// Model names
	moduleViewModel: 'workspace-filter',
	restrictedFilterViews: [],
	filterUnSupportedViews: [],
	workspaceNotApplicable: true,
	managePrivilege: ['manage_workspaces', 'create_workspaces']
};

export { MODULE_CONFIG };
