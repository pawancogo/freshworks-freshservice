import ApplicationAdapter from './application';

export default class WorkspaceAdapter extends ApplicationAdapter {
	urlForQuery(query) {
		if (query.adapterOptions) {
			const { modulePlural, moduleId } = query.adapterOptions;
			delete query.adapterOptions;
			if (modulePlural && moduleId) {
				return `${this.host}/${modulePlural}/${moduleId}/workspaces`;
			}
		}
		return super.urlForQuery(...arguments);
	}
}
