const MODULE_CONFIG = {
	module: 'journey-request',
	modulePlural: 'journey-requests',
	modulePluralCapitalized: 'Journey-requests',
	modulePath: '/journeys/requests',

	viewIdKey: 'view',
	apiViewIdKey: 'filter',

	defaultView: 'my_in_progress',
	allEntityView: 'all',
	hideSearchField: false,

	// models
	moduleViewModel: 'journey-request-filter',
	moduleTableHeader: 'journey-request-table-header',

	// routes
	moduleRoutePrefix: 'journeys.requests',
	viewRoute: 'journeys.requests.view.show',
	viewIndexRoute: 'journeys.requests.view.index',
	showRoute: 'journeys.requests.show',

	// key used to store data in localStorage
	queryHashKey: 'journeyRequestsListQueryHash',
	advancedQueryHashKey: "journeyRequestsListAdvancedQueryHash",
	selectedViewIdKey: 'journeyRequestsListSelectedView',
	viewQueryFormKey: 'journeyRequestsListViewQueryFormExpanded',

	pageParamsPrefKey: 'journeyRequestsListPageParams',
	tableColumnWidthsKey: 'journeyRequestsListTableColumnWidths',
	agentKey: 'ownerId',
	additionalDateRangeFields: ['end_date'],

	filterUnSupportedViews: [],
	restrictedFilterViews: [],
	workspaceNotApplicable: true,
	restrictExport: true,

	// This is used in column customizer. Journey requests table does not have any skip headers.
	columnCustomizer: {
		skipHeaders: { }
	},

	API: {
		singleMoveWs: 'journeys/requests/:id/move_workspace'
	},

	microserviceModule: 'journey',

	queryParams: ['per_page', 'page', 'order_by', 'order_type', 'query_hash', 'default_query'],
	linkParams: { per_page: undefined, page: undefined, order_by: undefined, order_type: undefined, query_hash: undefined, default_query: undefined },
	emptyStateImageUrl: '/a/assets/images/empty-states/no-journey-requests.svg',
	newEntityTranslationKey: 'fs.journeys.journey_requests.new_request',
	legacyNewPageUrl: '/support/journeys',
	legacyNewPageNoPjax: true,
	
	tableViewPreferenceURL: 'employee_journeys/requests/set_view_preference',
	tableHeadersPreferenceSaveURL: 'employee_journeys/requests/headers'

};

export { MODULE_CONFIG };
