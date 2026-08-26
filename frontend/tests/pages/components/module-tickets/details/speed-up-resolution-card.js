import { create, isVisible } from 'ember-cli-page-object';

export default create({
	scope: '[data-test-id="react-content-wrapper"]',
	resetScope: true,

	isVisible: isVisible(),
});
