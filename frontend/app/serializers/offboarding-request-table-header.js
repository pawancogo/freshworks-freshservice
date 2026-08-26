import TableHeaderSerializer from 'freshservice/serializers/table-header';

export default class OffboardingRequestTableHeaderSerializer extends TableHeaderSerializer {

	module = 'offboarding_request';

	normalizeFindAllResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType, { module: this.module });
	}

}
