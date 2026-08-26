import ApplicationAdapter from './application';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

const WS_PATTERN = /\/ws\/\d+/;
export default class PostIncidentReportTemplateAdapter extends ApplicationAdapter {
	namespace = 'post-incident-reports';

	pathForType() {
		return 'templates';
	}

	workspaceHostFromOptions(snapshot) {
		const workspaceId = snapshot.adapterOptions?.workspaceId;
		if (workspaceId) {
			let host = WS_PATTERN.test(this.host) ? this.host.replace(WS_PATTERN, `/ws/${workspaceId}`) : `${this.host}ws/${workspaceId}`;
			return `${host}/${this.namespace}/${this.pathForType()}`;
		}
	}

	get host() {
		const wsPrefix = workspaceUrlPrefix(true);
		return `${super.host}/${wsPrefix}`;
	}

	urlForFindAll(modelName, snapshot) {
		return this.workspaceHostFromOptions(snapshot) || super.urlForFindAll(...arguments);
	}

	urlForFindRecord(id, modelName, snapshot,) {
		const url = this.workspaceHostFromOptions(snapshot);
		return url ? `${url}/${id}` : super.urlForFindRecord(...arguments);
	}
}
