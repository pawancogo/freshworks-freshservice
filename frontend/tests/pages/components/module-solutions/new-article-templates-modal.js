import { create, isVisible } from 'ember-cli-page-object';

const SELECTORS = {
	REACT_WRAPPER: '#new-article-templates-modal',
};

export default create({
	isVisible: isVisible(SELECTORS.REACT_WRAPPER),
	reactWrapper: {
		scope: SELECTORS.REACT_WRAPPER,
		isVisible: isVisible(),
	},
});
