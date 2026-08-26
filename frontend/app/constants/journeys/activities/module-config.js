const MODULE_CONFIG = {
	module: 'journey-request-activity',
	modulePlural: 'journey-request-activities',
	modulePluralCapitalized: 'Journey-request-activities',
	modulePath: '/journeys/activities',
	viewIdKey: 'view',
	defaultView: 'all_activities',

	// models
	moduleViewModel: 'journey-request-activity-filter',

	// routes
	moduleRoutePrefix: 'journeys.activities',
	viewRoute: 'journeys.activities.view.show',
	viewIndexRoute: 'journeys.activities.view.index',

	// key used to store data in localStorage
	queryHashKey: 'journeyActivityListQueryHash',
	advancedQueryHashKey: 'journeyActivityListAdvancedQueryHash',
	selectedViewIdKey: 'journeyActivityListSelectedView',
	pageParamsPrefKey: 'journeyActivityListPageParams',

	queryParams: ['per_page', 'page', 'order_by', 'order_type', 'query_hash', 'default_query'],

};

export { MODULE_CONFIG };
