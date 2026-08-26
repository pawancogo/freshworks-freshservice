import {
	create, isVisible, text, clickable, property
} from 'ember-cli-page-object';

const SELECTORS = {
	ADD_WORKSPACE_BUTTON: '[data-test-id="add-new-ws-button"]',
	ADD_WORKSPACE_DIV: '[data-test-id="add-new-ws-wrapper"]'
}

export default create({
	addWorkspaceButton: {
		scope: SELECTORS.ADD_WORKSPACE_BUTTON,
		isVisible: isVisible(),
		click: clickable(),
		isDisabled: property('disabled'),
		hover: () => {
			const element = document.querySelector(SELECTORS.ADD_WORKSPACE_DIV);
			const event = new MouseEvent('mouseenter', {
				bubbles: true,
				cancelable: true
			});
			element.dispatchEvent(event);
		},
	}
});
