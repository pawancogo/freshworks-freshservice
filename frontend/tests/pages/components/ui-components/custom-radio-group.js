import {
  collection,
	attribute,
	property
} from 'ember-cli-page-object';

export default {
  scope: '.radio-group.form-field',
	label: {
		scope: '.control-label.form-field--label'
	},
	radioFields: collection('.custom-radio-group .custom-radio-field-wrapper', {
		input: {
			scope: '.radio-field .form-field--control',
			checked: property('checked')
		},
		label: {
			scope: '.radio-field .form-field--label'
		},
		selectedIcon: {
			scope: '.custom-radio-field-selected-icon',
			name: attribute('data-test-icon')
		}
	}),
	hint: {
		scope: '.formserv-tooltip-text'
	},
	error: {
		scope: '.form-field--errors'
	}
};
