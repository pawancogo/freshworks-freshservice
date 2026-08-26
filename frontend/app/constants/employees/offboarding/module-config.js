const MODULE_CONFIG = {
	module: 'offboarding-request',
	moduleCapitalized: 'Offboarding-request',
	modulePlural: 'offboarding-requests',
	modulePluralCapitalized: 'Offboarding-requests',
	
	viewIdKey: 'view',
	apiViewIdKey: 'filter',

	defaultView: 'my_open',
	allEntityView: 'all',

	tableClass: 'employee-journeys-listview',
	
	// models
	moduleViewModel: 'offboarding-request-filter',
	moduleTableHeader: 'offboarding-request-table-header',

	// routes
	moduleRoutePrefix: 'employees.offboarding',
	viewRoute: 'employees.offboarding.view.show',
	viewIndexRoute: 'employees.offboarding.view.index',

	// key used to store data in localStorage
	queryHashKey: 'offboardingListQueryHash',
	selectedViewIdKey: 'offboardingListSelectedView',
	viewQueryFormKey: 'offboardingListViewQueryFormExpanded',

	pageParamsPrefKey: 'offboardingListPageParams',
	tableColumnWidthsKey: 'offboardingListTableColumnWidths',

	filterUnSupportedViews: [],
	restrictedFilterViews: [],
	workspaceNotApplicable: true,
	restrictBulkActions: true,
	restrictExport: true,

	columnCustomizer: {
		skipHeaders: { display_id: 'subject' }
	},

	queryParams: ['per_page', 'page', 'order_by', 'order_type', 'query_hash', 'default_query'],
	linkParams: { per_page: undefined, page: undefined, order_by: undefined, order_type: undefined, query_hash: undefined, default_query: undefined },
	emptyStateImageUrl: '/a/assets/images/empty-states/empty-tickets.svg',

	newEntityTranslationKey: 'fs.offboarding-requests.new',
	legacyNewPageUrl: '/support/employee_offboarding/new',
	legacyNewPageNoPjax: true,
	showPageUrl: '/support/employee_offboarding/%@',
	showPageNoPjax: true
};

export { MODULE_CONFIG };
