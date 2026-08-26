import {
	create,
	text,
	clickable,
	attribute,
	isPresent,
	fillable,
	collection,
} from 'ember-cli-page-object';

// Selectors
const SELECTORS = {
	TITLE: "[data-test-id='page-title']",
	CARD: '.card-img-details',
	DOMAIN: '.status-page-url-info a',
	FEEDBACK_BTN: '.feedback-widget-btn',
	SUBMIT_FEEDBACK: "[data-test-id='feedback-submit-btn']",
	MESSAGE_BOX: '.feedback-msg-box textarea',
	SUCCESS_MESSAGE: '[data-test-id="success-message"]',
	CARD_NAME: '.card-details .title',
	CARD_LINK: 'a',
};

export default create({
	titleContent: text(SELECTORS.TITLE),
	domainText: text(SELECTORS.DOMAIN),
	clickFeedbackBtn: clickable(SELECTORS.FEEDBACK_BTN),
	hasDisabledSubmitBtn: attribute('disabled', SELECTORS.SUBMIT_FEEDBACK),
	fillMessage: fillable(SELECTORS.MESSAGE_BOX),
	clickSubmitBtn: clickable(SELECTORS.SUBMIT_FEEDBACK),
	successMessage: text(SELECTORS.SUCCESS_MESSAGE),
	cardsList: collection(SELECTORS.CARD, {
		name: text(SELECTORS.CARD_NAME),
		linkHref: attribute('href', SELECTORS.CARD_LINK),
		isReactLink: isPresent(`${SELECTORS.CARD_LINK}[data-pjax]`),
		modernTransition: attribute('data-modern-transition', SELECTORS.CARD_LINK),
		click: clickable(SELECTORS.CARD_LINK),
	}),
	emailSettingsSection: {
		scope: '.status-page-email-container',
		emailInfo: {
			scope: '.status-page-email-info',
		},
		link: {
			scope: '[data-test-id="email-settings-link"]',
			url: attribute('href'),
		},
	},
});
