import {
  create, isVisible, fillable, clickable, text, triggerable
} from 'ember-cli-page-object';

const SELECTORS = {
	'ARTICLE_GENERATOR': '[data-test-id="articleGeneratorContainer"]',
	'PROMPT_WITH_TEXT': '[data-test-id="promptWithText"]',
	'GENERATOR_LOADER': '[data-test-id="articleGenerationLoader"]',
	'MULTILINE_INPUT': '.prompt-container textarea',
	'MULTILINE_ERROR': '.error-text',
	'SEARCH_INPUT_BUTTON' : '.search-btn',
	'CLEAR_INPUT_BUTTON': '.clear-btn',
	'OVERWRITE_MODAL': '[data-test-id="ui-modal-body"]',
	'OVERWRITE_MODAL_SUBMIT': '[data-test-id="modal-submit"]'
}

export default create({
	generator:{
		scope: SELECTORS.ARTICLE_GENERATOR,
		isVisible: isVisible(),
		promptWithText: {
			scope: SELECTORS.PROMPT_WITH_TEXT,
			isVisible: isVisible(),
			fillInput: fillable(SELECTORS.MULTILINE_INPUT),
			clickSearchButton: clickable(SELECTORS.SEARCH_INPUT_BUTTON),
			clickClearButton: clickable(SELECTORS.CLEAR_INPUT_BUTTON),
			isErrorVisible: isVisible(SELECTORS.MULTILINE_ERROR),
			errorText: text(SELECTORS.MULTILINE_ERROR)
		},
		loader:{
			scope: SELECTORS.GENERATOR_LOADER,
			isVisible: isVisible()
		},
	},
	isOverwriteModalVisible: isVisible(SELECTORS.OVERWRITE_MODAL),
	submitOverwriteModal: clickable(SELECTORS.OVERWRITE_MODAL_SUBMIT),
	triggerPageUnload: triggerable('beforeunload', '')

});
