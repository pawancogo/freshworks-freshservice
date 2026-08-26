import TableHeaderSerializer from 'freshservice/serializers/table-header';

export default class WorkspaceTableHeaderSerializer extends TableHeaderSerializer {
	module = 'workspace';
	normalizeFindAllResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeFindAllResponse(
			store,
			modelClass,
			payload,
			id,
			requestType,
			{ module: this.module }
		);
	}
	normalizeQueryResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeQueryResponse(
			store,
			modelClass,
			payload,
			id,
			requestType,
			{ module: this.module }
		);
	}
}
