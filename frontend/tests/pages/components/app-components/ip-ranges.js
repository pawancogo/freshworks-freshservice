import {
  collection,
	property,
	attribute,
} from 'ember-cli-page-object';

export default {
  scope: '.ip-ranges-section',
	header: {
		scope: '.ip-ranges-header'
	},
	ipRangeRows: collection('[data-test-id="ip-ranges-row-wrapper"]', {
		ipRangeRow:  {
			scope: '.rule-row.ip-ranges-row',
			delete: {
				scope: '.btn-delete-condition',
				disabled: attribute('disabled')
			},
			startIPInputField: {
				scope: '[data-test-field-name="start"] .form-field--control',
				placeholder: property('placeholder')
			},
			endIPInputField: {
				scope: '[data-test-field-name="end"] .form-field--control',
				placeholder: property('placeholder')
			},
		},
		errorMessage: {
			scope: '.form-field--errors'
		}
	}),
	addNewIPRangeButton: {
		scope: '[data-test-id="add-condition"]',
		addIcon: {
			scope: 'svg'
		},
		disabled: attribute('disabled')
	},
};
