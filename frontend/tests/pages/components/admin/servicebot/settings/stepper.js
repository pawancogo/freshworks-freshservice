import { create, hasClass, text, collection, isVisible } from 'ember-cli-page-object';

export default create({
	modal: {
		scope: '.stepper-modal',
		isRendered: isVisible(),
	},
	steps: collection('.step-label', {
		isActive: hasClass('active-step'),
		stepText: text('.step-number'),
		stepName: text('.step-name'),
	}),
	content: {
		title: text('.content-title-text'),
	},
	header: {
		scope: '.stepper-header',
		isRendered: isVisible(),
	},
	nextButton: {
		scope: '.next-step-button',
	},
});
