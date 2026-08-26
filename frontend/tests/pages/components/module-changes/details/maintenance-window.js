import { create, isVisible, clickable, attribute, hasClass, text, isPresent, property } from 'ember-cli-page-object';

const SELECTORS = {
	CHANGE_WINDOW_SUMMARY: '[data-test-id="maintenance-window-summary"]',
	CHANGE_WINDOW_LABEL: '[data-test-id="maintenance-window-label"]',

	REMOVE_CHANGE_WINDOW: '[data-test-id="remove-maintenance-window"]',
	VIEW_CHANGE_WINDOW: '[data-test-id="view-maintenance-window"]',
	CHANGE_WINDOW_DURATION: '[data-test-id="maintenance-window-duration"]',
	EDIT_CHANGE_WINDOW: '[data-test-id="edit-maintenance-window"]',
	CHANGE_WINDOW_MISMATCH: '[data-test-id="change-window-mismatch"]',

	ADD_CHANGE_WINDOW: '[data-test-id="add-maintenance-window"]',
	ASSOCIATE_CHANGE_WINDOW: '.associate-maintenance-window',
	SM_ASSOCIATE_MSG: '[data-test-id="schedule-maintenance-associate-message"]',
	SM_ASSOCIATE_REQUIRED: '[data-test-id="schedule-maintenance-associate-message"] .star',
	DISSOCIATE_CHANGE_WINDOW: '.remove-maintenance-modal',
	CHANGE_WINDOW_LIST: '[data-test-id="radio-list"]',
	CHANGE_WINDOW_OPTION: '[data-test-id="radio-list"] [data-test-id="radio-list-option"]',
	CHANGE_WINDOW_MODAL_SUBMIT: '[data-test-id="modal-submit"]',
	CHANGE_WINDOW_MODAL_CANCEL: '[data-test-id="modal-cancel"]',
	ALERT_SUPPRESSION_TOGGLE:'[data-test-id="toggle-mw-alert-suppression"]',

	WIDGET: {
		ELEMENT: '[data-test-id="maintenance-window-widget"]',

		MW_TITLE_ICON: '[data-test-id="mw-accordion-title-icon"]',
		MW_TITLE: '[data-test-id="mw-accordion-title"]',
		MW_ACCORDION_TRIGGER: '[data-test-id="maintenance-window-widget"] [data-test-id="ui-accordion-trigger"]',
		MW_ACCORDION_EXPANDED: '[data-test-id="maintenance-window-widget"] .ui-accordion-item-expanded'
	}
}

export default create({
	SELECTORS: SELECTORS,

	maintenanceWindowExists: isVisible(SELECTORS.CHANGE_WINDOW_SUMMARY),
	maintenanceWindowLabelExists: isVisible(SELECTORS.CHANGE_WINDOW_LABEL),
	removeMaintenanceWindowBtnExists: isVisible(SELECTORS.REMOVE_CHANGE_WINDOW),
	viewMaintenanceWindowBtnExists: isVisible(SELECTORS.VIEW_CHANGE_WINDOW),
	maintenanceWindowDurationExists: isVisible(SELECTORS.CHANGE_WINDOW_DURATION),
	editMaintenanceWindowBtnExists: isVisible(SELECTORS.EDIT_CHANGE_WINDOW),
	smAssociateMsgExists: isVisible(SELECTORS.SM_ASSOCIATE_MSG),
	changeWindowMismatchExists: isVisible(SELECTORS.CHANGE_WINDOW_MISMATCH),

	associateChangeModalExists: isVisible(SELECTORS.ASSOCIATE_CHANGE_WINDOW),
	associateChangeListExists: isVisible(`${SELECTORS.ASSOCIATE_CHANGE_WINDOW} ${SELECTORS.CHANGE_WINDOW_LIST}`),

	addMaintenanceWindowBtnExists: isVisible(SELECTORS.ADD_CHANGE_WINDOW),
	isScheduleMaintenanceWindowRequired: isVisible(SELECTORS.SM_ASSOCIATE_REQUIRED),

	clickAddMaintenanceWindow: clickable(SELECTORS.ADD_CHANGE_WINDOW),
	clickRemoveMaintenanceWindow: clickable(SELECTORS.REMOVE_CHANGE_WINDOW),
	clickEditMaintenanceWindow: clickable(SELECTORS.EDIT_CHANGE_WINDOW),
	clickAssociateChangeWindow: clickable(`${SELECTORS.ASSOCIATE_CHANGE_WINDOW} ${SELECTORS.CHANGE_WINDOW_MODAL_SUBMIT}`),
	clickCancelAssociateWindow: clickable(`${SELECTORS.ASSOCIATE_CHANGE_WINDOW} ${SELECTORS.CHANGE_WINDOW_MODAL_CANCEL}`),
	clickConfirmRemoveMaintenanceWindow: clickable(`${SELECTORS.DISSOCIATE_CHANGE_WINDOW} ${SELECTORS.CHANGE_WINDOW_MODAL_SUBMIT}`),
	clickMWAccordionTrigger: clickable(SELECTORS.WIDGET.MW_ACCORDION_TRIGGER),

	associateBtnDisabled: hasClass('disabled', `${SELECTORS.ASSOCIATE_CHANGE_WINDOW} ${SELECTORS.CHANGE_WINDOW_MODAL_SUBMIT}`),

	changeWindowViewUrl: attribute('href', SELECTORS.VIEW_CHANGE_WINDOW),
	addMaintenanceWindowBtnDisabled: attribute('disabled', SELECTORS.ADD_CHANGE_WINDOW),
	removeMaintenanceWindowBtnDisabled: attribute('disabled', SELECTORS.REMOVE_CHANGE_WINDOW),
	editMaintenanceWindowBtnDisabled: attribute('disabled', SELECTORS.EDIT_CHANGE_WINDOW),

	isMWAccordionExpanded: isPresent(SELECTORS.WIDGET.MW_ACCORDION_EXPANDED),

	changeWindowTitleText: text(SELECTORS.CHANGE_WINDOW_LABEL),
	associatedMwText: text(SELECTORS.VIEW_CHANGE_WINDOW),
	changeWindowDurationText: text(SELECTORS.CHANGE_WINDOW_DURATION),
	smAssociateMsgText: text(SELECTORS.SM_ASSOCIATE_MSG),
	alertSuppressionToggle:{
		scope: SELECTORS.ALERT_SUPPRESSION_TOGGLE,
		exists: isVisible(),
		isChecked: property('checked', 'input'),
		click: clickable('input'),
		isDisabled: attribute('disabled', 'input')
	},
	widget: {
		exists: isVisible(SELECTORS.WIDGET.ELEMENT),

		titleText: text(SELECTORS.WIDGET.MW_TITLE),
	}
});
