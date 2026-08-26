import { property, create, isVisible, clickable, fillable } from 'ember-cli-page-object';

export default create({
	goToResolutionTab: clickable('#tab_resolution_notes'),
	resolutionSummaryCardVisible: isVisible('.resolution-summary-card'),
	freddyNotAvailableFlashMsgVisible: isVisible('.resolution-summary-container .warning-msg-flash'),
	resolutionSummaryEditorVisible: isVisible('.resolution-summary-editor'),
	ticketResolvedDateVisible: isVisible('.resolved-date-description'),

	addResolutionNoteBtnVisible: isVisible('.resolution-summary-button'),
	isResolutionNoteDisabled: property('disabled', '.resolution-summary-button'),
	isResolutionNoteMandated: isVisible('.resolution-summary-container .title .star'),
	addResolutionNote: clickable('.resolution-summary-button'),
	editResolutionNote: clickable('.resolution-summary-card-btn.edit-summary'),
	deleteResolutionNote: clickable('.resolution-summary-card-btn.delete-summary'),
	cancelResolutionNote: clickable('.freddy-summary-footer .btn-secondary'),
	saveResolutionNote: clickable('.freddy-summary-footer .btn-primary'),
	confirmResolutionDeleteNote: clickable('.delete-resolution-summary-confirm-modal .btn-danger'),

	fillResolutionNote: fillable('.resolution-summary-editor-body .froala-editor-container .fr-element'),
	fillReason: fillable('textarea.reason-not-listed-field'),
	resolutionFeedbackBtnVisible: isVisible('.resolution-feedback-btns'),
	clickUpvote: clickable('[data-test-id="fs-feedback-upvote"]'),
	clickDownvote: clickable('[data-test-id="fs-feedback-downvote"]'),
	clickFeedbackOption: clickable('[data-test-field-name]:first-of-type input[type="checkbox"]'),
	clickCustomOption: clickable('[data-test-field-name="reason_not_listed"] input[type="checkbox"]'),
	clickFeedbackSubmit: clickable('[data-test-id="submit-button"]'),
	clickOutside: clickable('.freddy-summary-footer'),
	isThankYouBannerVisible: isVisible('[data-test-id="thankyou-message-banner"]'),
	isPopoverVisible: isVisible('.downvote-reasons-popover')
});
