import { attribute, create } from 'ember-cli-page-object';

export default create({
	scope: '.itom-ams-mon-tool .page-layout-content',
	customPayloadMapping: {
		scope: '.custom-payload-mapping',
		reactComponent: {
			scope: '#react-alert-payload-mapping'
		},
		shimmer: {
			scope: '.custom-payload-mapping-shimmer-container'
		}
	},
	footer: {
		scope: '#ams-mon-tools-show-footer',
		save: {
			scope: '[data-test-id="rule-save-button"]',
			isDisabled: attribute('disabled')
		},
	}
});
