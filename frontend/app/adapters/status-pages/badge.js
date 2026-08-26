import AuthResponseHandlerAdapter from '../auth-response-handler';

export default class StatusPagesBadgeAdapter extends AuthResponseHandlerAdapter {
	namespace = 'status';

	_getURI(statusPageId) {
		return `${this.host}/status/pages/${statusPageId}/badges`;
	}

	urlForFindAll(modelName, snapshot) {
		return this._getURI(snapshot.adapterOptions.statusPageId);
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

	urlForDeleteRecord(id, modelName, snapshot) {
		return `${this._getURI(snapshot.adapterOptions.statusPageId)}/${id}`;
	}
}
