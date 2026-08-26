import VASettingsUtils from './settings-page.utils';
import WorkspaceUtils from './workspaces.utils';

export default class TestModeUtils {
	static isPageInTestMode(pageConfig) {
		const vaConfig = VASettingsUtils._getVaConfig(pageConfig);

		return vaConfig?.configs?.testing_mode || false;
	}

	static isWorkspaceInTestMode(pageConfig, workspaceId) {
		const vaConfigOfWorkspace = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);

		return vaConfigOfWorkspace?.configs.testing_mode || false;
	}

	static getPageTestModeUsers(pageConfig) {
		const vaConfig = VASettingsUtils._getVaConfig(pageConfig);
		const users = vaConfig?.configs?.testing_group?.users || [];
		// In search api, we filter already added users using key "value". Prepopulated users also need the same key
		users.map((user) => (user.value = user.name));

		return users;
	}

	static getWorkspaceTestModeUsers(pageConfig, workspaceId) {
		const vaConfigOfWorkspace = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);
		const users = vaConfigOfWorkspace?.configs?.testing_group?.users || [];
		users.map((user) => (user.value = user.name));

		return users;
	}

	static getPageTestChannelInfo(pageConfig) {
		const vaConfig = VASettingsUtils._getVaConfig(pageConfig);
		const testModeConfig = vaConfig?.configs?.testing_group || null;

		return {
			workspaceName: testModeConfig?.workspace_name || null,
			channelId: testModeConfig?.channel_id || null,
			channelName: testModeConfig?.channel_name || null
		};
	}

	static getWorkspaceTestChannelInfo(pageConfig, workspaceId) {
		const vaConfigOfWorkspace = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);
		const testModeConfig = vaConfigOfWorkspace?.configs?.testing_group || null;

		return {
			workspaceName: testModeConfig?.workspace_name || null,
			channelId: testModeConfig?.channel_id || null,
			channelName: testModeConfig?.channel_name || null
		};
	}
}
