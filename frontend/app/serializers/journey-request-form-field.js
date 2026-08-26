import ApplicationSerializer from './application';

export default class JourneyRequestFormFieldSerializer extends ApplicationSerializer {
	normalizeFindAllResponse (store, modelClass, payload, id, requestType) {
		payload.journey_request_form_fields = payload.journey_request_filter_fields;
		delete payload.journey_request_filter_fields;
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType);
	}
}