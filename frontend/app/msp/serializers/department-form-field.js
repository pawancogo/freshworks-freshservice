import FormFieldSerializer from 'ember-dynamic-form/serializers/field';

// Todo: Check if BE can change the response format to match the expected format
export default class DepartmentFormFieldSerializer extends FormFieldSerializer {

	normalizeFindAllResponse (store, modelClass, payload, id, requestType) {
		payload.department_form_fields = payload.department_fields.map(field => {
			field.default = field.is_default_field;
			delete field.is_default_field;
			return field;
		});
		delete payload.department_fields;

		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType);
	}
}
