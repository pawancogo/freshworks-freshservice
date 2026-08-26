import { attr } from '@ember-data/model';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import Fragment from 'ember-data-model-fragments/fragment';

import { buildValidations, validator } from 'ember-cp-validations';

import { EP_NOTIFIER_TYPES } from 'freshservice/constants/admin/itom/escalation-policy-form';

const Validations = buildValidations({
	notifier: validator('presence', {
		presence: true,
		// eslint-disable-next-line ember/require-computed-macros, ember/require-computed-property-dependencies
		disabled: computed('model.notifier_type', function () {
			return this.model.isShiftRoster;
		}),
	}),
	notifier_type: validator('presence', {
		presence: true,
	}),
	roster_type: validator('presence', {
		presence: true,
		// eslint-disable-next-line ember/require-computed-macros, ember/require-computed-property-dependencies
		disabled: computed('model.notifier_type', function () {
			return !this.model.isShiftRoster;
		}),
	}),
});

export default class EscalationPolicyPathNotifierFragment extends Fragment.extend(Validations) {

	@attr('raw', { defaultValue() { return null; } }) notifier;
	@attr('number') notifier_type;
	@attr('number', { defaultValue() { return null; }}) roster_type;

	/**
	 * This is suppress the warning. After @each in validation we should not have multiple child attr.
	 * Ex:
	 * *.@each.validations.isValid - Warning
	 * *.@each.isValidationsValid - OK
	 */
	get isValidationsValid() {
		return this.validations.isValid;
	}

	get isShiftRoster() {
		return this.notifier_type === EP_NOTIFIER_TYPES.SHIFT_ROSTER;
	}
}
