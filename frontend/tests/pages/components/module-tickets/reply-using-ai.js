import { clickable, create, hasClass, isVisible, text, triggerable } from 'ember-cli-page-object';

const CLASSES = {
	REPLY_USING_AI_BUTTON: '.reply-using-ai-button',
	BLUE_BAR_BUTTON: '.reply-using-ai-button.blue-bar-btn',
	FREDDY_ICON: '.freddy-icon',
	DROPDOWN: '.reply-using-ai-dropdown',
	OPTIONS: '.reply-using-ai-option',
	TOOLTIP: '.reply-using-ai-option-tooltip'
};

const DROPDOWN_OPTION_PROPERTIES = {
	visible: isVisible(),
	click: clickable(),
	isDisabled: hasClass('disabled'),
	tooltipContainer: {
		scope: '.tooltip-container',
		hover: triggerable('mouseenter')
	},
	tooltip: {
		scope: CLASSES.TOOLTIP,
		visible: isVisible(),
		text: text()
	}
};

export default create({
	REPLY_USING_AI: {
		scope: '[data-test-id="reply-using-ai"]',
		visible: isVisible()
	},
	blueBarButton: {
		scope: CLASSES.BLUE_BAR_BUTTON,
		click: clickable(),
		text: text(),
		visible: isVisible()
	},
	button: {
		scope: CLASSES.REPLY_USING_AI_BUTTON,
		click: clickable(),
		text: text(),
		visible: isVisible()
	},
	freddyIcon: {
		scope: CLASSES.FREDDY_ICON,
		visible: isVisible()
	},
	responseIcon: {
		scope: CLASSES.RESPONSE_ICON,
		visible: isVisible()
	},
	dropdown: {
		scope: CLASSES.DROPDOWN,
		isOpen: isVisible(),
		options: {
			suggestSteps: {
				scope: '.suggest-resolution-steps',
				...DROPDOWN_OPTION_PROPERTIES
			},
			acknowledge: {
				scope: '.acknowledge',
				...DROPDOWN_OPTION_PROPERTIES
			},
			requestInfo: {
				scope: '.request-info',
				...DROPDOWN_OPTION_PROPERTIES
			},
			requestConfirmation: {
				scope: '.request-confirmation',
				...DROPDOWN_OPTION_PROPERTIES
			},
			followUp: {
				scope: '.follow-up',
				...DROPDOWN_OPTION_PROPERTIES
			}
		}
	}
});
