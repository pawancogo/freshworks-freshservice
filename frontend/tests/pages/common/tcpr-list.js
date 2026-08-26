import {
	clickable,
	collection,
	create,
	hasClass,
	isVisible,
	visitable,
	attribute,
	value,
	text,
	count,
	isPresent,
	is
} from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';

const selectors = {
	// Filter
	filterFields: {
		agentMultiDD: '.form-field[data-test-field-name="agent_id"] .ember-basic-dropdown ul.ember-power-select-multiple-options',
		agentCheckbox: '.form-field[data-test-field-name="agent_id"] input[type=checkbox]:checked',
		createdDate: '.form-field[data-test-field-name="created_at"] .ember-basic-dropdown .ember-power-select-selected-item',
		requesterMultiDD: '.form-field[data-test-field-name="requester_id"] .ember-basic-dropdown ul.ember-power-select-multiple-options',
		statusMultiDD: '.form-field[data-test-field-name="status"] .ember-basic-dropdown ul.ember-power-select-multiple-options',
		statusCBOpenChoice: '.form-field[data-test-field-name="status"] input[type=checkbox][labeltext="Open"]',
		priorityCBUrgentChoice: '.form-field[data-test-field-name="priority"] input[type=checkbox][labeltext="Urgent"]',
		impactCBHighChoice: '.form-field[data-test-field-name="impact"] input[type=checkbox][labeltext="High"]',
		priorityCBField: '.form-field[data-test-field-name="priority"] input[type=checkbox]:checked',
		riskCBMediumChoice: '.form-field[data-test-field-name="risk"] input[type=checkbox][labeltext="Medium"]',
		changeTypeCBStandardChoice: '.form-field[data-test-field-name="change_type"] input[type=checkbox][labeltext="Standard"]',
	},
	applyFilterBtn: '.page-layout-content .page-sidebar .module-view-query-form-footer .module-view-query-form-submit',
	filterReset: '#view-query-form-reset',
	filterToggle: '#view-query-form-trigger',
	filterPane: '.page-layout-content .page-sidebar',
	trashBanner: '.spam-trash-flash',
	burgerMenuTrigger: '#header-page-title-container button.module-view-list-trigger',
	allViewLink: '#header-page-title-container .menu-list-container li[data-test-allview-id="all"] a',
	changeTaskViewLink: '#header-page-title-container .menu-list-container li[data-test-allview-id="my_change_tasks"] a',

	// Table
	table: '#ember-table-component table',
	tableEmptyStateMsg: '.ember-table-wrapper #default-state-container .empty-state-msg',
	tableRows: '#ember-table-component table tbody tr',
	tableHeaderColumns: '#ember-table-component table th',
	sortDropdown: '.ember-table-wrapper .table-options .table-sort-default-dropdown .dropdown-trigger-btn',
	sortSearch: '[data-test-id="table-sort-default-dropdown"] .sort-search-input',
	sortDropdownSelected: '.table-sort-dropdown-title b',

	tableContainer: {
		maintenanceWindowHeaderSort: '.cell_default_change_window_header [data-test-id="sort-indicator"]',
		requesterLocationHeaderSort: '.cell_default_requester_location_header [data-test-id="sort-indicator"]',
		maintenanceWindowCell: '.cell_default_change_window_item .tooltip-wrapper',
		requesterLocationCell: '.cell_default_requester_location_item .tooltip-wrapper'
	}
};

export default create({
	// Right View Query/Filter form
	clickApplyFilterBtn: clickable(selectors.applyFilterBtn),
	clickStatusCBOpenChoice: clickable(selectors.filterFields.statusCBOpenChoice),
	clickPriorityCBUrgentChoice: clickable(selectors.filterFields.priorityCBUrgentChoice),
	clickImpactCBHighChoice: clickable(selectors.filterFields.impactCBHighChoice),
	isFilterRestBtnVisible: isVisible(selectors.filterReset),
	isApplyFilterBtnDisabled: hasClass('disabled', selectors.applyFilterBtn),
	filterToggleExists: isVisible(selectors.filterToggle),
	filterPaneExists: isVisible(selectors.filterPane),
	clickFilterToggle: clickable(selectors.filterToggle),
	clickRiskCBMediumChoice: clickable(selectors.filterFields.riskCBMediumChoice),
	clickChangeTypeCBStandardChoice: clickable(selectors.filterFields.changeTypeCBStandardChoice),

	//Trash Banner
	trashBanner: isVisible(selectors.trashBanner),
	burgerMenuTrigger: clickable(selectors.burgerMenuTrigger),
	allViewLink: clickable(selectors.allViewLink),
	changeTaskViewLink: clickable(selectors.changeTaskViewLink),

	//view action buttons
	deleteView: clickable('.view-action-delete-modal [data-test-id="modal-submit"]'),
	updateView: clickable('#view-action-save'),
	saveAsNewView: clickable('#view-action-save-as'),
	isSaveAsNewViewBtnPresent: isPresent('#view-action-save-as'),
	viewSaveAsFormSubmitBtn: clickable('#create-module-view-form-footer button[type="submit"]'),

	visitPage: visitable('/problems'),
	visitPageWithFilter: visitable('/problems/view/:view_id'),
	visitPageWithUnassignedFilterAndDefaultQuery0: visitable('/problems/view/unassigned?default_query=0'),
	visitPageWithAllFilterAndDefaultQuery1: visitable('/problems/view/all?default_query=1&query_hash=%5B%7B"value"%3A"4"%2C"condition"%3A"priority"%2C"type"%3A"default"%2C"operator"%3A"is"%7D%5D'),

	urls: {
		myOpen: '/problems/view/my_open',
		all: '/problems/view/all',
		deleted: '/problems/view/deleted',
		unassigned: '/problems/view/unassigned'
	},

	filterFieldsValue: {
		'_agent_id': collection(selectors.filterFields.agentCheckbox, { text: attribute('labeltext', this) }),
		'agent_id': getter(function () { return this._agent_id.mapBy('text') }),
		'created_at': text(selectors.filterFields.createdDate),
		'priority': value(selectors.filterFields.priorityCBField),
		'_requester_id': collection(selectors.filterFields.requesterMultiDD + '> li', { text: text(this) }),
		'requester_id': getter(function () { return this._requester_id.mapBy('text') }),
		'_status': collection(selectors.filterFields.statusMultiDD + '> li', { text: text(this) }),
		'status': getter(function () { return this._status.mapBy('text') }),
	},

	workspaceSelectionShown: isVisible('[data-test-field-name="workspace_id"]'),
	selectedWorkspace: text('[data-test-field-name="workspace_id"] .ember-power-select-selected-item .ws-name'),
	workspaceDropdown: clickable('[data-test-field-name="workspace_id"] .ember-basic-dropdown-trigger'),
	workspaceOptions: collection('[data-test-field-name="workspace_id"] .ember-power-select-option .ws-name'),

	table : {
		tableExists: isVisible(selectors.table),
		emptyStateExists: isVisible(selectors.tableEmptyStateMsg),
		numTableRows: count(selectors.tableRows),
		numTableHeaderColumn: count(selectors.tableHeaderColumns),
		paginationButtons: collection('.pagination-nav ul button', { select: clickable(this) }),
		clickSortDropdown: clickable(selectors.sortDropdown),
		sortDropdownHasSearchBox: isVisible(selectors.sortSearch),
		sortDropdownSelected: text(selectors.sortDropdownSelected),
	},
	openExportModal: clickable('[data-test-id="export-fields-btn"]'),
	entityRow: collection('.checkbox-cell input', { select: clickable(this) }),
	selectAll: clickable('.select-all-btn input'),
	bulkActions: {
		disabledMoveEntity: (module) => is(':disabled', `[data-test-id="move-${module}-workspace-btn"]`),
		deleteEntity: clickable('[data-test-id="delete-btn"]'),
		deleteConfirmModalExist: isVisible('[data-test-id="module-delete-confirm-modal"]'),
		submitConfirmation: clickable('[data-test-id="modal-submit"]'),
		openAssignTo: clickable('.agent-group-wrapper .ember-basic-dropdown-trigger'),
		groupsTab: collection('#group-tab-id button', {
			selectGroup: clickable(this),
			groupName: text('.ellipsis')
		}),
		agentsTab: collection('.nested-agent-group-content button', {
			selectAgent: clickable(this),
			agentName: text('.ellipsis')
		}),
		pickEntity: clickable('[data-test-id="pick-up"]'),
		unwatchEntity: clickable('[data-test-id="unwatch-entity"]'),
		deleteForever: clickable('[data-test-id="delete-forever-btn"]')
	},
	viewTable: {
		isMaintenanceWindowHeaderSortable: isVisible(selectors.tableContainer.maintenanceWindowHeaderSort),
		isRequesterLocationHeaderSortable: isVisible(selectors.tableContainer.requesterLocationHeaderSort),
		maintenanceWindowCellContent: collection(selectors.tableContainer.maintenanceWindowCell),
		requesterLocationCellContent: collection(selectors.tableContainer.requesterLocationCell)
	}
});
