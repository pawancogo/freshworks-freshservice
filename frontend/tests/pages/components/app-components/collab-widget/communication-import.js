import {
	create,
	text,
	collection,
	fillable,
	value,
	clickable,
} from 'ember-cli-page-object';

const communicationImportModal = create({
	scope: '.communication-import-slider.ember-modal-side',
	header: {
		scope: '[data-test-id="header-container"]',
		title: text('[data-test-id="header-title"]'),
		caption: text('[data-test-id="header-caption"]'),
	},
	notifyEmailsDropdown: {
		openDropdown: clickable(
			'[data-test-field-name="to-field"] .ember-basic-dropdown'
		),
		searchFillIn: fillable('.ember-power-select-trigger-multiple-input'),
		options: collection(
			'.ember-power-select-multiple-list .ember-power-select-option',
			{
				select: clickable(''),
			}
		),

		selectedFieldVal: text('li[data-selected-index="0"]'),
	},
	communicationMessageTitle: {
		scope: '[data-test-id="title-container"]',
		titleHeader: text('.title-header'),
		fillTitle: fillable('.froala-editor-container .fr-element'),
		titleValue: value('.froala-editor-container .fr-element'),
	},
	addNoteButton: {
		scope: '[data-test-id="add-note"]',
	},
	cancelButton: {
		scope: '[data-test-id="modal-cancel"]',
	},
});

export { communicationImportModal };
