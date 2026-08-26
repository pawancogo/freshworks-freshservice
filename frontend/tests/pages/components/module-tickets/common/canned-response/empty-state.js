import { clickable, create, isVisible } from "ember-cli-page-object";

export default create({
		scope: '[data-test-id="empty-state"]',
		imageVisible: isVisible('img'),
		descriptionVisible: isVisible('[data-test-id="no-tickets"]'),
		newResponseButtonVisible: isVisible('[data-test-id="new-response"]'),
		clickNewResponseButton: clickable('[data-test-id="new-response"]')
});
