import {
	create,
	collection,
	clickable,
	text,
	attribute,
	isPresent,
} from 'ember-cli-page-object';

export const SELECTORS = {
	ALERTS_LIST_WRAPPER: '.associated-alerts-list-wrapper',
	ALERT_CARD_WRAPPER: '.tkt-alert-card-wrapper',
	ALERT_ID: '.tkt-alert-id',
	DETACH_ALERT: '[data-test-id="remove-alert"]',
	DETACH_ALERT_MODAL: '.ember-modal-dialog.detach-ticket-alert-confirm-modal',
	DETACH_ALERT_PROCEED_BTN:
		'[data-test-id="detach-confirm-modal-detach-alert-btn"]',
	BULK_DETACH_PROCEED_BTN: '[data-test-id="modal-submit"]',
	EMPTY_ALERTS_MSG: '.empty-state-img',
	NORMAL_ALERTS_CONTAINER: '.alerts-container',
	ARCHIVED_ALERTS_CONTAINER: '.archived_alerts-container',
	LIST_HEADER: '.alerts-items-header',
	HEADER_TITLE: '.alerts-items-title',
	HEADER_COUNT: '.alerts-items-count',

	//List 
	VIEW_MORE_TOGGLE: '.view-more-toggle',
	
	SELECT_ALL_ALERTS: '#alerts-alerts-select-all',
	SELECT_ALERT: 'input[id^="detach_alert_"]',
	BULK_DISASSOCIATE: 'button[data-testid="bulk-disassociate-alert"]',
	BULK_ASSOCIATE: 'button[data-testid="bulk-associate-incident"]',
	BULK_ASSOCIATE_ANOTHER_INC: 'button[data-test-id="btn-associate-incident"]'
};
export default create({
	alertsListContainer: {
		scope: SELECTORS.ALERTS_LIST_WRAPPER,
		alertList: collection(SELECTORS.ALERT_CARD_WRAPPER, {
			detachAlert: clickable(SELECTORS.DETACH_ALERT),
			alertId: text(SELECTORS.ALERT_ID),
			isDetachDisabled: attribute('disabled', SELECTORS.DETACH_ALERT),
			selectAlert: clickable(SELECTORS.SELECT_ALERT),
			isAlertSelected: isPresent(`${SELECTORS.SELECT_ALERT}:checked`)
		}),
	},
	detachAlertModal: {
		scope: SELECTORS.DETACH_ALERT_MODAL,
	},
	detachAlertModalProceedBtn: {
		scope: SELECTORS.DETACH_ALERT_PROCEED_BTN,
	},
	bulkDetachProceedBtn: {
		scope: SELECTORS.BULK_DETACH_PROCEED_BTN,
	},
	isEmptyMsgPresent: isPresent(SELECTORS.EMPTY_ALERTS_MSG),


	alertsContainer: {
		scope: SELECTORS.NORMAL_ALERTS_CONTAINER,
		count: {
			scope:SELECTORS.HEADER_COUNT
		},
		title: {
			scope: SELECTORS.HEADER_TITLE
		},
		bulkDisassociateBtn: {
			scope: SELECTORS.BULK_DISASSOCIATE
		},
		bulkAssociateBtn: {
			scope: SELECTORS.BULK_ASSOCIATE
		},
		selectAllAlerts: clickable(SELECTORS.SELECT_ALL_ALERTS),
		isSelectAllAlertsChecked: isPresent(`${SELECTORS.SELECT_ALL_ALERTS}:checked`),
		bulkAssociateAnotherInc: clickable(SELECTORS.BULK_ASSOCIATE_ANOTHER_INC)
	},
	archivedAlertsContainer: {
		scope: SELECTORS.ARCHIVED_ALERTS_CONTAINER,
		count: { 
			scope: SELECTORS.HEADER_COUNT 
		},
		title: {
			scope: SELECTORS.HEADER_TITLE
		}
	},

	listHeader: {
		scope: SELECTORS.HEADER_TITLE
	},
	listHeaderCount: {
		scope: SELECTORS.HEADER_COUNT
	},
	viewMoreBtn:{
		scope: SELECTORS.VIEW_MORE_TOGGLE
	}
});
