import {
	attribute,
	clickable,
	collection,
	count,
	create,
	fillable,
	hasClass,
	isVisible,
	text,
	value,
	visitable,
	is
} from 'ember-cli-page-object';
import { getter } from 'ember-cli-page-object/macros';

const selectors = {
	// Table
	table: '#ember-table-component table',
	tableEmptyStateMsg: '.ember-table-wrapper #default-state-container .empty-state-msg',
	tableEmptyStateLink: '.ember-table-wrapper #default-state-container a',
	tableHeaderCols: '#ember-table-component table thead tr th',
	tableRows: '#ember-table-component table tbody tr',
	tableCheckboxCells: '#ember-table-component [data-test-id="checkbox-cell"]',
	skillHeader: '#ember-table-component .cell_default_skill_name_header',
	skillHeaderIcon: '#ember-table-component .cell_default_skill_name_header .ember-svg',
	skillHeaderLabel: '#ember-table-component .cell_default_skill_name_header .header-label',
	skillCells: '#ember-table-component .cell_default_skill_name_item',
	xlaScoreHeader: '#ember-table-component th.cell_default_xla_score_header[data-name="xla_score"]',
	xlaScoreHeaderLabel: '#ember-table-component th.cell_default_xla_score_header[data-name="xla_score"] .header-label',
	xlaScoreHeaderSortIndicator:
		'#ember-table-component th.cell_default_xla_score_header[data-name="xla_score"] [data-test-id="sort-indicator"]',
	xlaScoreCells: '#ember-table-component .cell_default_xla_score_item',
	xlaScoreSuccessBadges: '#ember-table-component .cell_default_xla_score_item .ember-badge-success',
	tableStatusDdCells: '#ember-table-component [data-test-id="status-dropdown"]',
	tableStatusReadOnlyTextCells: '#ember-table-component [data-test-id="status-readonly-text"]',
	tablePriorityDdCells: '#ember-table-component [data-test-id="status-dropdown"]',
	tablePriorityReadOnlyTextCells: '#ember-table-component [data-test-id="priority-readonly-text"]',
	tableAssignToDdCells: '#ember-table-component table tbody tr td [data-test-id="agent-group"] > .ember-basic-dropdown',
	tableAssignToReadOnlyTextCells: '#ember-table-component table tbody tr td [data-test-id="agent-group"].agent-group-non-trigger',
	tableCells: '#ember-table-component table tbody tr td',
	tableOptions: '.ember-table-wrapper .table-options',
	currentViewName: '#module-view-list-menu-trigger .view-selected',

	// Table options
	sortDropdown: '.ember-table-wrapper .table-options .table-sort-default-dropdown .dropdown-trigger-btn',
	sortOptions: '.ember-table-wrapper .table-options .table-sort-default-dropdown .ember-basic-dropdown-content .basic-dropdown-item',
	sortOption1: '.ember-table-wrapper .table-options .table-sort-default-dropdown .ember-basic-dropdown-content .basic-dropdown-item:first-child',
	sortDirOptionAsc: '.ember-table-wrapper .table-options [data-test-id="sort-direction-option-asc"]',
	paginateNext: '.ember-table-wrapper .table-options [data-test-id="pageNavNext"]',
	paginatePrev: '.ember-table-wrapper .table-options [data-test-id="pageNavPrev"]',
	paginateText: '[data-test-id="pagination-details"]',
	paginateBottomContainer: '[data-test-id="results-pagination"]',
	paginateBottomPrev: '.pagination-wrapper nav button.pagination__previous',
	paginateBottomNext: '.pagination-wrapper nav button.pagination__next',
	paginateBottomActivePage: '.pagination-wrapper nav button.pagination__link--active',
	spamTrashWarningBanner: '.ember-table-wrapper .ember-table-wrap.has-info-banner .spam-trash-flash',
	requestedByMeBanner: '.ember-table-wrapper .ember-table-wrap.has-info-banner .requester-banner',
	archivalBanner: '.ember-table-wrapper .ember-table-wrap.has-info-banner [data-test-id=archival-banner]',

	// Filter
	filterToggle: '#view-query-form-trigger',
	filterPane: '.page-layout-content .page-sidebar',
	filterRow: '.module-view-query-form .fieldset-wrapper>.form-field',
	filterFields: {
		statusMultiDD: '.form-field[data-test-field-name="status"] .ember-basic-dropdown ul.ember-power-select-multiple-options',
		responderMultiDD: '.form-field[data-test-field-name="responder_id"] .ember-basic-dropdown ul.ember-power-select-multiple-options',
		createdDate: '.form-field[data-test-field-name="created_at"] .ember-basic-dropdown .ember-power-select-selected-item',
		ticketTypeCB: '.form-field[data-test-field-name="ticket_type"] fieldset input[type=checkbox]:checked',
		requesterMultiDD: '.form-field[data-test-field-name="requester_id"] .ember-basic-dropdown ul.ember-power-select-multiple-options',
		priorityCBUrgentChoice: '.form-field[data-test-field-name="priority"] input[type=checkbox][labeltext="Urgent"]',
		impactCBHighChoice: '.form-field[data-test-field-name="impact"] input[type=checkbox][labeltext="High"]',
		urgencyCBMediumChoice: '.form-field[data-test-field-name="urgency"] input[type=checkbox][labeltext="Medium"]',
	},
	viewList: {
		trigger: '#header-page-title-container button.module-view-list-trigger',
		triggerDirty: '#header-page-title-container #module-view-list-menu-trigger .view-new.view-modified',
		triggerActionBtns: '#header-page-title-container .view-action-items ul.view-modified-action-items li',
		triggerActionBtnSaveAs: '#view-action-save-as',
		viewSaveAsFormSubmitBtn: '#create-module-view-form-footer button[type="submit"]',
		searchInput: '#header-page-title-container .menu-list-container #search-view-input',
		moveWorkspace: '[data-test-id="move-ticket-workspace"]',
		default: {
			newAndMyOpen: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="new_and_my_open"] a',
			allTickets: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="all_tickets"] a',
			incidents: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="incidents"] a',
			serviceRequests: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="service_requests"] a',
			unresolved: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="unresolved"] a',
			requestedByMe: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="requested_by_me"] a',
			monitoredBy: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="monitored_by"] a', // no filter page in this case
			spam: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="spam"] a', // no filter page in this case
			trash: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="deleted"] a', // no filter page in this case
			sharedWithMe: '#header-page-title-container .menu-list-container li.default-view[data-test-allview-id="ticket_shared_with_me"] a', // no filter page in this case
		},
		starred: {
			list: '#header-page-title-container .menu-list-container ul[data-test-id="view-starred-list"]',
			starAllTickets: '#header-page-title-container .menu-list-container ul.view-unstarred li[data-test-allview-id="all_tickets"] button.star-view',
			allTickets: '#header-page-title-container .menu-list-container li[data-test-starredview-id="all_tickets"]',
			unstarAllTickets: '#header-page-title-container .menu-list-container li[data-test-starredview-id="all_tickets"] button.starred-view',
		}
	},
	applyFilterBtn: '.page-layout-content .page-sidebar .module-view-query-form-footer .module-view-query-form-submit',
	filterReset: '#view-query-form-reset',
	exportTicketsBtn: '#export-fields-btn',
	exportFields: {
		requester_vip: '.form-field[data-test-field-name="requester_vip"]',
		requester_location: '.form-field[data-test-field-name="requester_location_name"]',
		requester_name: '.form-field[data-test-field-name="requester_name"]',
		requester_email: '.form-field[data-test-field-name="requester_info"]',
		client_status: '.form-field[data-test-field-name="workspace_state"]',
		created_by: '.form-field[data-test-field-name="created_by_name"]',
		skill: '.form-field[data-test-field-name="skill_name"]'
	}
};

export default create({
	navigatedToDetailsPage: isVisible('.ticket-shimmer-loader-container'),
	// Table
	tableExists: isVisible(selectors.table),
	emptyStateExists: isVisible(selectors.tableEmptyStateMsg),
	tableOptionsExists: isVisible(selectors.tableOptions),
	selectRowExists: isVisible(selectors.tableCheckboxCells),
	tableRows: collection(selectors.tableRows),
	assignTo: {
		scope: '.agent-group-wrapper',
		trigger: {
			scope: '.ember-basic-dropdown-trigger'
		},
		dropdown: {
			scope: '.ember-basic-dropdown-content'
		}
	},
	numTableRows: count(selectors.tableRows),
	tableHeaderCols: collection(selectors.tableHeaderCols, {
		frozen: hasClass('is-fixed-left'),
		isDragHandle: hasClass('draggable'),
	}),
	numTableCols: count(selectors.tableHeaderCols),
	numStatusDropdowns: count(selectors.tableStatusDdCells),
	numStatusReadOnlyTexts: count(selectors.tableStatusReadOnlyTextCells),
	numPriorityDropdowns: count(selectors.tablePriorityDdCells),
	numPriorityReadOnlyTexts: count(selectors.tablePriorityReadOnlyTextCells),
	numAssignToDropdowns: count(selectors.tableAssignToDdCells),
	numAssignToReadOnlyTexts: count(selectors.tableAssignToReadOnlyTextCells),
	skillHeaderExists: isVisible(selectors.skillHeader),
	skillHeaderIconExists: isVisible(selectors.skillHeaderIcon),
	skillHeaderText: text(selectors.skillHeaderLabel),
	numSkillCells: count(selectors.skillCells),
	xlaScoreHeaderExists: isVisible(selectors.xlaScoreHeader),
	xlaScoreHeaderLabelText: text(selectors.xlaScoreHeaderLabel),
	xlaScoreSort: clickable(selectors.xlaScoreHeaderSortIndicator),
	numXlaScoreCells: count(selectors.xlaScoreCells),
	numXlaScoreSuccessBadges: count(selectors.xlaScoreSuccessBadges),
	xlaScoreCells: collection(selectors.xlaScoreCells, {
		rowText: text(this),
	}),
	emptyState: {
		text: text(selectors.tableEmptyStateMsg),
		link: attribute('href', selectors.tableEmptyStateLink),
		linkText: text(selectors.tableEmptyStateLink),

		links: collection(selectors.tableEmptyStateLink, {
			url: attribute('href', this),
			linkText: text(this)
		})
	},

	// Table options
	clickSortDropdown: clickable(selectors.sortDropdown),
	_sortOptions: collection(selectors.sortOptions, { text: text(this), isActive: hasClass('active', this) }),
	sortOptions: getter(function(){
		return {
			default: this._sortOptions.map(o => o.text),
			defaultSelected: this._sortOptions.filter(o => o.isActive).map(o =>  o.text)
		}
	}),
	clickSortOption1: clickable(selectors.sortOption1),
	clickSortDirOptionAsc: clickable(selectors.sortDirOptionAsc),
	paginatePrevBtnDisabled: hasClass('disabled', selectors.paginatePrev),
	paginateNextBtnDisabled: hasClass('disabled', selectors.paginateNext),
	clickPaginatePrev: clickable(selectors.paginatePrev),
	clickPaginateNext: clickable(selectors.paginateNext),
	paginateText: text(selectors.paginateText),
	paginateBottomVisible: isVisible(selectors.paginateBottomContainer),
	archivalBannerVisible: isVisible(selectors.archivalBanner),
	paginateBottomPrevBtnDisabled: hasClass('pagination__link--disabled', selectors.paginateBottomPrev),
	paginateBottomNextBtnDisabled: hasClass('pagination__link--disabled', selectors.paginateBottomNext),
	paginateBottomActivePageNumber: text(selectors.paginateBottomActivePage),

	// Left View list
	currentViewName: text(selectors.currentViewName),
	viewList:{
		clickTrigger: clickable(selectors.viewList.trigger),
		isTriggerDirty: isVisible(selectors.triggerDirty),
		triggerActionBtns: collection(selectors.viewList.triggerActionBtns, { text: attribute('aria-label', 'button') }),
		clickTriggerActionBtnSaveAs: clickable(selectors.viewList.triggerActionBtnSaveAs),
		clickViewSaveAsFormSubmitBtn: clickable(selectors.viewList.viewSaveAsFormSubmitBtn),
		searchFor: fillable(selectors.viewList.searchInput),
		clickMoveWorkspace: clickable(selectors.viewList.moveWorkspace),
		isMoveVisible: isVisible(selectors.viewList.moveWorkspace),
		isMoveDisabled: is(':disabled', selectors.viewList.moveWorkspace),
		default: {
			clickNewAndMyOpen: clickable(selectors.viewList.default.newAndMyOpen),
			clickAllTickets: clickable(selectors.viewList.default.allTickets),
			clickIncidents: clickable(selectors.viewList.default.incidents),
			clickServiceRequests: clickable(selectors.viewList.default.serviceRequests),
			clickUnresolved: clickable(selectors.viewList.default.unresolved),
			clickRequestedByMe: clickable(selectors.viewList.default.requestedByMe),
			clickMonitoredBy: clickable(selectors.viewList.default.monitoredBy),
			clickSpam: clickable(selectors.viewList.default.spam),
			clickTrash: clickable(selectors.viewList.default.trash),
			clickSharedWithMe: clickable(selectors.viewList.default.sharedWithMe),
		},
		starred: {
			isListVisible: isVisible(selectors.viewList.starred.list),
			starAllTickets: clickable(selectors.viewList.starred.starAllTickets),
			isAllTicketsStarred: hasClass('starred', selectors.viewList.starred.allTickets),
			unstarAllTickets: clickable(selectors.viewList.starred.unstarAllTickets),
			isAllTicketsUnStarred: hasClass('starred', selectors.viewList.default.allTickets)
		}
	},

	// Right View Query/Filter form
	filterToggleExists: isVisible(selectors.filterToggle),
	filterPaneExists: isVisible(selectors.filterPane),
	clickFilterToggle: clickable(selectors.filterToggle),
	clickAdvancedFilterBtn: clickable('[data-test-id="button-advanced-filter"]'),
	allFilterRows: collection(selectors.filterRow),
	clickApplyFilterBtn: clickable(selectors.applyFilterBtn),
	clickPriorityCBUrgentChoice: clickable(selectors.filterFields.priorityCBUrgentChoice),
	clickImpactCBHighChoice: clickable(selectors.filterFields.impactCBHighChoice),
	clickUrgencyCBMediumChoice: clickable(selectors.filterFields.urgencyCBMediumChoice),
	isFilterRestBtnVisible: isVisible(selectors.filterReset),
	isApplyFilterBtnDisabled: hasClass('disabled', selectors.applyFilterBtn),

	visitPage: visitable('/tickets'),
	visitPageWithFilter: visitable('/tickets/view/:view_id'),
	visitPageWithOpenFilterAndDefaultQuery0: visitable('/tickets/view/open?default_query=0'),
	visitPageWithUnresolvedFilterAndDefaultQuery1: visitable('/tickets/view/unresolved?default_query=1&query_hash=%5B%7B"value"%3A"4"%2C"condition"%3A"priority"%2C"type"%3A"default"%2C"operator"%3A"is"%7D%5D'), // Unresolved + Urgent-priority tkts

	urls: {
		newAndMyOpen: '/tickets/view/new_and_my_open',
		allTickets: '/tickets/view/all_tickets',
		serviceRequests: '/tickets/view/service_requests',
		incidents: '/tickets/view/incidents',
		unresolved: '/tickets/view/unresolved',
		requestedByMe: '/tickets/view/requested_by_me',
		spam: '/tickets/view/spam',
		deleted: '/tickets/view/deleted',
		monitoredBy: '/tickets/view/monitored_by',
		ticketSharedWithMe: '/tickets/view/ticket_shared_with_me'
	},

	filterFieldsValue: {
		'_status': collection(selectors.filterFields.statusMultiDD + '> li', { text: text(this) }),
		'status': getter(function () { return this._status.mapBy('text'); }),
		'_responder_id': collection(selectors.filterFields.responderMultiDD + '> li', { text: text(this)}),
		'responder_id': getter(function () { return this._responder_id.mapBy('text')}),
		'created_at': text(selectors.filterFields.createdDate),
		'ticket_type': value(selectors.filterFields.ticketTypeCB),
		'_requester_id': collection(selectors.filterFields.requesterMultiDD + '> li', { text: text(this)}),
		'requester_id': getter(function () { return this._requester_id.mapBy('text') })
	},

	spamTrashBannerText: text(selectors.spamTrashWarningBanner),
	requestedByMeBannerText: text(selectors.requestedByMeBanner),

	openExportModal: clickable('[data-test-id="export-fields-btn"]'),
	isExportTicketsBtnVisible: isVisible(selectors.exportTicketsBtn),
	clickExportTicketsBtn: clickable(selectors.exportTicketsBtn),
	entityRow: collection('.checkbox-cell input', { select: clickable(this) }),
	paginationButtons: collection('.pagination-nav ul button', { select: clickable(this) }),
	entityRowLink: collection('.subject-cell', { url: attribute('href', this) }),
	selectAll: clickable('.select-all-btn input'),
	bulkActions: {
		openSubMenu: clickable('.bulk-more-trigger'),
		closeEntity: clickable('[data-test-id="close-button"]'), // 1 Ticket closed
		markEntityAsSpam: clickable('[data-test-id="spam-button"]'), // 1 Ticket flagged as spam Undo
		deleteEntity: clickable('[data-test-id="delete-button"]'),
		openExecuteScenario: clickable('.exec-btn'),
		executeScenarioModalExists: isVisible('.execute-scenario-modal'),
		executeScenario: collection('.execute-scenario-modal-body li', {
			title: text('.scenario-title'),
			execute: clickable('button')
		}),
		openMergeEntities: clickable('#merge-tickets'),
		mergeEntitiesModalExists: isVisible('.merge-entities-modal'),
		checkIfMergePossible: clickable('#go-to-final-merge'),
		mergeEntities: clickable('#perform-final-merge'),
		openBulkUpdate: clickable('[data-test-id="bulk-update"]'),
		bulkActionsModalExists: isVisible('.bulk-actions-modal'),
		bulkUpdate: clickable('[data-test-id="bulk-form-submit"]'),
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
		unwatchEntity: clickable('[data-test-id="unwatch-entity"]')
	},
	exportFields: {
		requesterVIP: isVisible(selectors.exportFields.requester_vip),
		requesterVIPText: text(selectors.exportFields.requester_vip),
		requesterLocation: isVisible(selectors.exportFields.requester_location),
		requesterLocationText: text(selectors.exportFields.requester_location),
		requesterName: isVisible(selectors.exportFields.requester_name),
		requesterNameText: text(selectors.exportFields.requester_name),
		requesterEmail: isVisible(selectors.exportFields.requester_email),
		requesterEmailText: text(selectors.exportFields.requester_email),
		clientStatus: isVisible(selectors.exportFields.client_status),
		clientStatusText: text(selectors.exportFields.client_status),
		createdBy: isVisible(selectors.exportFields.created_by),
		skill: isVisible(selectors.exportFields.skill)
	}
});
