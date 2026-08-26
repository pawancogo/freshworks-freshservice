import { clickable, create, isVisible, text } from 'ember-cli-page-object';

export default create({
	url: {
		showPage: (id) => `/tickets/${id}`
	},

	// Status Summary component
	summaryExists: isVisible('[data-test-id="ticket-summary-wrapper"]'),
	statusSummaryExists: isVisible('[data-test-id="status-info-container"]'),
	statusSummaryWsName: text('[data-test-id="status-info-container"] .ws-name'),
	resolutionStatusSummaryExists: isVisible('[data-test-id="resolved-status-label"]'),

	// Due fields
	frDueSummaryExists: isVisible('[data-test-id="fr-due-container"]'),
	resolutionDueSummaryExists: isVisible('[data-test-id="resol-due-container"]'),
	slaPausedTimeExists: isVisible('[data-test-id="sla-paused-container"]'),
	slaPausedTimeText: text('[data-test-id="sla-paused-time"]'),
	changeDueByFormExists: isVisible('[data-test-id="date-menu-picker"]'),
	editDuebyBtnExists: isVisible('[data-test-id="edit-due-by-btn"]'),
	editDuebyBtn: clickable('[data-test-id="edit-due-by-btn"]'),
	dateMenuPickerContExists: isVisible('[data-test-id="date-picker-container"]'),
	datepickerContExists: isVisible('[data-test-id="custom-date-picker-container"]'),
	datePickerFooterExists: isVisible('[data-test-id="custom-date-picker-footer"]'),
	datePickerCancelBtnExists: isVisible('[data-test-id="date-picker-cancel-btn"]'),
	datePickerCancelBtn: clickable('[data-test-id="date-picker-cancel-btn"]'),
	datePickerUpdateBtnExists: isVisible('[data-test-id="date-picker-update-btn"]'),
	datePickerUpdateBtn: clickable('[data-test-id="date-picker-update-btn"]'),
	datePickerUpdateDisabledBtnExists: isVisible('[data-test-id="date-picker-update-btn"]'),
	datePickerUpdateDisabledBtn: clickable('[data-test-id="date-picker-update-btn"]'),
	datePickerErrorBannerExists: isVisible('[data-test-id="date-picker-error-banner"]'),
	defaultDateMenuPickerExists: isVisible('[data-test-id="default-date-menu-picker"]'),
	customDatePickerBtnExists: isVisible('[data-test-id="custom-date-picker-btn"]'),
	customDatePickerBtn: clickable('[data-test-id="custom-date-picker-btn"]'),
	dateValueInputExists: isVisible('[data-test-id="date-text-field-picker"]'),
	monthValueDdExists: isVisible('[data-test-id="calendar-dropdown-month"]'),
	yearValueDdInputExists: isVisible('[data-test-id="calendar-dropdown-year"]'),

	// Approval Summary component
	approvalInfoSummaryExists: isVisible('[data-test-id="approval-info"]'),
	approvalStatusSummaryExists: isVisible('[data-test-id="approval-status"]'),
	approvalSummaryContExists: isVisible('[data-test-id="approval-actions-container"]'),
	approveBtnExists: isVisible('[data-test-id="approve-btn"]'),
	approveBtn: clickable('[data-test-id="approve-btn"]'),
	rejectBtnExists: isVisible('[data-test-id="reject-btn"]'),
	rejectBtn: clickable('[data-test-id="reject-btn"]'),
	remarkContExists: isVisible('[data-test-id="remark-container"]'),
	remarkCancelBtnExists: isVisible('[data-test-id="remark-cancel-btn"]'),
	remarkCancelBtn: clickable('[data-test-id="remark-cancel-btn"]'),
	remarkSubmitBtnExists: isVisible('[data-test-id="remark-submit-btn"]'),
	remarkSubmitBtn: clickable('[data-test-id="remark-submit-btn"]'),

	// aws info summary component
	awsInfoContExists: isVisible('[data-test-id="aws-summary-container"]'),
	resumeAwsNotificationBtnExists: isVisible('[data-test-id="aws-resume-notification-btn"]'),
	resumeAwsNotificationBtn: clickable('[data-test-id="aws-resume-notification-btn"]'),

	// Resolution hours summary component
	resolutionHoursContExists: isVisible('[data-test-id="resolution-hours-container"]'),
	resolutionHoursInfoExists: isVisible('[data-test-id="resolution-hours-info"]'),

	// Feedback summary component
	feedbackContExists: isVisible('[data-test-id="feedback-container"]'),
	viewFeedbackBtnExists: isVisible('[data-test-id="view-feedback-btn"]'),
	viewFeedbackBtn: clickable('[data-test-id="view-feedback-btn"]'),
	isSurveyResultVisible: isVisible('.survey-serv-feedback-wrapper'),
	isOldSurveyRespVisible: isVisible('.requester-feedback-modal')
});
