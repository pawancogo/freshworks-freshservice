import ApplicationAdapter from './application';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { computed } from '@ember/object';

export default class ConfigSetItemAdapter extends ApplicationAdapter {

	@computed
	get host() {
		const wsPrefix = workspaceUrlPrefix(true);
		return `${super.host}/${wsPrefix}/instance-management`;
	}

	urlForQuery(params) {
		return `${this.host}/config-sets/${params.id}/config-set-items`;
	}
}
