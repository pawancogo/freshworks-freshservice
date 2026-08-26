import { clickable, create, isVisible, text } from 'ember-cli-page-object';

const SELECTORS = {
	FEEDBACK_BTN: '.feedback-widget-btn',
	FEEDBACK_WIDGET_WRAP: '.feedback-widget-wrap',
	FEEDBACK_HEADER: '[data-test-id="feedback-header"]',
	CANCEL_BTN: '[data-test-id="feedback-cancel-btn"]',
	SUBMIT_BTN: '[data-test-id="feedback-submit-btn"]',
	CHARACTER_COUNTER: '[data-test-id="feedback-character-counter"]',
	FEEDBACK_SENT: '.feedback-sent',
};

export default create({
	feedbackButton: {
		isVisible: isVisible(SELECTORS.FEEDBACK_BTN),
		click: clickable(SELECTORS.FEEDBACK_BTN),
	},
	widget: {
		isVisible: isVisible(SELECTORS.FEEDBACK_WIDGET_WRAP),
		header: text(SELECTORS.FEEDBACK_HEADER),
		characterCounter: text(SELECTORS.CHARACTER_COUNTER),
		isCharacterCounterVisible: isVisible(SELECTORS.CHARACTER_COUNTER),
		isSuccessStateVisible: isVisible(SELECTORS.FEEDBACK_SENT),
		cancel: clickable(SELECTORS.CANCEL_BTN),
		submit: clickable(SELECTORS.SUBMIT_BTN),
	},
});
