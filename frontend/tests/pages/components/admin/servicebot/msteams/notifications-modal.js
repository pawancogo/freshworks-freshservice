import {
	create, isVisible, text, clickable, property, hasClass
} from 'ember-cli-page-object';

const SELECTORS = {
	'NOTIFICATIONS_MODAL': '.notifications-modal',
	'SUBMIT_BUTTON': '[data-test-id="modal-submit"]',
	'CANCEL_BUTTON': '[data-test-id="modal-cancel"]',
	'EMPTY_STATE_MESSAGE': '.empty-state .empty-message',
	'BR_TOGGLE': '[data-test-id="br-config"] [data-test-checkbox]',
	'CUSTOM_HEADER': '[data-test-id="custom-modal-header"]',
	'MODAL_TITLE': '#modal-title',
	'NOTIFICATION_CONFIGS': '[data-test-id="notification-configs"]',
	'AGENT_SERVICE_REQUEST_CONFIG': '#service_request',
	'AGENT_CHANGE_APPROVAL_CONFIG': '#agent_change_approval',
	'REQUESTER_SERVICE_REQUEST_CONFIG': '#requester_service_request_approval',
	'REQUESTER_CHANGE_APPROVAL_CONFIG': '#requester_change_approval'
}

export default create({
	scope: SELECTORS.NOTIFICATIONS_MODAL,
	isVisible: isVisible(),
	isSetupModal: hasClass('ember-modal-center'),
	errorText: text(SELECTORS.EMPTY_STATE_MESSAGE),
	isCustomHeaderVisible: isVisible(SELECTORS.CUSTOM_HEADER),
	isModalTitleVisisble: isVisible(SELECTORS.MODAL_TITLE),
	submitBtn:{
		scope: SELECTORS.SUBMIT_BUTTON,
		text: text(),
		click: clickable()
	},
	brConfig:{
		scope: SELECTORS.BR_TOGGLE,
		isVisible: isVisible(),
		isToggledOn: property('checked'),
		click: clickable()
	},
	clickCancelButton: clickable(SELECTORS.CANCEL_BUTTON),
	agentServiceRequestConfig: {
		isVisible: isVisible(SELECTORS.AGENT_SERVICE_REQUEST_CONFIG)
	},
	agentChangeApprovalConfig: {
		isVisible: isVisible(SELECTORS.AGENT_CHANGE_APPROVAL_CONFIG)
	},
	requesterServiceRequestConfig: {
		isVisible: isVisible(SELECTORS.REQUESTER_SERVICE_REQUEST_CONFIG)
	},
	requesterChangeApprovalConfig: {
		isVisible: isVisible(SELECTORS.REQUESTER_CHANGE_APPROVAL_CONFIG)
	}
});
