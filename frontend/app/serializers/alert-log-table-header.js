import TableHeaderSerializer from 'freshservice/serializers/table-header';

export default class AlertLogTableHeaderSerializer extends TableHeaderSerializer {
	module = 'alert-log';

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
