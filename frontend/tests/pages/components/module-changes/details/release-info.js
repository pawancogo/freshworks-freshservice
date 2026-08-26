import { create, isVisible, fillable, clickable, text } from 'ember-cli-page-object';

export default create({
	isReleaseInfoSectionVisible: isVisible('.release-info-container'),
	fillDescription: fillable('.release-info-container [data-test-field-name="description"] .froala-editor-container .fr-element'),
	descriptionText: text('.release-info-container [data-test-id="planning-field-description"]'),
	isReviewFieldEmpty: isVisible('.release-info-container [data-test-id="empty-planning-field"]'),
	isReviewFieldEditorOpen: isVisible('.release-info-container [data-test-id="planning-field-form"]'),

	triggerReviewField: clickable('.release-info-container [data-test-id="empty-planning-field"] .btn-link'),
	triggerDeleteBtn: clickable('.release-info-container [data-test-id="delete-planning-field-btn"]'),
	triggerEditBtn: clickable('.release-info-container  [data-test-id="edit-planning-field-btn"]'),
	triggerSave: clickable('.release-info-container [data-test-id="planning-editor-save-btn"]'),

	confirmSubmitBtn: clickable('.ember-modal-dialog .ember-modal-footer [data-test-id="modal-submit"]'),

	statusText: text('.release-info-container .content-row-item-card .item--stats-detail .item--status .item--stats-value'),
	priorityText: text('.release-info-container .content-row-item-card .item--stats-detail .item--priority .priority-value'),
	releaseTypeText: text('.release-info-container .content-row-item-card .item--stats-detail .item--release-type .item--stats-value')
});
