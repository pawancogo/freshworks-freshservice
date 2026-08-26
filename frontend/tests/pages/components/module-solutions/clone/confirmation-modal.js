import {
	create, text, clickable, property, isVisible, attribute
} from 'ember-cli-page-object';

const SELECTORS = {
	'MODAL': '.article-clone-confirmation-modal',
	'TITLE': '.title',
	'BODY': '[data-test-id="ui-modal-body"]',
	'CLONE_TRANSLATIONS_CHECKBOX': '[data-test-id="clone-translations-checkbox"]',
	'CHECKBOX_INPUT': 'input[type="checkbox"]',
	'CONFIRM_BUTTON': '[data-test-id="modal-submit"]',
	'CANCEL_BUTTON': '[data-test-id="modal-cancel"]',
	'ORIGINAL_ARTICLE_LINK': '[data-test-id="original-article-link"]',
	'DONT_SHOW_AGAIN_CHECKBOX': '[data-test-id="dont-show-again-checkbox"]'
};

export default create({
	scope: SELECTORS.MODAL,
	isVisible: isVisible(),
	title: text(SELECTORS.TITLE),
	body: text(SELECTORS.BODY),
	checkbox: {
		scope: SELECTORS.CLONE_TRANSLATIONS_CHECKBOX,
		label: text('label'),
		input: {
			scope: SELECTORS.CHECKBOX_INPUT,
			isChecked: property('checked'),
			click: clickable()
		}
	},
	originalArticleLink: {
		scope: SELECTORS.ORIGINAL_ARTICLE_LINK,
		isVisible: isVisible(),
		href: attribute('href'),
		text: text()
	},
	dontShowAgainCheckbox: {
		scope: SELECTORS.DONT_SHOW_AGAIN_CHECKBOX,
		label: text('label'),
		input: {
			scope: SELECTORS.CHECKBOX_INPUT,
			isChecked: property('checked'),
			click: clickable()
		}
	},
	confirmButton: {
		scope: SELECTORS.CONFIRM_BUTTON,
		click: clickable()
	},
	cancelButton: {
		scope: SELECTORS.CANCEL_BUTTON,
		click: clickable(),
		isVisible: isVisible()
	}
});
