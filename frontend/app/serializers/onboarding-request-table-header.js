import TableHeaderSerializer from 'freshservice/serializers/table-header';

export default class OnboardingRequestTableHeaderSerializer extends TableHeaderSerializer {

	module = 'onboarding_request';

	normalizeFindAllResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType, { module: this.module });
	}

}
