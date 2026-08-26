import { attr } from '@ember-data/model';

export default function fetchFieldsAndDefineCustomFragByType({module, customFieldFragment, store, dataTypes }) {

	const generateCustomFieldModel = (fields, customFieldFragment) => {
		let fieldObj = {};
		let customFields = fields.filterBy('default', false);

		if(customFields.length) {
			customFields.forEach((field) => {
				defineEachCustomField(field, fieldObj);
			});

			customFieldFragment.reopen(fieldObj);
		}
	};

	const defineEachCustomField = (field, fieldObj) => {
		const fieldName = field.name.replace('cf_', '');

		if(field.domType === 'date') {
			fieldObj[fieldName] = attr(dataTypes[field.domType], { nullOnEmpty: true, dateOnly: field.fieldOptions.date_only
 });
		} else {
			fieldObj[fieldName] = attr(dataTypes[field.domType]);
		}
	};

	return store.findAll(`${module}FormField`).then(fields => {
		generateCustomFieldModel(fields, customFieldFragment);
		return fields;
	});

}
