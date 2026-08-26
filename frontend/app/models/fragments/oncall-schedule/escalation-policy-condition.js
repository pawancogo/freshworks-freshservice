import { inject as service } from '@ember/service';
import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import { fragmentOwner } from 'ember-data-model-fragments/attributes';
import { buildValidations, validator } from 'ember-cp-validations';

const Validations = buildValidations({
	property: validator('presence', { presence: true }),
	operator: validator('presence', { presence: true }),
	value: [
		validator('presence', { presence: true }),
		validator('length', { min: 1 }),
	],
});

export default class EscalationPolicyConditionFragment extends Fragment.extend(Validations) {

	@service('module-fields') moduleFieldsService;

	//TODO: Remove default value when other module fields are used in conditions
	@attr('string', { defaultValue: 'ticket' }) module;

	// Ticket fields priority, status, ...
	@attr('string') property;
	// is, not, contains, not contains,...
	@attr('number') operator;
	// Ticket field values
	@attr('raw', { defaultValue() { return []; } }) value;

	@fragmentOwner() escalation_policy;

	get moduleField() {
		return this.moduleFieldsService[`${this.module}FormFieldHash`]?.[this.property]
			|| this.moduleFieldsService[`${this.module}FormFields`]?.find(field => {
				return field?.nestedFields?.find( nestedField => nestedField?.name === this.property)
			});
	}

	get isNestedField() {
		return !!this.moduleField?.nestedFields;
	}

	get isSubField() {
		return this.isNestedField && this.moduleField?.nestedFields?.find(nestedField => nestedField?.name === this.property);
	}

	/**
	 * This is suppress the warning. After @each in validation we should not have multiple child attr.
	 * Ex:
	 * *.@each.validations.isValid - Warning
	 * *.@each.isValidationsValid - OK
	 */
	get isValidationsValid() {
		return this.validations.isValid;
	}
}
