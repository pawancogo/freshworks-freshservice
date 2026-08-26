import { create, isVisible, text, clickable } from 'ember-cli-page-object';

export default create({
	notificationBanner: {
		scope: '[data-test-id="notification-banner"]',
		isVisible: isVisible(),
		notificationText: {
			scope: '[data-test-id="notification-text"]',
			isVisible: isVisible(),
			text: text(),
		},
		viewInsightsLink: {
			scope: '[data-test-id="view-insights-link"]',
			isVisible: isVisible(),
			text: text(),
		},

		close: {
			scope: '[data-test-id="close-button"]',
			click: clickable(),
		},
	},
});
