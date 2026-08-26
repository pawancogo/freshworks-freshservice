import { create, isVisible, hasClass, clickable, text, collection, is, triggerable } from 'ember-cli-page-object';

/** CSS selector for the FireHydrant icon in the ticket details widgets sidebar. */
export const FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR =
	'[data-test-id="widget-sidebar-icon-firehydrant-widget"]';

const modals = '.ember-modal-dialog';
const confirmModal = {
	title: `.title`,
	confirmMsg: `.confirm-msg-body .content`,
	checkboxContainer: `.exclude-incident-checkbox-container`,
	checkbox: `.exclude-incident-checkbox-container #exclude_incident`
}

export default create({

	// Subject fields
	subjectContainerExists      : isVisible('[data-test-id="ticket-subject-container"]'),
	ccEmailListExist            : isVisible('[data-test-id="tickets-cc-emails-list"]'),
	ticketIcon                  : isVisible('[data-test-id="module-icon"]'),
	ticketSubject               : isVisible('[data-test-id="subject-text"]'),
	ticketSource                : isVisible('[data-test-id="ticket-source"]'),
	ticketSourceText            : text('[data-test-id="ticket-source"]'),
	ticketRequester             : isVisible('[data-test-id="requester-name"]'),
	ticketRequestedForContainer : isVisible('[data-test-id="requested-for-container"]'),
	ticketRequestedForName      : isVisible('[data-test-id="requested-for-name"]'),
	subjectText                 : text('[data-test-id="subject-text"]'),
	skillsBadge			   		: isVisible('[data-test-id="skill-title-badge"]'),
	skillsBadgeHover			: triggerable('mouseenter', '[data-test-id="skill-title-badge"]'),
	feedbackPopover				: isVisible('.feedback-popover'),
	// showRequesterHoverCard		: triggerable('mouseover', '[data-test-id="requester-name"]'),

	// showRequestedForHoverCard	: triggerable('mouseover', '[data-test-id="requested-for-name"]'),
	// requesterHoverCardVisible	: hasClass('ember-tooltip-show', 'requester-card-content'),
	requesterCellWrapperExists: isVisible('.requester-card-wrapper'),
	requesterSpanWrapperExists: isVisible('[data-test-id="requester-read-only-card"]'),
	SRIconVisible				: hasClass('cart', '[data-test-id="module-icon"]'),
	INCIconVisible				: hasClass('tickets', '[data-test-id="module-icon"]'),
	requesterVIPBadge			: isVisible('[data-test-id="requester-vip-badge"]'),
	requesterForVIPBadge		: isVisible('[data-test-id="requestedFor-vip-badge"]'),
	restoreSpamBadge			: isVisible('[data-test-id="ticket-unspam"]'),
	restoreDeleteBadge			: isVisible('[data-test-id="ticket-restore"]'),
	restoreSpamBtnClick			: clickable('[data-test-id="ticket-unspam-btn"]'),
	restoreDeleteBtnClick		: clickable('[data-test-id="ticket-restore-btn"]'),
	moveWorkspaceClick			: clickable('[data-test-id="move-ticket-workspace"]'),
	ticketIconDisabled: hasClass('disabled', '[data-test-id="module-icon"]'),
	emailNotificationFailureIconExists: isVisible('[data-test-id="details-email-delivery-failed"]'),

	// Description fields
	descriptionContainerExists	: isVisible('[data-test-id="ticket-details-description-wrapper"]'),
	phoneCallContainerExists	: isVisible('[data-test-id="phone-call-wrapper"]'),
	eodContainerExists			: isVisible('[data-test-id="eod-wrapper"]'),
	attachmentContainerExists	: isVisible('[data-test-id="ticket-attachment-container"]'),
	noDescriptionContent		: isVisible('[data-test-id="no-description"]'),
	isMoveVisible				: isVisible('[data-test-id="move-ticket-workspace"]'),
	isMoveDisabled				: is(':disabled', '[data-test-id="move-ticket-workspace"]'),
	mergeTicketVisible          : isVisible('[data-test-id="merge-btn"]'),

	disabledDeleteButtonExists: isVisible('[data-test-id="ticket-restore"] .disabled'),
	disabledSpamButtonExists: isVisible('[data-test-id="ticket-unspam"] .disabled'),

	//	Unarchive
	unarchiveButtonExists: isVisible('[data-test-id="unarchive-ticket"]'),
	unarchiveTicket: clickable('[data-test-id="unarchive-ticket"]'),
	unarchiveTicketWarning: isVisible('.unarchive-ticket-warning'),
	unarchiveSubmitButton: clickable('[data-test-id="modal-submit"]'),
	clickMore: clickable('.bulk-more-trigger'),
	clickMergeTickets: clickable('[data-test-id="merge-btn"]'),

	ticketCloseButton : clickable('[data-test-id="close-button"]'),
	noteEditorVisible: isVisible('[data-test-id="note-editor"]'),
	// shared ticket

	sharedTicket: {
		breadcrumb: {
			listLinkVisible: isVisible('[data-test-id="ticket-details-title"]'),
		},
		state: {
			isVisible: isVisible('[data-test-id="ticket-state-overdue"]')
		},
		emailFailure: {
			isVisible: isVisible('[data-test-id="details-email-delivery-failed"]')
		},
		sharedWithBadge: {
			isVisible: isVisible('[data-test-id="shared-ticket-badge"]'),
			infoIcon: isVisible('[data-test-id="shared-ticket-badge"] #shared-ticket-info-icon')
		},
		sidebar: {
			widgetIconIsVisible: isVisible('.tcpr-widgets-icon')
		}
	},
	modals: collection(modals, {
			title: text(confirmModal.title),
			confirmMsg: text(confirmModal.confirmMsg),
			checkboxContainerExists: isVisible(confirmModal.checkboxContainer),
			checkboxClick: clickable(confirmModal.checkbox),
			isCheckboxChecked: is(`:checked`, confirmModal.checkbox),
			submit: clickable('[data-test-id="modal-submit"]')
	}),
	removeAttachment: collection('[data-test-id="ticket-details-description-wrapper"] .attachment-list .list-file-item', {
		deleteFile: clickable('[data-test-id="delete-btn"]')
	}),
	quickAppsNavigation: {
		timeEntriesIcon: isVisible('.tcpr-widgets-icon .ticket-time-entries-icon'),
	},
	sidebarWidgetIcons: {
		fireHydrant: isVisible(FIREHYDRANT_WIDGET_SIDEBAR_ICON_SELECTOR),
	},
	quickActions: {
		moreBtn: clickable('.quick-actions-bar .bulk-action-btn'),
		isAddTimeBtnVisible: isVisible('[data-test-id="add-time-btn"]'),
		addTimeBtn: clickable('[data-test-id="add-time-btn"]'),
		isTimeEntryFormVisible: isVisible('.time-entry-form-modal'),
		isExecuteScenarioVisible: isVisible('[data-test-id="execute-scenarios-btn"]'),
	},
	isTasksTabVisible: isVisible('#tab_tasks'),
});
