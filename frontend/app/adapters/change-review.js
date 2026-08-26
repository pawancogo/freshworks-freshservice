import ApplicationAdapter from './application';

import { pluralize } from 'ember-inflector';

export default class ChangeReviewAdapter extends ApplicationAdapter {
	_getURIInfo(snapshot) {
		let moduleName = snapshot.adapterOptions.moduleName;
		return {
			entityId: snapshot.adapterOptions.moduleId,
			entity: pluralize(moduleName),
		};
	}

	urlForCreateRecord(modelName, snapshot) {
		const { entityId, entity } = this._getURIInfo(snapshot);
		return `${this.host}/${entity}/${entityId}/review`;
	}

	urlForQueryRecord(query) {
		const { entityId, entity } = query;

		delete query.entityId;
		delete query.entity;
		return `${this.host}/${entity}/${entityId}/review`;
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		const { entityId, entity } = this._getURIInfo(snapshot);

		return `${this.host}/${entity}/${entityId}/review/${id}`;
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		const { entityId, entity } = this._getURIInfo(snapshot);

		return `${this.host}/${entity}/${entityId}/review/${id}`;
	}
}
