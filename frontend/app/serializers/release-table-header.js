import TableHeaderSerializer from 'freshservice/serializers/table-header';

export default class ReleaseTableHeaderSerializer extends TableHeaderSerializer {

	module = 'release';

	normalizeFindAllResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType, { module: this.module });
	}

	normalizeQueryResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeQueryResponse(store, modelClass, payload, id, requestType, { module: this.module });
	}
}
