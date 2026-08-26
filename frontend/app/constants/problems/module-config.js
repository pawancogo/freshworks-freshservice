import { COMMON_FIELD_TYPES_MAP } from 'freshservice/constants/tcpr/details/common';

const MODULE_CONFIG = {
	module: 'problem',
	moduleCapitalized: 'Problem',
	modulePlural: 'problems',
	modulePluralCapitalized: 'Problems',

	viewIdKey: 'view',
	apiViewIdKey: 'filter',

	defaultView: 'my_open',
	allEntityView: 'all',
	newAndMyOpenEntityView: 'my_open',

	// Model names
	moduleViewModel: 'problem-filter',
	moduleTableHeader: 'problem-table-header',

	// TODO: This should ideally be a list of all routes, along with proper names.
	// The below name is incorrect, it should have been `viewShowRoute: 'problems.view.show'`.
	// Because the value `viewRoute` is currently used in many places, not refactoring it now.
	viewRoute: 'problems.view.show',

	viewIndexRoute: 'problems.view.index',
	newEntityEmberRoute: 'problems.new',

	// key used to store data in localStorage
	queryHashKey: 'problemsListQueryHash',
	selectedViewIdKey: 'problemsListSelectedView',
	viewQueryFormKey: 'problemsListViewQueryFormExpanded',
	adjacentItemsKey: 'problemsAdjacentItems',

	pageParamsPrefKey: 'problemsListPageParams',
	tableColumnWidthsKey: 'problemsListTableColumnWidths',
	tableHeadersKey: 'problemsListTableHeaders',

	legacyShowPageUrl: `/itil/problems/%@`,
	legacyNewPageUrl: `/itil/problems/new`,

	filterUnSupportedViews: ['deleted'],
	restrictedFilterViews: [],
	workspacePrivilege: 'view_problems',
	showPageUrl: `/helpdesk/problems/%@`,

	emptyStateImageUrl: '/a/assets/images/empty-states/empty-problems.svg',

	newEntityEmberFeature: 'ember_problem',
	newEntityTranslationKey: 'fs.problems.new_problem',

	API: {
		singleMoveWs: 'problems/:id/move_workspace',
		moveWorkspace: 'problems/move-workspace',
		exportFieldsURL: 'problems/export'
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
	hasDataKey: 'hasProblemsData',
	managePrivilege: ['manage_problems', 'create_problems']
};

const PROBLEM_FIELDS_MAP = {
	...COMMON_FIELD_TYPES_MAP,
	default_due_by: 'date-time-field'
};

const EMPTY_STATE_CONFIG = {
	module: 'problem',
	module_key: 'problem',
	title: 'fs.problems.empty_state.title',
	desc: 'fs.problems.empty_state.desc',
	img: '/a/assets/images/module-problems/empty-state.svg',
	cta: {
		type: 'button',
		url: 'problems.new',
		text: 'fs.problems.empty_state.cta',
		isEmberRoute: true
	}
};

export { MODULE_CONFIG, PROBLEM_FIELDS_MAP, EMPTY_STATE_CONFIG };
