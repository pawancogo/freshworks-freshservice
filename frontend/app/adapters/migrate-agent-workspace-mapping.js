import ApplicationAdapter from './application';

export default class MigrateAgentWorkspaceMapping extends ApplicationAdapter {
	pathForType() {
		return 'data-migration-mappings';
	}
}
