import {
	create, isVisible, clickable, property, collection
} from 'ember-cli-page-object';

const SELECTORS = {
	TOGGLE_WRAPPER: '[data-test-id="toggle-card-wrapper"]',
	INPUT_FIELD: '[data-test-id="toggle-input"]',
	TOGGLE_CARD: '[data-test-id="toggle-card"]',
	TITLE_DESCRIPTION: '[data-test-id="title-description"]',
	ADDITIONAL_CONTENT: '[data-test-id="additional-content"]'
}

export default create({
	toggleWrapper: collection(SELECTORS.TOGGLE_WRAPPER, {
		toggleCard: {
			scope: SELECTORS.TOGGLE_CARD,
			isVisible: isVisible(),
			click: clickable(),
			inputField: {
				scope: SELECTORS.INPUT_FIELD,
				isVisible: isVisible(),
				click: clickable(),
				isChecked: property('checked')
			},
			titleDescription: {
				scope: SELECTORS.TITLE_DESCRIPTION
			},
			additionalContent: {
				scope: SELECTORS.ADDITIONAL_CONTENT
			}
		}
	})
})