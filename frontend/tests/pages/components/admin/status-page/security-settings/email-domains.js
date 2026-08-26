import {
	attribute,
	collection,
	create,
	property
} from 'ember-cli-page-object';

export default create({
	scope: '[data-test-id="ss-email-domains"]',
	title: {
		scope: '[data-test-id="ss-email-domains-title"]'
	},
	description: {
		scope: '[data-test-id="ss-email-domains-sub-title"]'
	},
	multiselect: {
		scope: '[data-test-id="textfeild-multiselect-container"]',
		input: {
			scope: '.fs-multiple-option-input',
			placeholder: attribute('placeholder')
		},
		pills: collection('[data-test-id="textfeild-multiselect-pill"]'),
		removeBtns: collection('[data-test-id="textfeild-multiselect-pill-close"]')
	},
	error: {
		scope: '[data-test-id="email-domains-error"]'
	},
	restrictionToggle: {
		scope: '[data-test-id="restrict_to_internal_users"]',
		title: {
			scope: '.switch-with-description-title'
		},
		description: {
			scope: '.switch-with-description-content-sub-title'
		},
		toggle: {
			scope: '.switch-with-description-switch input',
			enabled: property('checked')
		}
	}
});
