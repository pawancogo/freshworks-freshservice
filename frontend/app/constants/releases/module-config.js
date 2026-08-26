import { COMMON_FIELD_TYPES_MAP } from 'freshservice/constants/tcpr/details/common';

const MODULE_CONFIG = {
	module: 'release',
	moduleCapitalized: 'Release',
	modulePlural: 'releases',
	modulePluralCapitalized: 'Releases',
	viewIdKey: 'view',
	apiViewIdKey: 'filter',

	defaultView: 'my_open',
	allEntityView: 'all',
	newAndMyOpenEntityView: 'my_open',

	// Model names
	moduleViewModel: 'release-filter',
	moduleTableHeader: 'release-table-header',

	viewRoute: 'releases.view.show',
	viewIndexRoute: 'releases.view.index',
	newEntityEmberRoute: 'releases.new',

	// key used to store data in localStorage
	queryHashKey: 'releasesListQueryHash',
	selectedViewIdKey: 'releasesListSelectedView',
	viewQueryFormKey: 'releasesListViewQueryFormExpanded',
	adjacentItemsKey: 'releasesAdjacentItems',

	pageParamsPrefKey: 'releasesListPageParams',
	tableColumnWidthsKey: 'releasesListTableColumnWidths',
	tableHeadersKey: 'releasesListTableHeaders',

	legacyShowPageUrl: `/itil/releases/%@`,
	legacyNewPageUrl: `/itil/releases/new`,

	filterUnSupportedViews: ['deleted'],
	restrictedFilterViews: [],
	workspacePrivilege: 'view_releases',

	emptyStateImageUrl: '/a/assets/images/empty-states/empty-releases.svg',

	newEntityEmberFeature: 'ember_release',
	newEntityTranslationKey: 'fs.releases.new_release',

	API: {
		singleMoveWs: 'releases/:id/move_workspace',
		moveWorkspace: 'releases/move-workspace',
		exportFieldsURL: 'releases/export',
	},

	columnCustomizer: {
		// skipHeaders removes the headers from being shown in UI, the removed headers will be mapped
		// to the sorted position of the value assigned to the key
		// ex => position of display_id will be same as ticket_subject when saving the columns
		skipHeaders: { display_id: 'ticket_subject' }
	},

	queryParams: ['per_page', 'page', 'order_by', 'order_type', 'query_hash', 'default_query'],
	detailsQueryParams: ['current_tab', 'editor', 'source_page'],

	//Links below table empty state
	linkParams: { per_page: undefined, page: undefined, order_by: undefined, order_type: undefined, query_hash: undefined, default_query: undefined },
	allowRenderLikeSIC: false,
	hasDataKey: 'hasAllReleasesData',
	managePrivilege: ['manage_releases', 'create_releases']
};

const RELEASE_FIELDS_MAP = { ...COMMON_FIELD_TYPES_MAP };

const DEFAULT_LABEL_FOR_READABLE_FIELDS = {
	'planned_start_date': 'fs.common.planned_start_date',
	'planned_end_date': 'fs.common.planned_end_date',
}

const PLANNING_FIELD_TYPES = ['default_build_plan', 'default_test_plan'];

const EMPTY_STATE_CONFIG = {
	module: 'release',
	module_key: 'release',
	title: 'fs.releases.empty_state.title',
	desc: 'fs.releases.empty_state.desc',
	img: '/a/assets/images/module-releases/empty-state.svg',
	cta: {
		type: 'button',
		url: 'releases.new',
		text: 'fs.releases.empty_state.cta',
		isEmberRoute: true
	},
};

export {
	MODULE_CONFIG,
	RELEASE_FIELDS_MAP,
	DEFAULT_LABEL_FOR_READABLE_FIELDS,
	PLANNING_FIELD_TYPES,
	EMPTY_STATE_CONFIG
};
