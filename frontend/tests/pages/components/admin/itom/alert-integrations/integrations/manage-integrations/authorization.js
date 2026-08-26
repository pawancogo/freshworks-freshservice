import {
  create,
  isPresent,
  text
} from 'ember-cli-page-object';

export default create({
	scope: '[data-test-container="authorization"]',
	auhorizationContainer: {
		present: isPresent(),
	},
	authorizationTitle: {
		scope: '[data-test-title="authorization"]',
		text: text(),
		present: isPresent(),
	},
	authorizationHeader: {
		scope: ' .panel [data-test-content="auth-header"]',
		present: isPresent(),
		text: text(),
	},
	authorizationParam: {
		scope: ' .panel [data-test-content="auth-param"]',
		present: isPresent(),
		text: text(),
	},

	authorizationEmail: {
		scope: ' .panel [data-test-content="auth-email"]',
		present: isPresent(),
		text: text(),
	},
	selectAuthType: {
		scope: '[data-test-id="authorization-inputs"] .ember-power-select-trigger',
	},
	supportLink: {
		scope: '.support-link',
		present: isPresent(),
	},
});
