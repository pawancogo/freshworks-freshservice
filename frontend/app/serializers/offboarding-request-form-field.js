import ApplicationSerializer from './application';
// import FieldUtils from 'freshservice/utils/field-utils';

export default class OffboardingRequestFormFieldSerializer extends ApplicationSerializer {
  normalizeFindAllResponse (store, modelClass, payload, id, requestType) {
		payload.offboarding_request_form_fields = payload.offboarding_request_fields;
		delete payload.offboarding_request_fields;
		// All the filter form fields are considered as default in offboarding reqeusts.
		// uncomment next line to add cf_ as a prefix for custom fields to prevent field duplication.
		// FieldUtils.handlePrefixPreProcessing(payload.problem_form_fields);
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType);
	}
}