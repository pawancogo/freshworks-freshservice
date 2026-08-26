import { create, text } from 'ember-cli-page-object';

const communicationPreviewModal = create({
	scope: '[data-test-id="communication-preview-container"]',
	noteType: {
		chooseNoteType:
			'[data-test-field-name="change-note-type"] .note-type-dropdown',

		selectedNoteType: text(
			'[data-test-field-name="change-note-type"] .note-type-dropdown .note-type-label'
		),
	},
	downloadCommunicationLink: {
		scope: '[data-test-id="download-communication-link"]',
	},
	previewContent: text('[data-test-id="preview-content"]'),
});

export { communicationPreviewModal };
