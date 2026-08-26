import ApplicationAdapter from './application';

export default class EntityPlanningFieldAdapter extends ApplicationAdapter {
	computeUrl(options) {
		return `${this.host}/${this.module}/${options.moduleId}/planning-fields`;
	}

	urlForQuery(query) {
		let options = query.adapterOptions;
		delete query.adapterOptions;
		return this.computeUrl(options);
	}

	urlForFindAll(modelName, snapshot) {
		let options = snapshot.adapterOptions;
		return this.computeUrl(options);
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		let options = snapshot.adapterOptions;
		return `${this.computeUrl(options)}/${options.name}`;
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		let options = snapshot.adapterOptions;
		return `${this.computeUrl(options)}/${options.name}`;
	}

	urlForCreateRecord(modelName, snapshot) {
		let options = snapshot.adapterOptions;
		return `${this.computeUrl(options)}?id=${options.name}`;
	}
}