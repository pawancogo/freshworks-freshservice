import TableHeaderSerializer from 'freshservice/serializers/table-header';

export default class PostIncidentTableHeaderSerializer extends TableHeaderSerializer {

	module = 'post_incident_report';

	normalizeFindAllResponse(store, modelClass, payload, id, requestType) {
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType, { module: this.module });
	}
}
