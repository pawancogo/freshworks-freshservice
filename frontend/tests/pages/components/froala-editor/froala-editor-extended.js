import { create, isVisible, clickable, text, fillable, triggerable, collection, count, hasClass } from 'ember-cli-page-object';
import { getInFroalaEditor, fillInFroalaEditor } from 'ember-froala-editor/test-support';

const EDITOR_SELECTOR = '.fr-box',
	EDITOR_CONTENT_SELECTOR = '.fr-box [contenteditable]';

export default create({
	editorSelector: EDITOR_CONTENT_SELECTOR,
	hasFroalaEditor: isVisible('.fr-box'),
	hasCannedResponseButton: isVisible('[data-cmd="insertCannedResponse"]'),
	openCannedResponseModal: clickable('[data-cmd="insertCannedResponse"]'),
	hasCannedResponseModal: isVisible('.froala-canned-response-modal'),
	insertCannedResponseContent: clickable('.insert-canned-response'),
	closeCannedResponseModal: clickable('.froala-canned-response-modal [data-test-id="ember-modal-close"]'),
	hasRecentCannedResponses: isVisible('.recent-response'),
	toggleSelectedCannedResponse: clickable('.froala-canned-response-modal .ui-accordion-header'),
	selectedCannedResponseContent: collection('.froala-canned-response-modal .accordion-panel', {
		content: text('.ui-accordion-panel-content')
	}),
	hasCodeInsertToolbarItem: isVisible('[data-cmd="codeInsert"]'),
	openCodeInsertModal: clickable('[data-cmd="codeInsert"]'),
	hasCodeInsertModal: isVisible('.froala-insert-code-modal'),
	closeCodeInsertModal: clickable('.froala-insert-code-modal .froala-cancel-code-insert'),
	enterCode: fillable('.froala-insert-code-modal .ember-text-area'),
	saveCodetoEditor: clickable('.froala-insert-code-modal .froala-submit-code-insert'),
	highlightedContent: text('[rel="highlighter"]'),
	clickHightedCodeFromEditor: clickable('[rel="highlighter"]'),
	deleteSelectedCodeFromEditor: clickable('.froala-insert-code-modal .froala-delete-code-insert'),
	hasHightedCodeFromEditor: isVisible('[rel="highlighter"]'),
	fillCannedResponseSearch: fillable('.canned-response-search .search-item-input'),
	hasRecentCannedResponseItemsCount: count('.froala-canned-response-modal .ui-accordion-item'),
	hasCannedResponseItems: isVisible('.froala-canned-response-modal .ui-accordion-item'),
	searchCannedResponse: triggerable('keyup', '.canned-response-search .search-item-input', { eventProperties: { keyCode: 13 } }),
	folderDropdownTrigger: clickable('.canned-response-folder .ember-power-select-trigger'),
	actionChoiceSelectFromFolderDropdown: collection('.canned-response-folder .ember-power-select-option'),
	selectFolderText: text('.canned-response-folder .ember-power-select-selected-item'),
	hasEmptyCannedResponses: isVisible('.empty-state'),
	newCannedResponse: clickable('.empty-state #new-response'),
	newCannedResponseFromHeader: clickable('.canned-responses-header .btn-link'),
	hasForcedLightThemeClass: hasClass('forced-light-theme', EDITOR_SELECTOR),
	hasTableInsertToolbarItem: isVisible('[data-cmd="insertTable"]'),
	openTableInsertModal: clickable('[data-cmd="insertTable"]'),
	clickTableDimension: clickable('.fr-table-cell[data-row="3"][data-col="3"]'),
	table: {
		scope: '.fr-element table',
		isVisible: isVisible(),
		cells: collection('td'),
		fifthCell: {
			scope: 'tr:nth-child(2) td:nth-child(2)',
			click: clickable(),
			fillText: fillable(),
			text: text(),
			html: () => {
				return document.querySelector('.fr-element table tr:nth-child(2) td:nth-child(2)').innerHTML.trim()
			}
		}
	},

	get editorContent() {
		return getInFroalaEditor(EDITOR_SELECTOR);
	},

	fillInEditor(content) {
		return fillInFroalaEditor(EDITOR_SELECTOR, content);
	}
});
