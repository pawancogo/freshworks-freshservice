import { attr } from '@ember-data/model';
import { buildValidations, validator } from 'ember-cp-validations';
import Fragment from 'ember-data-model-fragments/fragment';

const Validations = buildValidations({
	property: validator('presence', true),
	operator: validator('presence', true),
	value: [
		validator('presence', {
			presence: true,
			message: "fs.validation.field_required"
		}),
		validator('severity-rule-validator',{
			message: "fs.validation.field_required"
		}),
		validator('additional-info-rule-validator',{
			message: "fs.validation.field_required"
		})
	]
});

export default class Condition extends Fragment.extend(Validations) {
	/**
	 * @description: Property field
	 * @type: String
	 */
	@attr('string') property;

	/**
	 * @description: Operator field
	 * @type: String
	 */
	@attr('string') operator;

	/**
	 * @description: Value field
	 */
	@attr() value;
}
