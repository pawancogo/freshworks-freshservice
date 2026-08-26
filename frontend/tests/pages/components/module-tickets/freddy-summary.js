import { create, isVisible, clickable, fillable, property, text } from 'ember-cli-page-object';

export default create({
	freddySummaryCardVisible: isVisible('.freddy-summary-card'),
	freddySummaryCardContent: text('.freddy-summary-card .card-content'),
	freddySummaryEditorVisible: isVisible('.freddy-summary-editor'),
	freddyTicketFooterVisible: isVisible('.ticket-summary-info-footer'),
	addToNoteButtonVisible: isVisible('.freddy-summary-card-conv-btn.add-note-btn'),
	quickAccessMenuVisible: isVisible('.freddy-summary-card-btn.conversations-wrapper-btn.quick-access-menu'),
	freddySummaryOutdatedVisible: isVisible('.freddy-outdated-summary-action'),
	freddySummaryOutdatedClickable: clickable('.freddy-outdated-summary-action'),
	quickAccessMenuClickable: clickable('.freddy-summary-card-btn.conversations-wrapper-btn.quick-access-menu'),
	addToNoteButtonClick: clickable('.freddy-summary-card-conv-btn.add-note-btn'),
	generateSummary: clickable('.freddy-animation-summary-btn'),
	saveSummary: clickable('.freddy-summary-editor .btn-primary'),
	cancelSummary: clickable('.freddy-summary-editor .btn-secondary'),
	editSummary: clickable('.freddy-summary-card-btn.edit-summary'),
	deleteSummary: clickable('.freddy-summary-card-btn.delete-summary'),

	confirmSummaryDelete: clickable('.delete-summary-confirm-modal .btn-danger'),
	fillSummary: fillable('.freddy-summary-editor-body .froala-editor-container .fr-element'),
	disabledSaveSummary: property('disabled', '.freddy-summary-editor .btn-primary'),
	viewMoreToggleVisible: isVisible('.freddy-summary-card .view-more-toggle')
});