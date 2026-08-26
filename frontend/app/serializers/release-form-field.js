import ApplicationSerializer from './application';
import FieldUtils from 'freshservice/utils/field-utils';

export default class ReleaseFormFieldSerializer extends ApplicationSerializer {
  normalizeFindAllResponse (store, modelClass, payload, id, requestType) {
		payload.release_form_fields = payload.release_fields;
		delete payload.release_fields;

		// add cf_ as a prefix for fields to prevent field duplication
		FieldUtils.handlePrefixPreProcessing(payload.release_form_fields);
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType);
	}
}
