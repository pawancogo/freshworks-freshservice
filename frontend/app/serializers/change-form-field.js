import ApplicationSerializer from './application';
import FieldUtils from 'freshservice/utils/field-utils';

export default class ChangeFormFieldSerializer extends ApplicationSerializer {
	normalizeFindAllResponse(store, modelClass, payload, id, requestType) {
		payload.change_form_fields = payload.change_fields;
		delete payload.change_fields;
		// add cf_ as a prefix for fields to prevent field duplication
		FieldUtils.handlePrefixPreProcessing(payload.change_form_fields);
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType);
	}
}
