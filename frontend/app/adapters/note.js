import ApplicationAdapter from './application';

import { pluralize } from 'ember-inflector';

export default class NoteAdapter extends ApplicationAdapter {
	_processUrl(options = {}, id) {
		let moduleName = pluralize(options.moduleName);
		if(id) return `${this.host}/${moduleName}/${options.id}/notes/${id}`;
		return `${this.host}/${moduleName}/${options.id}/notes`;
	}

	urlForFindRecord(id, modelName, snapshot) {
		return this._processUrl(snapshot.adapterOptions, id);
	}

	urlForQuery(query) { 
		// called by infinity loader
		const url = this._processUrl(query.adapterOptions);
		delete query.adapterOptions;
		return url;
	}

	urlForFindAll(modelName, snapshot) {
		return this._processUrl(snapshot.adapterOptions);
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		return this._processUrl(snapshot.adapterOptions, id);
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		return this._processUrl(snapshot.adapterOptions, id);
	}

	urlForCreateRecord(modelName, snapshot) {
		return this._processUrl(snapshot.adapterOptions);
	}
}
