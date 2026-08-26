import AuthResponseHandlerAdapter from '../auth-response-handler';

export default class StatusPagesWidgetAdapter extends AuthResponseHandlerAdapter {
	namespace = 'status';

	_getURI(statusPageId) {
		return `${this.host}/status/pages/${statusPageId}/widgets`;
	}

	urlForFindAll(modelName, snapshot) {
		return this._getURI(snapshot.adapterOptions.statusPageId);
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		return `${this._getURI(snapshot.adapterOptions.statusPageId)}/${id}`;
	}

	urlForFindRecord(id, modelName, snapshot) {
		return `${this._getURI(snapshot.adapterOptions.statusPageId)}/${id}`;
	}

	urlForCreateRecord(modelName, snapshot) {
		return this._getURI(snapshot.adapterOptions.statusPageId);
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		return `${this._getURI(snapshot.adapterOptions.statusPageId)}/${id}`;
	}
}
