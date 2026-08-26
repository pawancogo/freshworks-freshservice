import { create, isVisible, hasClass } from 'ember-cli-page-object';

const SELECTORS = {
	ARTICLE_TEMPLATES_NAV_LINK: '[data-test-id="goto-article-templates-page"]',
	ADD_NEW_BUTTON: '[data-test-id="add-new-button"]',
	DROPDOWN_WRAPPER: '#solution-modules-dropdown-wrapper',
	REACT_CONTENT_WRAPPER: '[data-test-id="react-content-wrapper"]',
	ARTICLE_TEMPLATES_LIST: '#article-templates-list'
};

export default create({
	navigation: {
		scope: SELECTORS.ARTICLE_TEMPLATES_NAV_LINK,
		exists: isVisible()
	},

	addNewButton: {
		scope: SELECTORS.ADD_NEW_BUTTON,
		exists: isVisible()
	},

	dropdownWrapper: {
		scope: SELECTORS.DROPDOWN_WRAPPER,
		exists: isVisible(),
		hasContentClass: hasClass('has-content')
	},

	reactContentWrapper: {
		scope: SELECTORS.REACT_CONTENT_WRAPPER,
		exists: isVisible()
	},

	articleTemplatesList: {
		scope: SELECTORS.ARTICLE_TEMPLATES_LIST,
		exists: isVisible()
	}
});
