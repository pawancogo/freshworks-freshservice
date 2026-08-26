import {
	clickable,
	create,
	isVisible,
	hasClass,
	text,
	collection,
	visitable,
	attribute,
	value,
	count
} from 'ember-cli-page-object';

// Board props
let visibilityType = '[data-test-id=visibility-type]';
let boardName = '[data-test-id=board-name]';
let boardSortOrderVal = '[data-test-id=board-sort-order-value]';

//Board list
let boardItem = '[data-test-id=board-item]';
let newBoardBtn = '[data-test-id=new-board-btn]';

let COLUMN_POS_ON_OPTIONS_CHOICE 	= ".kanban-board--column-props-pos .kanban-board--column-props-pos-input .ember-power-select-trigger";
let COLUMN_POS_OPTIONS_DD_CHOICE 	= ".kanban-board--column-props-pos .kanban-board--column-props-pos-input .ember-power-select-option";
let COLUMN_POS_OPTIONS_SELECTED 	= ".kanban-board--column-props-pos .kanban-board--column-props-pos-input .ember-power-select-selected-item";


export default create({
	// text
	visibilityType: text(visibilityType),
	boardName: text(boardName),
	boardSortOrderVal: text(boardSortOrderVal),
	boardDeleteWarning: text('[data-test-id="delete-board-warning"]'),
	openColumnCount: text('.kanban-board--column[column-id="2"] .kanban-board--column-count'),
	workspaceHeader: text('.kanban-board--column[column-id="2"] [entity-id="13"] .workspace-header'),
	pendingColumnCount: text('.kanban-board--column[column-id="3"] .kanban-board--column-count'),
	ticketCardStatus: text('.kanban-board--column[column-id="3"] [entity-id="11"] .ticket-card--footer .status-list-wrapper .status-result'),
	srCardStatus: text('.kanban-board--column[column-id="3"] [entity-id="12"] .ticket-card--footer .status-list-wrapper .status-result'),
	boardNameInNewModal: text('.board-name input'),
	boardNameInNewModalValue: value('.board-name input'),
	pendingColumnLimit: text('.kanban-board--column[column-id="3"] .kanban-board--column-count'),
	ticketSummaryModalWorkspaceDetails: text('.workspace-details .workspace-value'),
	ticketSummaryModalContactName: text('.workspace-details .contact-name-text'),

	//count
	boardItem: count(boardItem),
	noOfConversations: count('.ticket-summary-modal .ticket-conversation-cards--wrapper .ticket-conversation-card'),
	noOfRequestedItems: count('.ticket-summary-modal .ticket-summary-modal--requested-item'),
	
	//click
	newBoardBtn: clickable(newBoardBtn),
	clickMyselfVisibilityRadio: clickable('[data-test-field-name="visibility"] [value="3"]'),
	modalCancel: clickable('[data-test-id="modal-cancel"]'),
	modalSubmit: clickable('[data-test-id="modal-submit"]'),
	columnPosSubmit: clickable('[data-test-id="column-pos-save"]'),
	columnPosCancel: clickable('[data-test-id="column-pos-cancel"]'),
	loadMoreConv: clickable('[data-test-id="load-more-conversations"]'),
	viewFeedback: clickable('.ticket-conversation-card .feedback-conversation [data-test-id="view-feedback"]'),
	viewQuotedText: clickable('.ticket-conversation-card [data-test-id="show-hide-quoted-conv"]'),
	ticketReplyBtn: clickable('[data-test-id="conversation-actions-container"] [data-test-id="ticket-reply-btn"]'),
	tickerForwardBtn: clickable('[data-test-id="conversation-actions-container"] [data-test-id="ticket-forward-btn"]'),
	tickerAddNoteBtn: clickable('[data-test-id="conversation-actions-container"] [data-test-id="ticket-add-note-btn"]'),
	discardBoardChanges: clickable('[data-test-id="discard-board-changes"]'),
	saveAsBoard: clickable('[data-test-id="save-as-board"]'),
	saveBoard: clickable('[data-test-id="save-board-changes"]'),
	boardFilterToggle: clickable('[data-test-id="board-filter-toggle"]'),
	queryForm: {
		overdueCheckbox: clickable('[data-test-field-name="due_by"] input[value="1"]'),
		applyFilter: clickable('[data-test-id="view-query-form-submit"]')
	},

	columnPosDropDownOpen: clickable(COLUMN_POS_ON_OPTIONS_CHOICE),
	columnPosDropDownChoiceSelect: clickable(COLUMN_POS_OPTIONS_DD_CHOICE),
	columnPosDropDownChoiceSelectedText: text(COLUMN_POS_OPTIONS_SELECTED),
	ticketCard: clickable('.kanban-board--column[column-id="2"] [entity-id="13"] .ticket-card--body'),
	srCard: clickable('.kanban-board--column[column-id="2"] [entity-id="12"] .ticket-card--body'),
	convPhoneTicketCard: clickable('.kanban-board--column[column-id="2"] [entity-id="13"] .ticket-card--body'),

	//visible
	newBoardModalExists: isVisible('.new-board-modal'),
	saveAsBoardModalExists: isVisible('.save-as-board-modal'),
	editBoardModalExists: isVisible('.edit-board-modal'),
	deleteBoardModalExists: isVisible('.delete-board-modal'),
	boardNameInputExists: isVisible('.board-name input'),
	newBoardSubmitExists: isVisible('.new-board-submit'),
	saveAsBoardSubmitExists: isVisible('.save-as-board-submit'),
	columnLimitModalExists: isVisible('.kanban-board-column-limit-modal'),
	columnLimitErrorExists: isVisible('[data-test-id="column-limit-error"]'),
	ticketCardStatusDDExists: isVisible('.kanban-board--column[column-id="2"] [entity-id="11"] .ticket-card--footer .status-list-wrapper'),
	ticketCardPriorityDDExists: isVisible('.kanban-board--column[column-id="2"] [entity-id="11"] .ticket-card--footer .priority-list-wrapper'),
	ticketCardEmailFailedIconExists: isVisible('.kanban-board--column[column-id="2"] [entity-id="9"] .ticket-card--body .email_failed'),
	summaryModalEmailFailedAlertExists: isVisible('.ticket-summary-modal .email-notification-failed-alert'),
	ticketCardExists: isVisible('.kanban-board--column[column-id="2"] [entity-id="11"] .ticket-card--body'),
	ticketSummaryModalExists: isVisible('.ticket-summary-modal'),
	loadMorConvBtnExists: isVisible('[data-test-id="load-more-conversations"]'),
	discardBtnExists: isVisible('[data-test-id="discard-board-changes"]'),
	saveBtnExists: isVisible('[data-test-id="save-board-changes"]'),
	saveAsBtnExists: isVisible('[data-test-id="save-as-board"]'),
	boardFilterCompExists: isVisible('[data-test-id="view-query-form-section"]'),
	pendingColumnIsBeingHovered: isVisible('.kanban-board--column-droppable-wrapper[board-col-id="3"] .kanban-board--column-droppable--hovered'),
	sortablePlaceholder: isVisible('.sortable-placeholder'),
	workspaceHeaderExists: isVisible('.kanban-board--column[column-id="2"] [entity-id="13"] .workspace-header'),
	ticketSummaryModalWorkspaceDetailsExists: isVisible('.workspace-details'),

	quotedTextIsHidden: hasClass('hide', ".ticket-conversation-card .quoted-text-container", { multiple: true }),

	ticketCardPriority: attribute('title', '.kanban-board--column[column-id="2"] [entity-id="11"] .ticket-card--footer .priority-list-wrapper .priority-result'),

	boardListItems : collection('.view-item.menuitem a'),

	visitBoard: visitable("/tickets/board/:id"),

	boardShowPage: (id) => `/tickets/board/${id}`,
});
