import ApplicationAdapter from './application';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { computed } from '@ember/object';

export default class InstanceConfigurationAdapter extends ApplicationAdapter {

	@computed
	get host() {
		const wsPrefix = workspaceUrlPrefix(true);
		return `${super.host}/${wsPrefix}/instance-management`;
	}

	@computed('host')
	get instanceConfigURL() {
		return `${this.host}/instance-configurations`;
	}

	urlForQuery() {
		return this.instanceConfigURL;
	}
}
