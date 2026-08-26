import FormFieldSerializer from 'ember-dynamic-form/serializers/field';
import { isPresent } from '@ember/utils';

export default FormFieldSerializer.extend({
	normalize(store, fieldHash) {
		if (isPresent(fieldHash.choices)) {
			fieldHash.choices.forEach(function(choice) {
				choice._id = choice.id;
				choice.id = `${fieldHash.name}-${choice.id}`;
			});
		}
		return this._super(...arguments);
	}
});
