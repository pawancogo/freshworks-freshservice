import DS from 'ember-data';
import { validator, buildValidations } from 'ember-cp-validations';
import { fragmentArray } from 'ember-data-model-fragments/attributes';
import { A } from '@ember/array';

const { Model, attr } = DS;

const Validations = buildValidations({
	title: {
    validators: [
      validator('presence', true),
      validator('format', {
        regex: /^[\p{L}\p{M}\p{Nd}_\s]+$/u,
        messageKey: 'fs.business_objects.errors.invalid_character'
      })
    ]
  }
});

/**
 Business Object Model

 @module Models
 @public
 */
export default Model.extend(Validations,{
	/**
	 * @description: Name of the Business Object
	 */
	title: attr('string'),
	/**
	 * @description: Description of the Business Object
	 */
	description: attr('string'),
	/**
	* @description: For formOptions
	*/
	formOptions: attr('raw'),
	/**
	 * @description: Fields associated with the respective business object
	 */
	fields: fragmentArray('fragments/business-object/field'),
	/**
	 * @description: Count to display the records configured in a business object
	 */
	recordsCount: attr(),
	/**
	 * @description: Records associated with the respective fields
	 */
	records: attr('raw', {
		defaultValue() {
			return A([])
		}
	})
});
