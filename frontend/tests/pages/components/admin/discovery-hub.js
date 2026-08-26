import {
	create,
	isVisible,
	collection,
	clickable,
	isPresent,
	text,
	fillable
} from 'ember-cli-page-object';

const selectors = {
	basicCardConfigureBtn: '[data-test-id=plan-basic] .configure-btn',
    advancedCardConfigureBtn: '[data-test-id=plan-advanced] .configure-btn',
	basicCardBadge: '[data-test-id="ember-badge-white"]',
	advancedCardBadge: '[data-test-id="ember-badge-info"]',
	cloudDiscoveryTab: '[data-test-id="cloudDiscovery-tab"]',
	saasDiscoveryTab: '[data-test-id="sassDiscovery-tab"]',
	stepsToConfigure: {
		cont: '.discovery-hub-steps-configure',
		stepperProgress: '.discovery-hub-steps-configure .stepper-progress-box',
		stepperProgressLabel: '.stepper-label',
		inProgressStepperIcon: '.stepper-inprogress-icon',
		completedStepperIcon: '.stepper-completed-icon',
		download: '[data-test-id=download-btn]',
		nextPage: '.discovery-hub-steps-configure [data-test-id=next-page]',
		prevPage: '.discovery-hub-steps-configure [data-test-id=prev-page]',
		close: '.discovery-hub-steps-configure [data-test-id="ember-modal-close"]',
		stepperTitle: '.step-detail h4'
	},

	getInTouch: {
		cont: '.discovery-hub-get-in-touch-modal',
		textArea: '[data-test-id="get-in-touch-response"]',
		submitBtn: '.discovery-hub-get-in-touch-modal [data-test-id="modal-submit"]'
	}
};

export default create({
    advancedCardConfigureBtn: clickable(selectors.advancedCardConfigureBtn),

    advancedCardConfigureBtnTxt: text(selectors.advancedCardConfigureBtn),

	isBasicCardBadgeVisible: isVisible(selectors.basicCardBadge),
	isAdvancedCardBadgeVisible: isVisible(selectors.advancedCardBadge),

	navToCloudDiscoveryTab: clickable(selectors.cloudDiscoveryTab),
	navTosaasDiscoveryTab: clickable(selectors.saasDiscoveryTab),

	stepsToConfigure: {
		isVisible: isVisible(selectors.stepsToConfigure.cont),
		stepperProgress: collection(selectors.stepsToConfigure.stepperProgress, {
			isCurrentInProgressStep: isPresent(selectors.stepsToConfigure.inProgressStepperIcon),
			isCurrentCompletedStep: isPresent(selectors.stepsToConfigure.completedStepperIcon),
		}),
		textStepperTitle: text(selectors.stepsToConfigure.stepperTitle),
		download: clickable(selectors.stepsToConfigure.download),
		nextPage: clickable(selectors.stepsToConfigure.nextPage),
		prevPage: clickable(selectors.stepsToConfigure.prevPage),
		close: clickable(selectors.stepsToConfigure.close)
	},

	getInTouch: {
		isVisible: isVisible(selectors.getInTouch.cont),
		fillData: fillable(selectors.getInTouch.textArea),
		submitResponse: clickable(selectors.getInTouch.submitBtn)
	}
});
