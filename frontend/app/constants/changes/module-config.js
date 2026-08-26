import { COMMON_FIELD_TYPES_MAP } from 'freshservice/constants/tcpr/details/common';

const MODULE_CONFIG = {
	module: 'change',
	moduleCapitalized: 'Change',
	modulePlural: 'changes',
	modulePluralCapitalized: 'Changes',
	
	viewIdKey: 'view',
	apiViewIdKey: 'filter',

	defaultView: 'my_open',
	allEntityView: 'all',
	newAndMyOpenEntityView: 'my_open',

	// Model names
	moduleViewModel: 'change-filter',
	moduleTableHeader: 'change-table-header',

	viewRoute: 'changes.view.show',
	viewIndexRoute: 'changes.view.index',
	newEntityEmberRoute: 'changes.new',

	// key used to store data in localStorage
	queryHashKey: 'changesListQueryHash',
	advancedQueryHashKey: "changesListAdvancedQueryHash",
	selectedViewIdKey: 'changesListSelectedView',
	viewQueryFormKey: 'changesListViewQueryFormExpanded',
	adjacentItemsKey: 'changesAdjacentItems',

	pageParamsPrefKey: 'changesListPageParams',
	tableColumnWidthsKey: 'changesListTableColumnWidths',
	tableHeadersKey: 'changesListTableHeaders',

	legacyShowPageUrl: `/itil/changes/%@`,
	legacyNewPageUrl: `/itil/changes/new`,

	filterUnSupportedViews: ['deleted'],
	restrictedFilterViews: [],
	workspacePrivilege: 'view_changes',

	emptyStateImageUrl: '/a/assets/images/empty-states/empty-changes.svg',

	newEntityEmberFeature: 'ember_change',
	newEntityTranslationKey: 'fs.changes.new_change',

	API: {
		singleMoveWs: 'changes/:id/move_workspace',
		moveWorkspace: 'changes/move-workspace',
		exportFieldsURL: 'changes/export',
		associationFields: 'change-association-fields'
	},

	columnCustomizer: {
		// skipHeaders removes the headers from being shown in UI, the removed headers will be mapped
		// to the sorted position of the value assigned to the key
		// ex => position of display_id will be same as ticket_subject when saving the columns
		skipHeaders: { display_id: 'ticket_subject' }
	},

	queryParams: ['per_page', 'page', 'order_by', 'order_type', 'query_hash', 'advanced_query_hash', 'default_query', 'meeting_id'],
	detailsQueryParams: ['current_tab', 'editor', 'source_page', 'meeting_id', 'topic'],
	maintenanceWindowHintComponent: 'ui-components/common-module/maintenance-window-helptext',
	changePrefix: 'CHN-',
	PRINT_CHANGE_URL: `a/changes/%@/print`,

	//Links below table empty state
	linkParams: { per_page: undefined, page: undefined, order_by: undefined, order_type: undefined, query_hash: undefined, advanced_query_hash: undefined, default_query: undefined },
	allowRenderLikeSIC: false,
	hasDataKey: 'hasAllChangesData',
	managePrivilege: ['manage_changes', 'create_changes']
}

const CHANGE_FIELDS_MAP = {
	...COMMON_FIELD_TYPES_MAP,
	default_due_by: 'date-time-field',
	default_change_type: 'power-select-field',
	default_risk: 'power-select-field',
};

const DEFAULT_LABEL_FOR_READABLE_FIELDS = {
	'planned_start_date': 'fs.common.planned_start_date',
	'planned_end_date': 'fs.common.planned_end_date',
	'change_window': 'fs.common.maintenance_window'
}

const PLANNING_FIELD_TYPES = ['default_change_reason', 'default_change_impact', 'default_change_plan', 'default_backout_plan', 'planning_field'];

const EMPTY_STATE_CONFIG = {
	module: 'change',
	module_key: 'change',
	title: 'fs.changes.empty_state.title',
	desc: 'fs.changes.empty_state.desc',
	img: '/a/assets/images/module-changes/empty-state.svg',
	cta: {
		type: 'button',
		url: 'changes.new',
		text: 'fs.changes.empty_state.cta',
		isEmberRoute: true
	},
};

export { 
	MODULE_CONFIG,
	CHANGE_FIELDS_MAP,
	DEFAULT_LABEL_FOR_READABLE_FIELDS,
	PLANNING_FIELD_TYPES,
	EMPTY_STATE_CONFIG
};
