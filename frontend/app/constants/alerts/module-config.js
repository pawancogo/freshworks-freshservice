
const MODULE_CONFIG = {
	module: 'alert',
	moduleCapitalized: 'Alert',
	modulePlural: 'alerts',
	modulePluralCapitalized: 'Alerts',
	useTranslationForDefaultView: true,
	useTranslationForHeaders: true,
	headersTranslationSuffix: 'fs.ams.list.',

	viewIdKey: 'view',
	apiViewIdKey: 'filter',

	defaultView: 'all_alerts',
	allEntityView: 'all_alerts',
	newAndMyOpenEntityView: 'unresolved',

	// Model names
	moduleViewModel: 'alert-filter',
	moduleTableHeader: 'alert-table-header',
	tableHeadersPreferenceSaveURL: 'ams/alert-filters/headers',
	tableViewPreferenceURL: 'alert-management/alert-filters/set_view_preference',

	viewRoute: 'alerts.view.show',
	viewIndexRoute: 'alerts.view.index',
	newEntityEmberRoute: 'alerts.new',

	// key used to store data in localStorage
	queryHashKey: 'alertsListQueryHash',
	selectedViewIdKey: 'alertsListSelectedView',
	viewQueryFormKey: 'alertsListViewQueryFormExpanded',

	pageParamsPrefKey: 'alertsListPageParams',
	tableColumnWidthsKey: 'alertsListTableColumnWidths',
	tableHeadersKey: 'alertsListTableHeadersV2',
	shouldHandleHeadersIsSortable:	true,

	filterUnSupportedViews: [],
	restrictedFilterViews: ['archived'],
	workspacePrivilege: 'view_alerts',
	workspaceNotApplicable: false,

	emptyStateImageUrl: '/a/assets/images/empty-states/empty-alerts.svg',

	readOnlyViews: ['archived'],

	columnCustomizer: {
		// skipHeaders removes the headers from being shown in UI, the removed headers will be mapped
		// to the sorted position of the value assigned to the key
		// ex => position of display_id will be same as ticket_subject when saving the columns
		skipHeaders: { display_id: 'subject' }
	},

	queryParams: ['per_page', 'page', 'order_by', 'order_type', 'query_hash', 'default_query'],
	detailsQueryParams: ['current_tab'],
	additionalDateRangeFields: ['occurrence_time', 'updated_at'],

	//Links below table empty state
	linkParams: { per_page: undefined, page: undefined, order_by: undefined, order_type: undefined, query_hash: undefined, default_query: undefined }
}

export { MODULE_CONFIG };
