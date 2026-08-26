import { collection } from 'ember-cli-page-object';

const CONDITION_FIELD = {
	propertyField:
		'[data-test-field-name="property"] .ember-basic-dropdown .ember-power-select-trigger',
	operatorField:
		'[data-test-field-name="operator"] .ember-basic-dropdown .ember-power-select-trigger',
	valueField:
		'[data-test-field-name="value"] .ember-basic-dropdown .ember-power-select-trigger',
};

const CONDITION_DEPENDENT_FIELD = {
	dependentField: {
		dropdownTrigger:
			'.value-dependent-fields .ember-basic-dropdown .ember-power-select-trigger',
		subCategory: {
			dropdownTrigger:
				'[data-test-field-name="sub_category"] .ember-basic-dropdown .ember-power-select-trigger',
		},
	},
};

export default {
	conditionContainer: {
		scope: '.oncall-ep-show-conditions-section',
		matchCondition: {
			scope: '.condition-type-radio',
			conditionValue: collection('[data-test-field-name="conditionType"]', {
				input: {
					scope: 'input',
				},
			}),
		},
		ruleContainer: {
			scope: '.rule-container-conditions',
			addConditionBtn: {
				scope: '[data-test-id="add-condition"]',
			},
			ruleRows: {
				scope: '.rule-rows',
				conditionFieldsContainer: collection('.rule-row', {
					deleteConditionBtn: {
						scope: '.btn-delete-condition',
					},
					...CONDITION_FIELD,
					...CONDITION_DEPENDENT_FIELD,
				}),
			},
			error: {
				scope: '.form-field--errors',
			},
		},
	},
};
