import { clickable, create, isVisible, text, is, hasClass } from 'ember-cli-page-object';

const SELECTORS = {
	RESOLUTION_DUE_BY: '[data-test-id="resol-due-container"]',
	EDIT_RESOLUTION_DUE_BTN: '[data-test-field-name="dueBy"] [data-test-id="edit-due-by-btn"]',
	DUE_BY_TMRW_OPTION: '[data-test-id="tomorrow"]',
	SLA_PAUSED: '[data-test-id="sla-paused-container"]',
	SLA_PAUSED_TIME: '[data-test-id="sla-paused-time"]',
	RESOLUTION_TIME_STATUS: '[data-test-id="resolved-status-label"]',
	RESOLUTION_TIME_TAKEN: '[data-test-id="resolution-hours-info"]',
}

export default create({
	// Status Summary component
	summaryExists: isVisible('[data-test-id="problem-summary-wrapper"]'),
	statusName: text('.status-field'),

	// Workspace details
	wsName: text('.ws-name'),

	// Priority field
	priorityName: text('.priority-value'),

	// Due fields
	resolutionDueValue: text('.due-by-value'),
	clockValue: text('.due-by-timer .clock-value'),

	// Known issue
	knownIssueText: text('[data-test-id="toggle-mark-as-known-error-title"]'),
	knowIssueButton: clickable('[data-test-id="toggle-mark-as-known-error-checkbox"]'),
	knowIssueButtonExists: isVisible('[data-test-id="toggle-mark-as-known-error-checkbox"]'),
	knownIssueInputChecked: is(':checked', '[data-test-id="toggle-mark-as-known-error-checkbox"]'),
	isKnownIssueDisabled: is(':disabled', '[data-test-id="toggle-mark-as-known-error-checkbox"]'),

	// Status, DueBy in Quick Action bar
	QAStatusName: text('[data-test-id="sticky-status-due-by"] .status-info'),
	QADueByValue: text('[data-test-id="sticky-status-due-by"] .due-by-info'),

	QAStatusVisible: hasClass('sticky-status', '.tcpr-summary-and-actions'),

	// Resolution Time
	resolutionTimeStatusExists: isVisible(SELECTORS.RESOLUTION_TIME_STATUS),
	resolutionTimeStatusText: text(SELECTORS.RESOLUTION_TIME_STATUS),
	resolutionDueByExists: isVisible(SELECTORS.RESOLUTION_DUE_BY),
	editDueByBtnExists: isVisible(SELECTORS.EDIT_RESOLUTION_DUE_BTN),
	clickEditDueBy: clickable(SELECTORS.EDIT_RESOLUTION_DUE_BTN),
	setDueByToTmrw: clickable(SELECTORS.DUE_BY_TMRW_OPTION),
	slaPausedBadgeExists: isVisible(SELECTORS.SLA_PAUSED),
	slaPausedTimeExists: isVisible(SELECTORS.SLA_PAUSED_TIME),
	resolutionTimeTakenExists: isVisible(SELECTORS.RESOLUTION_TIME_TAKEN),
});
