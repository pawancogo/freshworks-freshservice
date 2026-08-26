import TableHeaderSerializer from 'freshservice/serializers/table-header';

export default class JourneyRequestTableHeaderSerializer extends TableHeaderSerializer {

	module = 'journey_request';

	normalizeFindAllResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType, { module: this.module });
	}

}
