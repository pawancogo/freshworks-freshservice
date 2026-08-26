import { attribute, create, hasClass } from 'ember-cli-page-object';

export default create({
	scope: '.form-field-copy-wrapper',
	contentContainer: {
		scope: '.form-field-copy-box',
		content: {
			scope: '.form-field-copy-content',
		},
		isMultiLine: hasClass('multi-line'),
		copyButton: {
			scope: '.copy-btn',
			copyContent: attribute('data-clipboard-text'),
		},
	},
	label: {
		scope: '.form-field-copy-label',
	},
});
