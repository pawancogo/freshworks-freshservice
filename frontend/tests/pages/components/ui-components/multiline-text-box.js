import {
  create, fillable, hasClass, isVisible, triggerable, value, clickable, blurrable, property, text
} from 'ember-cli-page-object';

const SELECTORS = {
	'MULTILINE_TEXT_CONTAINER': '[data-test-id="multiLineTextContainer"]',
	'ACTION_BUTTONS': '[data-test-id="actionButtons"]',
	'SUBMIT_BUTTON': '[data-test-id="submitButton"]',
	'CLEAR_BUTTON': '[data-test-id="clearButton"]',
	'MULTILINE_INPUT': '[data-test-id="multilineInput"]',
	'LABEL_CONTAINER': '[data-test-id="labelContainer"]',
	'ERROR_TEXT': '[data-test-id="errorText"]'
}

export default create({
	scope: SELECTORS.MULTILINE_TEXT_CONTAINER,
	isVisible: isVisible(),
	multilineInput: {
		scope: SELECTORS.MULTILINE_INPUT,
		fillIn: fillable(),
		value: value(),
		blur: blurrable(),
		styles: property('style'),
		enter: triggerable('keydown', '', { eventProperties: { keyCode: 13 } })
	},
	actionButtons:{
		scope: SELECTORS.ACTION_BUTTONS,
		isDisplayed: hasClass('show-content'),
		submitButton:{
			scope: SELECTORS.SUBMIT_BUTTON,
			isVisible: isVisible()
		},
		clearButton:{
			scope: SELECTORS.CLEAR_BUTTON,
			isVisible: isVisible(),
			click: clickable()
		}
	},
	labelContainer:{
		scope: SELECTORS.LABEL_CONTAINER,
		isIconVisible: isVisible('svg')
	},
	errorText:{
		scope: SELECTORS.ERROR_TEXT,
		isVisible: isVisible(),
		text: text()
	}

});
