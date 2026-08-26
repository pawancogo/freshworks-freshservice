import attr from 'ember-data/attr';
import Fragment from 'ember-data-model-fragments/fragment';
import Copyable from 'ember-data-copyable';
import { fragment } from 'ember-data-model-fragments/attributes';
import { alias } from '@ember/object/computed';
import { A } from '@ember/array';
import { validator, buildValidations } from 'ember-cp-validations';

/**
 Business Object Field Model

 @description: This model represents the structure of the field associated with a business object
 @module Models
 @public
 */

const Validations = buildValidations({
  label: {
    validators: [
      validator('presence', {
        presence: true,
        messageKey: 'fs.validation.field_required'
      }),
      validator('format', {
        regex: /^[\p{L}\p{M}\p{Nd}_\s]+$/u,
        messageKey: 'fs.business_objects.errors.invalid_character'
      })
    ]
  },

	type: validator('presence', {
		presence: true,
		messageKey: 'fs.validation.field_required'
	})
});

export default Fragment.extend(Validations, Copyable, {
  /**
   * @description: Unique Identifier of the respective field
   */
   _id: attr(),
  /**
   * @description: Label of the field
   */
  label: attr('string'),
  /**
   * @description: Name of the field
   */
  name: attr('string'),
  /**
   * @description: Attribute to check for the required property of a field
   */
  required: attr('boolean', {
    defaultValue: true
  }),
  /**
   * @description: Type of the field
   * @supported types: Text, Numeric, Date, Dropdown, Lookup
   */
  type: attr(),
  /**
   * @description: Options associated to the field
   *               if the type is either dropdown or lookup
   */
  field_options: fragment('fragments/business-object/field-properties',{
    defaultValue: {
      fieldId: null,
      sourceId: null
    }
  }),
  /**
   * @description: Attribute to decide if the field is editable
   */
  editable: attr('boolean', {
    defaultValue: true
  }),
  /**
   * @description: Attribute to decide if the field is visible to the user
   */
  visible:  attr('boolean', {
    defaultValue: true
  }),
  /**
   * @description: Attribute to check if the field is deleted
   */
  deleted:  attr('boolean', {
    defaultValue: false
  }),
  /**
   * @description: Additional attribute for the purpose of saving it in LEGO
   */
  link: attr(),
  /**
   * @description: Placeholder for the field
   */
  placeholder: attr(),
  /**
   * @description: Entity id for the custom/native object
   */
  related_entity_id: attr('number'),
  /**
   * @description: Relationship name of the lookup field
   */
  relationship_name: attr('string'),
  /**
   * @description: Reverse relationship name of the lookup field
   */
  child_relationship_name: attr('string'),
  /**
   * @description: Choices of the field if the field is dropdown or dependent dropdown
   */
  choices: attr('raw', {
    defaultValue() {
      return A([])
    }
  }),
  /**
   * @description: Attribute to store additional information about the field
   */
  hint: attr(),
  /**
   * @description: Attribute to decide if the field is filterable
   */
  filterable: attr('boolean', {
    defaultValue: true
  }),
  /**
   * @description: Attribute to decide if the field is searchable
   */
  searchable: attr('boolean', {
    defaultValue: false
  }),
  /**
   * @description: Attribute to check if the field's
   *               reference has been deleted from the form-serv
   */
  removed: attr('boolean'),
  /**
   * @description: Alias of field_options
   */
  fieldOptions: alias('field_options'),
  /**
   * @description: For SECTION fields, we can have subfields inside it
   */
  fields: attr('raw', {
    defaultValue() {
      return A([])
    }
  })
});
