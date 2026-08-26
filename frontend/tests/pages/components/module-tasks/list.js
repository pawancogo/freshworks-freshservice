import {
	collection,
	count,
	create,
	hasClass,
	isVisible,
	text,
	clickable,
	fillable,
	clickOnText,
	visitable
} from 'ember-cli-page-object';

const selectors = {
	// Table
	table: '#ember-table-component table',
	tableEmptyStateMsg: '.ember-table-wrapper #default-state-container .empty-state-msg',
	tableHeaderCols: '#ember-table-component table thead tr th',
	tableRows: '#ember-table-component table tbody tr',
	tableTitleTextCells: '[data-name=title] .lt-line-clamp__line',
	tableStatusReadOnlyTextCells: 'td[data-name="status"] .status-name',
	tableAssignToReadOnlyTextCells: '[data-name=assigned_to]',
	tableDueDateCells: '[data-name=due_date]',
	tableCreatedAtCells: '[data-name=created_at]',
	tableCells: '#ember-table-component table tbody tr td',
	tableOptions: '.ember-table-wrapper .table-options',

	// Column customization
	TABLE_SETTINGS: '.ember-table-wrap .column-customizer .settings-new-icon',
	TABLE_CUSTOMIZER_UPDATE: '.ember-table-wrap .column-customizer .column-customizer-footer-buttons [data-test-id="update"]',
	TABLE_CUSTOMIZER_WRAPPER: '[data-test-id=column-customizer-wrapper] .module-table-headers',

	modalTitleText: '[data-test-task-show-modal-title]',
	modalPageNavBtn: '.title-btns-container [data-test-id="pageNavNext"]',
	modalCloseBtn: '.task-modal [data-test-id="ember-modal-close"]',

	bulkActionAssignTo: '.bulk-actions-toolbar-column [data-test-id="agent-group"] .assign-btn-trigger',
	bulkActionMarkAsCompleted: '.bulk-actions-toolbar-column [data-test-id="complete-button"]',
	bulkActionDeleteBtn: '.bulk-actions-toolbar-column [data-test-id="delete-button"]',
	pagination: '.task-modal .pagination'
};

export default create({
	// Table
	tableExists: isVisible(selectors.table),
	tableOptionsExists: isVisible(selectors.tableOptions),
	taskShowModal: isVisible('.task-modal'),
	pagination: isVisible(selectors.pagination),
	tableRows: collection(selectors.tableRows, {
		titleText: text(selectors.tableTitleTextCells),
		statusReadOnlyText: text(selectors.tableStatusReadOnlyTextCells),
		assignToReadOnlyText: text(selectors.tableAssignToReadOnlyTextCells),
		dueDateText: text(selectors.tableDueDateCells),
		createdAtText: text(selectors.tableCreatedAtCells),
		openTaskLink: clickable('.title-wrapper'),
		clickCb: clickable('.cell_check_box_item input'),
	}),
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
	isStatusColumnVisible: isVisible(selectors.tableStatusReadOnlyTextCells),
	bulkActionsFailedModal: isVisible('.task-bulk-actions-failed-modal'),
	closeBulkActionsFailedModal: clickable('.task-bulk-actions-failed-modal [data-test-id="ember-modal-close"]'),

	emptyState: {
		text: text(selectors.tableEmptyStateMsg)
	},

	openColumnCustomizer: clickable(selectors.TABLE_SETTINGS),
	toggleColumnFromCC: clickOnText(selectors.TABLE_CUSTOMIZER_WRAPPER),
	updateColumnCustomization: clickable(selectors.TABLE_CUSTOMIZER_UPDATE),
	openBulkUpdate: clickable('[data-test-id="bulk-update"]'),
	bulkActionsModalExists: isVisible('.bulk-actions-modal'),
	bulkUpdate: clickable('[data-test-id="bulk-form-submit"]'),

	modalTitleText: text(selectors.modalTitleText),
	modalPageNavBtn: clickable(selectors.modalPageNavBtn),
	modalCloseBtn: clickable(selectors.modalCloseBtn),

	modalMoreBtn: clickable('[data-test-task-show-modal-more-trigger]'),
	modalEditBtn: clickable('[data-test-task-show-modal-more-edit]'),
	modalDeleteBtn: clickable('[data-test-task-show-modal-more-delete]'),
	bulkActionToolBarVisible: isVisible('.bulk-action-section .has-selection'),
	isConfirmModalVisible: isVisible('.ember-modal-confirm'),
	confirmModalDeleteBtn: clickable('.ember-modal-confirm [data-test-id="modal-submit"]'),
	fillModalDescription: fillable('.froala-editor-container .fr-element'),
	editFormSubmit: clickable('[data-test-task-modal-form-submit]'),

	moveToAgentSection: clickable('.agent-tab.tabs__item__nav'),
	bulkActionAssignTo: clickable(selectors.bulkActionAssignTo),
	bulkActionMarkAsCompleted: clickable(selectors.bulkActionMarkAsCompleted),
	bulkActionDeleteBtn: clickable(selectors.bulkActionDeleteBtn),

	agentsTab: collection('.agent-group-item', {
		selectAgent: clickable(this),
	}),

	visitPage: visitable('/tasks'),
	visitPageWithFilter: visitable('/tasks/view/:view_id'),
	urls: {
		myTasks: '/tasks/view/my_tasks',
	},
	settings: {
		toggle: clickable(selectors.TABLE_SETTINGS),
	},
});
