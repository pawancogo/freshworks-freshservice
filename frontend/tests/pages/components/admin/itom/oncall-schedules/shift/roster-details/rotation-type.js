import { text, collection } from 'ember-cli-page-object';

export default {
	rotationTypeField: {
		scope: '[data-test-field-name="rotationType"]',
		dropdown: {
			scope: '[data-test-field-name="rotationType"] .ember-basic-dropdown .ember-power-select-trigger'
		},
		types: collection('.ember-basic-dropdown-content-wormhole-origin .ember-basic-dropdown-content .ember-power-select-option')
	},
	hintText: text('.hint-text'),
	subRotationTypeField: {
		scope: '[data-test-id="sub-rotation-fields"]',
		week: {
			scope: '[data-test-field-name="handOffDay"]'
		},
		month: {
			scope: '.roster-monthly-rotation-type'
		},
		custom: {
			scope: '.roster-custom-rotation-length',
			input: {
				scope: 'input'
			}
		},
		customRotationType: {
			scope: '[data-test-field-name="customRotationType"]',
			dropdown: {
				scope: '[data-test-field-name="customRotationType"] .ember-basic-dropdown .ember-power-select-trigger'
			},
			types: collection('.ember-basic-dropdown-content-wormhole-origin .ember-basic-dropdown-content .ember-power-select-option'),
		}
	},
	restrictionTypeField: {
		scope: '[data-test-field-name="shiftRestrictionType"]',
		dropdown: {
			scope: '[data-test-field-name="shiftRestrictionType"] .ember-basic-dropdown .ember-power-select-trigger'
		},
		types: collection('.ember-basic-dropdown-content-wormhole-origin .ember-basic-dropdown-content .ember-power-select-option'),
	},
	rotationDetails: {
		shiftTimes: collection('.shift-times', {
			deleteTimeBtn: {
				scope: '.shift-time-delete-btn .btn'
			},
			endTimeDropdown: {
				scope: '[data-test-field-name="endTime"] .ember-power-select-trigger'
			},
			times: collection('[data-test-field-name="endTime"] .ember-basic-dropdown-content-wormhole-origin .ember-basic-dropdown-content .ember-power-select-option'),
		}),
		customShiftTimeError: {
			scope: '.custom-shift-error'
		},
		addTimeBtn: {
			scope: '.add-new-shift-time [data-test-id="add-shift-time-btn"]'
		},
		businessHour: {
			scope: '.business-hour-restriction-type',
			label: text('label')
		}
	}
}