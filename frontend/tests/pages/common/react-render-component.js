import { create, isVisible } from 'ember-cli-page-object';

const SELECTORS = {
	wrapper: '[data-test-id="react-content-wrapper"]'
}

export default create({
	SELECTORS: SELECTORS,
	renderWrapperPresent: isVisible(SELECTORS.wrapper)
});
