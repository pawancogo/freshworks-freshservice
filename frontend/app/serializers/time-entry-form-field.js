import FormFieldSerializer from 'ember-dynamic-form/serializers/field';
import { isPresent } from '@ember/utils';

export default class TimeEntryFormFieldSerializer extends FormFieldSerializer {
	normalize(store, fieldHash) {
		if (isPresent(fieldHash.choices)) {
          fieldHash.choices.forEach(function(choice) {
            choice.value = choice.translated_value ? choice.translated_value : choice.value;
            choice._id = choice.id;
            choice.id = `${fieldHash.name}-${choice.id}`;
          });
		}
		return super.normalize(store, fieldHash);
	}

	normalizeFindAllResponse (store, modelClass, payload, id, requestType) {
		payload.time_entry_form_fields = payload.time_sheet_fields;
		delete payload.time_sheet_fields;

		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType);
	}
}
