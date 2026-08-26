import Field from 'ember-dynamic-form/models/field';
import { get, computed } from '@ember/object';
import { attr, belongsTo, hasMany } from '@ember-data/model';
import {
	isPresent,
	isBlank
} from '@ember/utils';

export default Field.extend({
	domType: attr('string'),
	inputType: computed({
		get() {
			let fieldType = get(this, 'domType') === 'dropdown_blank' ? 'dropdown' : get(this, 'domType');
			let fieldMap = get(this, 'fieldMap');
			let isDependent = get(this, 'fieldOptions.dependent');
			if (isBlank(fieldMap[fieldType]))
				return;
			return (isPresent(isDependent) && isDependent) ? fieldMap[fieldType]['dependent'] : fieldMap[fieldType]['single'];
		}
	}),
	parent: belongsTo('purchase-order-field', {
		async: false,
		inverse: 'fields'
	}),
	fields: hasMany('purchase-order-field', {
		async: false,
		inverse: 'parent'
	}),
	//TODO:power select does not render fine without this property set to true. Need to find a different place for this.
	renderInPlace: computed('inputType', {
		get() {
			return (get(this, 'inputType') === 'power-select-field')
		}
	}),
	//In PO module custom field dropdown id is saved and returned. Need to give path to select dropdown here
	optionValuePath: computed('inputType', {
		get() {
			if (get(this, 'inputType') === 'power-select-field') {
				if(get(this, 'custom') ){
					return '_id';
				}else{
					return 'id';
				}

			} else {
				return '';
			}
		}
	})
});
