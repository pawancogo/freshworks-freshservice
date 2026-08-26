import ApplicationAdapter from './application';
import { inject as service } from '@ember/service';

export default class SurveyAdapter extends ApplicationAdapter {
	@service currentAccount;
	
	get workspaceId() {
		return this.currentAccount.currentWorkspaceId;
	}

	get host() {
		return `${super.host}/ws/${this.workspaceId}`;
	}

	computeSurveyUrl(options) {
		const wsId = options?.workspaceId || this.workspaceId;
		return `${super.host}/ws/${wsId}/satisfaction-surveys`;
	}

	urlForQuery(query) {
		if (query?.adapterOptions?.surveySearch) {
			delete query.adapterOptions;

			return `${this.host}/satisfaction-surveys/search`;
		}
		return `${this.host}/satisfaction-surveys`;
	}

	urlForFindRecord(id, modelName, options) {
		return `${this.computeSurveyUrl(options.adapterOptions)}/${id}`;
	}
}
