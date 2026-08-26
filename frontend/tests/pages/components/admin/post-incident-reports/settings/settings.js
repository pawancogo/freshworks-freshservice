import { isPresent, property, create } from 'ember-cli-page-object';

export default create({
	settings: {
		scope: '[data-test-id="post-incident-report-settings"]',
		title: {
			scope: '[data-test-id="title"]',
		},
		description: {
			scope: '[data-test-id="description"]',
		},
		toggle: {
			scope: '.toggle-switch input',
			isEnabled: property('checked'),
			isPresent: isPresent(),
		},
	},
});
