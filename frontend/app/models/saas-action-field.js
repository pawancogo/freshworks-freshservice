import Field from 'ember-dynamic-form/models/field';
import { get, computed } from '@ember/object';
import { isPresent, isBlank } from '@ember/utils';
import { attr, belongsTo, hasMany } from '@ember-data/model';

export default Field.extend({
	domType: attr('string'),
	choicesHash:attr(),
	inputType: computed({
		get() {
			let fieldType = get(this, 'domType') === 'dropdown_blank' ? 'dropdown' : (get(this, 'domType') === 'big_number' ? 'number' : get(this, 'domType'));
			let fieldMap = get(this, 'fieldMap');
			let isDependent = get(this, 'fieldOptions.dependent');
			if (isBlank(fieldMap[fieldType]))
				return;
			return (isPresent(isDependent) && isDependent) ? fieldMap[fieldType]['dependent'] : fieldMap[fieldType]['single'];
		}
	}),
	parent: belongsTo('saas-action-field', {
		async: false,
		inverse: 'fields'
	}),
	fields: hasMany('saas-action-field', {
		async: false,
		inverse: 'parent'
	})
});
