import { create, isVisible, text, attribute, clickable, hasClass } from 'ember-cli-page-object';

const SELECTORS = {
	SUMMARY_WIDGET: '[data-test-id="change-summary-wrapper"]',
	
	WORKSPACE_LOGO: '[data-test-id="ws-logo"]',
	WORKSPACE_TEXT: '[data-test-id="change-summary-wrapper"] .ws-name',
	
	STATUS_VALUE: '[data-test-id="status-field"]',
	RESOLUTION_TIME_STATUS: '[data-test-id="resolved-status-label"]',
	
	PRIORITY_LABEL: '[data-test-id="summary-priority-label"]',
	PRIORITY_COLOR: '[data-test-id="summary-priority-color"]',
	PRIORITY_VALUE: '[data-test-id="summary-priority-value"]',

	RESOLUTION_DUE_BY: '[data-test-id="resol-due-container"]',
	EDIT_RESOLUTION_DUE_BTN: '[data-test-field-name="dueBy"] [data-test-id="edit-due-by-btn"]',
	DUE_BY_TMRW_OPTION: '[data-test-id="tomorrow"]',

	SLA_PAUSED: '[data-test-id="sla-paused-container"]',
	SLA_PAUSED_TIME: '[data-test-id="sla-paused-time"]',
	
	APPROVAL_STATUS: '[data-test-id="approval-status"]',
	APPROVAL_ACTIONS: '[data-test-id="approval-actions-container"]',
	APPROVAL_REJECT_BTN: '[data-test-id="reject-btn"]',

	RESOLUTION_TIME_TAKEN: '[data-test-id="resolution-hours-info"]',
	
	PLAN_START_DATE_LABEL: '[data-test-id="plan-start-label"]',
	PLAN_START_DATE_VALUE: '[data-test-id="plan-start-value"]',
	PLAN_END_DATE_LABEL: '[data-test-id="plan-end-label"]',
	PLAN_END_DATE_VALUE: '[data-test-id="plan-end-value"]',
	
	MAINTENANCE_WINDOW_SUMMARY: '[data-test-id="maintenance-window-summary"]',
	ADD_MAINTENANCE_WINDOW: '[data-test-id="add-maintenance-window"]',

	QA_STATUS_NAME: '[data-test-id="sticky-status-due-by"] .status-info',
	QA_DUE_BY_VALUE: '[data-test-id="sticky-status-due-by"] .due-by-info',
	QA_BAR: '.tcpr-summary-and-actions',
}

export default create({
	SELECTORS: SELECTORS,
	
	exists: isVisible(SELECTORS.SUMMARY_WIDGET),
	
	wsLogoExists: isVisible(`${SELECTORS.SUMMARY_WIDGET} ${SELECTORS.WORKSPACE_LOGO}`),
	wsText: text(SELECTORS.WORKSPACE_TEXT),
	wsIsVisible: isVisible(SELECTORS.WORKSPACE_TEXT),
	
	statusText: text(SELECTORS.STATUS_VALUE),
	resolutionTimeStatusExists: isVisible(SELECTORS.RESOLUTION_TIME_STATUS),
	resolutionTimeStatusText: text(SELECTORS.RESOLUTION_TIME_STATUS),
	
	priorityLabelText: text(SELECTORS.PRIORITY_LABEL),
	priorityValueText: text(SELECTORS.PRIORITY_VALUE),
	priorityColorClass: attribute('class', SELECTORS.PRIORITY_COLOR),
	priorityLabelExists: isVisible(SELECTORS.PRIORITY_LABEL),
	priorityValueExists: isVisible(SELECTORS.PRIORITY_VALUE),
	priorityColorClassExists: isVisible(SELECTORS.PRIORITY_VALUE),

	resolutionDueByExists: isVisible(SELECTORS.RESOLUTION_DUE_BY),
	editDueByBtnExists: isVisible(SELECTORS.EDIT_RESOLUTION_DUE_BTN),
	clickEditDueBy: clickable(SELECTORS.EDIT_RESOLUTION_DUE_BTN),
	setDueByToTmrw: clickable(SELECTORS.DUE_BY_TMRW_OPTION),

	slaPausedBadgeExists: isVisible(SELECTORS.SLA_PAUSED),
	slaPausedTimeExists: isVisible(SELECTORS.SLA_PAUSED_TIME),
	
	approvalValueText: text(SELECTORS.APPROVAL_STATUS),
	approvalColorClass: attribute('class', SELECTORS.APPROVAL_STATUS),
	approvalActionsExist: isVisible(SELECTORS.APPROVAL_ACTIONS),
	
	resolutionTimeTakenExists: isVisible(SELECTORS.RESOLUTION_TIME_TAKEN),	
	plannedStartLabelExists: isVisible(SELECTORS.PLAN_START_DATE_LABEL),
	plannedStartLabelText: text(SELECTORS.PLAN_START_DATE_LABEL),
	plannedStartDateExists: isVisible(SELECTORS.PLAN_START_DATE_VALUE),
	
	plannedEndLabelExists: isVisible(SELECTORS.PLAN_END_DATE_LABEL),
	plannedEndLabelText: text(SELECTORS.PLAN_END_DATE_LABEL),
	plannedEndDateExists: isVisible(SELECTORS.PLAN_END_DATE_VALUE),
	
	maintenanceWindowExists: isVisible(SELECTORS.MAINTENANCE_WINDOW_SUMMARY),
	addMaintenanceBtnExists: isVisible(SELECTORS.ADD_MAINTENANCE_WINDOW),

	QAStickyContentVisible: hasClass('sticky-status', SELECTORS.QA_BAR),
	QAStatusName: text(SELECTORS.QA_STATUS_NAME),

	QADueByVisible: isVisible(SELECTORS.QA_DUE_BY_VALUE),
	QADueByValue: text(SELECTORS.QA_DUE_BY_VALUE)
});
