import PathForProxyAdapter from 'freshservice/Class/PathForProxyAdapter';

import { inject as service } from '@ember/service';
export default class SurveyTriggerAdapter extends PathForProxyAdapter {
	@service currentAccount;

	get host() {
		return `${super.host}/ws/${this.workspaceId}`;
	}

	get workspaceId() {
		return this.currentAccount.currentWorkspaceId;
	}

	computeSurveyTriggerUrl(options) {
		const wsId = options?.workspaceId || this.workspaceId;
		return `${super.host}/ws/${wsId}/survey-triggers`;
	}

	urlForQuery(query) {
		let options = query.adapterOptions;
		delete query.adapterOptions;
		return this.computeSurveyTriggerUrl(options);
	}

	urlForFindRecord(id, modelName, options) {
		return `${this.computeSurveyTriggerUrl(options.adapterOptions)}/${id}`;
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		// we can't pass adapterOptions to the memberAction. Hence we accessing wsId from snapshot record
		let options = snapshot.record || snapshot.adapterOptions;
		return `${this.computeSurveyTriggerUrl(options)}/${id}`;
	}

	urlForDeleteRecord(id, modelName, options) {
		return `${this.computeSurveyTriggerUrl(options.adapterOptions)}/${id}`;
	}
}
