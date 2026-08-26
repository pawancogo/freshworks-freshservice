// There are chances of having same id's for multiple choices. So creating a composite id.

import FormFieldSerializer from 'ember-dynamic-form/serializers/field';
import { isPresent } from '@ember/utils';
import { unescapeHtml } from 'freshservice/utils/common';

export default FormFieldSerializer.extend({
	normalize(store, fieldHash) {
		fieldHash.label = fieldHash.custom ? unescapeHtml(fieldHash.label) : fieldHash.label;
		if (isPresent(fieldHash.choices)) {
			fieldHash.choices.forEach(function(choice) {
				choice._id = choice.id;
				choice.id = `${fieldHash.name}-${choice.id}`;
				choice.value = unescapeHtml(choice.value);
				fieldHash.choices_hash[choice._id] = choice.value;
			});
		}
		return this._super(...arguments);
	}
});
