import ApplicationAdapter from './application';
export default class PostIncidentReportAdapter extends ApplicationAdapter {
	namespace = 'tickets';

	pathForType() {
		return 'post-incident-reports';
	}

	getURL(snapshot) {
		const ticketId =
			snapshot.adapterOptions?.ticketId || snapshot.attr?.('ticketId');
		return `${this.host}/${this.namespace}/${ticketId}/${this.pathForType()}`
	}

	urlForQuery() {
		return `${this.host}/${this.pathForType()}`;
	}

	urlForCreateRecord(modelName, snapshot) {
		return this.getURL(snapshot);
	}

	urlForFindRecord(id, modelName, snapshot) {
		return `${this.getURL(snapshot)}/${id}`;
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		return `${this.getURL(snapshot)}/${id}`;
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		return `${this.getURL(snapshot)}/${id}`;
	}
}
