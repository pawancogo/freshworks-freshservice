const MODULE_CONFIG = {
	module: 'onboarding-request',
	moduleCapitalized: 'Onboarding-request',
	modulePlural: 'onboarding-requests',
	modulePluralCapitalized: 'Onboarding-requests',

	viewIdKey: 'view',
	apiViewIdKey: 'filter',

  defaultView: 'my_open',
	allEntityView: 'all',

	tableClass: 'employee-journeys-listview',
	
	// models
	moduleViewModel: 'onboarding-request-filter',
	moduleTableHeader: 'onboarding-request-table-header',

	// routes
	moduleRoutePrefix: 'employees.onboarding',
	viewRoute: 'employees.onboarding.view.show',
	viewIndexRoute: 'employees.onboarding.view.index',

	// key used to store data in localStorage
	queryHashKey: 'onboardingListQueryHash',
	selectedViewIdKey: 'onboardingListSelectedView',
	viewQueryFormKey: 'onboardingListViewQueryFormExpanded',

	pageParamsPrefKey: 'onboardingListPageParams',
	tableColumnWidthsKey: 'onboardingListTableColumnWidths',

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

	newEntityTranslationKey: 'fs.onboarding-requests.new',
	legacyNewPageUrl: '/support/employee_onboarding/new',
	legacyNewPageNoPjax: true,
	showPageUrl: '/support/employee_onboarding/%@',
	showPageNoPjax: true
};

export { MODULE_CONFIG };
