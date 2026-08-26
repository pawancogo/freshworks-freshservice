import { create, isVisible, clickable, triggerable, hasClass, attribute } from "ember-cli-page-object";

export default create({
	popoverContainer: {
		scope: '.feedback-popover-test-container',
		hover: triggerable('mouseenter'),
		click: clickable(),
	},
	popover: {
		scope: '.feedback-popover',
		hidden: attribute('aria-hidden'),
	},
	popoverContent: {
		scope: '[data-test-id="feedback-popover-content"]',
		mouseLeave: triggerable('mouseleave'),
	},
	upvoteButton: {
		scope: '.fs-feedback-upvote',
		click: clickable(),
		isVisible: isVisible(),
	},
	downvoteButton: {
		scope: '.fs-feedback-downvote',
		click: clickable(),
		isVisible: isVisible(),
	},
	thankYouBanner: {
		scope: '[data-test-id="thankyou-message-banner"]',
		isVisible: isVisible(),
	},
	downvoteReasonsContainer: {
		scope: '.downvote-reasons-container',
		isVisible: isVisible(),
	},
	downvoteReasons: {
		partlyAccurate: {
			scope: '[data-test-field-name="partly_accurate"]',
			checkBox: {
				scope: 'input',
				click: clickable(),
			}
		},
		totallyInaccurate: {
			scope: '[data-test-field-name="totally_inaccurate"]',
			checkBox: {
				scope: 'input',
				click: clickable(),
			}
		},
		reasonNotListed: {
			scope: '[data-test-field-name="reason_not_listed"]',
			checkBox: {
				scope: 'input',
				click: clickable(),
			}
		},
	},
	submitButton: {
		scope: '.downvote-reasons-container [data-test-id="submit-button"]',
		click: clickable(),
		isVisible: isVisible(),
		isDisabled: hasClass('disabled'),
	},
});
