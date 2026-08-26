import ApplicationAdapter from './application';

export default class SharerAdapter extends ApplicationAdapter {
	urlForQuery(query) {
		let { parentEntityId, parentModuleName }  = query;
		delete query.parentEntityId;
		delete query.parentModuleName;
		return `${this._composeBaseUrl(parentEntityId, parentModuleName)}/sharers`;
	}

	urlForDeleteRecord (id, modelName, snapshot) {
		let { parentEntityId, parentModuleName }  = snapshot.adapterOptions;
		// remove parent informations from adapter options
		delete snapshot.adapterOptions.parentEntityId;
		delete snapshot.adapterOptions.parentModuleName;
		return `${this._composeBaseUrl(parentEntityId, parentModuleName)}/sharers/${id}`;
	}

	_composeBaseUrl(parentEntityId, parentModuleName) {
		return this.urlForFindRecord(parentEntityId, parentModuleName);
	}
}
