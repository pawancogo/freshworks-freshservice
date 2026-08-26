import {
  create, collection, isVisible, clickable, property, text
} from 'ember-cli-page-object';

const SELECTORS = {
	'APP_INSTALL_PAGE': '[data-test-id="app-install-page"]',
	'TITLE_BADGE': '[data-test-id="app-title-badge"]',
	'INSTALL_BUTTON': '[data-test-id="app-install-button"]',
	'SCREENSHOTS_LIST': '[data-test-id="app-screenshots-list"]',
	'IN_PROGRESS_MSG': '[data-test-id="in-progress-msg"]'
}

export default create({
	scope: SELECTORS.APP_INSTALL_PAGE,
	isVisible: isVisible(),
	titleBadge: {
		scope: SELECTORS.TITLE_BADGE,
		isVisible: isVisible(),
		text: text(),
		class: property('class')
	},
	installButton:{
		scope: SELECTORS.INSTALL_BUTTON,
		text: text(),
		click: clickable(),
		isDisabled: property('disabled')
	},
	screenshots:{
		scope: SELECTORS.SCREENSHOTS_LIST,
		isVisible: isVisible(),
		children: collection('img')
	},
	inProgressMsgText: text(SELECTORS.IN_PROGRESS_MSG) 
});
