import ApplicationSerializer from './application';
import FieldUtils from 'freshservice/utils/field-utils';

export default class ProblemFormFieldSerializer extends ApplicationSerializer {
  normalizeFindAllResponse (store, modelClass, payload, id, requestType) {
		payload.problem_form_fields = payload.problem_fields;
		delete payload.problem_fields;
		// add cf_ as a prefix for fields to prevent field duplication
		FieldUtils.handlePrefixPreProcessing(payload.problem_form_fields);
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType);
	}
}