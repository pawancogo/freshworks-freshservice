import FormFieldSerializer from 'ember-dynamic-form/serializers/field';
import { A } from '@ember/array';
export default class RequesterFormFieldSerializer extends FormFieldSerializer {

	normalize(modelClass, fieldHash, prop) {
		if(fieldHash.choices && typeof fieldHash.choices === 'object' && !Array.isArray(fieldHash.choices)) {
			fieldHash.choices = A(Object.keys(fieldHash.choices).map(key => {
				return {
					id: key,
					value: fieldHash.choices[key]
				};
			}));
		}
		return super.normalize(modelClass, fieldHash, prop);
	}
}
