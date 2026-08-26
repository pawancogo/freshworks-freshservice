import { create, hasClass, text, isPresent, property, clickable, isVisible, collection } from 'ember-cli-page-object';

export default create({
	formWrapper: {
		scope: '[data-test-id="form-wrapper"]',
		hasClass: hasClass('ember-form')
	},
	formTitle: {
		scope: '[data-test-id="form-title"]',
		hasClass: hasClass('caption'),
		text: text()
	},
	formInfo: {
		scope: '[data-test-id="form-info"]',
		hasClass: hasClass('info'),
		text: text()
	},
	formNote: {
		scope: '[data-test-id="form-note"]',
		hasClass: hasClass('note'),
		text: text()
	},
	agentsRadioGroup: {
		scope: '[data-test-field-name="agents"].radio-group',
		isPresent: isPresent()
	},
	requestersRadioGroup: {
		scope: '[data-test-field-name="requesters"].radio-group',
		isPresent: isPresent()
	},
	agentsNoneRadio: {
		scope: '[data-test-field-name="agents"] [value="none"]',
		isChecked: property('checked')
	},
	agentsAllRadio: {
		scope: '[data-test-field-name="agents"] [value="all"]',
		isChecked: property('checked'),
		click: clickable()
	},
	agentGroupsRadio: {
		scope: '[data-test-field-name="agents"] [value="groups"]',
		click: clickable()
	},
	agentGroupsField: {
		scope: '[data-test-field-name="agentGroupData"]',
		isVisible: isVisible()
	},
	requestersNoneRadio: {
		scope: '[data-test-field-name="requesters"] [value="none"]',
		isChecked: property('checked')
	},
	requestersAllRadio: {
		scope: '[data-test-field-name="requesters"] [value="all"]',
		isChecked: property('checked'),
		click: clickable()
	},
	requesterGroupsRadio: {
		scope: '[data-test-field-name="requesters"] [value="groups"]',
		click: clickable()
	},
	requesterGroupsField: {
		scope: '[data-test-field-name="groupData"]',
		isVisible: isVisible(),
		dropdown: {
			scope: '.ember-basic-dropdown',
			selectedOption: {
				scope: '.ember-power-select-multiple-option'
			}
		},
	},
	departmentsField: {
		scope: '[data-test-field-name="departmentData"]',
		isVisible: isVisible()
	},
	proceedToChannelTab: clickable('[data-test-id="proceed-audience-tab-button"]'),
	contacts: {
		scope: '[data-test-field-name="requesters"].radio-group',
		label: {
			scope: 'legend .form-field--label',
		},
		options: collection('[data-test-field-name="requesters"].radio-field', {
			label: {
				scope: '.form-field--label'
			},
			input: {
				scope: '.contacts-radio-field-input',
				isChecked: property('checked')
			}
		})
	},
	specificClientsField: {
		scope: '.contacts-autocomplete-field [data-test-field-name="visibleToWorkspaces"]',
		label: {
			scope: '.form-field--label'
		},
		dropdown: {
			scope: '.ember-basic-dropdown',
			input: {
				scope: '.ember-power-select-trigger-multiple-input'
			},
			options: collection('.ember-power-select-option'),
			selectedOption: {
				scope: '.ember-power-select-multiple-option'
			}
		},
		validationError: {
			scope: '.form-field--errors',
		}
	}
});
