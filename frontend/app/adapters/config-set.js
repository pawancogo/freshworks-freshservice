import ApplicationAdapter from './application';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { computed } from '@ember/object';

export default class ConfigSetAdapter extends ApplicationAdapter {

	@computed
	get host() {
		const wsPrefix = workspaceUrlPrefix(true);
		return `${super.host}/${wsPrefix}/instance-management`;
	}

	@computed('host')
	get configSetsURL() {
		return `${this.host}/config-sets`;
	}

	urlForQuery() {
		return this.configSetsURL;
	}

	urlForCreateRecord() {
		return this.configSetsURL;
	}

	urlForFindRecord(id) {
		return `${this.configSetsURL}/${id}`;
	}

	urlForUpdateRecord(id) {
		return `${this.configSetsURL}/${id}`;
	}

	urlForDeleteRecord(id) {
		return `${this.configSetsURL}/${id}`;
	}
}
