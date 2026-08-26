import { create, clickable, isPresent, text } from 'ember-cli-page-object';

const SELECTORS = {
	CONTAINER: '[data-test-id="solutions-modal-right-pane"]',
	INSERT_URL_BTN: '[data-test-id="insert-url-btn"]',
	INSERT_CONTENT_BTN: '[data-test-id="insert-content-btn"]',
	SOLUTION_CONTENT: '[data-test-id="solution-content"]',
	SOLUTION_TITLE: '[data-test-id="solution-title"]'
};

export default create({
	scope: SELECTORS.CONTAINER,
	
	insertURLButton: {
		scope: SELECTORS.INSERT_URL_BTN,
		isPresent: isPresent(),
		click: clickable()
	},
	
	insertContentButton: {
		scope: SELECTORS.INSERT_CONTENT_BTN,
		isPresent: isPresent(),
		click: clickable()
	},
	
	solutionContent: {
		scope: SELECTORS.SOLUTION_CONTENT,
		isPresent: isPresent(),
		text: text()
	},
	
	solutionTitle: {
		scope: SELECTORS.SOLUTION_TITLE,
		isPresent: isPresent(),
		text: text()
	}
});

