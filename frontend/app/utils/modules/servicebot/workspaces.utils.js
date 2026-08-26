import VASettingsUtils from './settings-page.utils';

export default class WorkspaceUtils {
	static getWorkspaceConfigs(pageConfig) {
		return pageConfig?.workspaces || [];
	}

	static getWorkspaceName(workspaceId, workspaces) {
		if (!workspaceId) return '';
		const workspace = WorkspaceUtils.getWorkspace(workspaceId, workspaces);
		return workspace?.name || '';
	}

	static getWorkspace(workspaceId, workspaces = []) {
		return workspaces.find((workspace) => workspace.id === workspaceId);
	}

	static shouldShowReAuth(workspaceConfig) {
		return (
			workspaceConfig?.auth_required ||
			workspaceConfig?.upgrade_available ||
			false
		);
	}

	static hasLegacyVAFlag(pageConfig, workspaceId) {
		const vaConfigOfWorkspace = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);
		return vaConfigOfWorkspace?.configs?.legacy_va_customer || false;
	}

	static hasAdvancedVAFlag(pageConfig, workspaceId) {
		const vaConfigOfWorkspace = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);
		return vaConfigOfWorkspace?.configs?.opt_for_advance_va || false;
	}

	static getVAWhitelistedGroups(pageConfig, workspaceId) {
		const VAConfig = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);
		return VAConfig?.configs?.whitelisted_groups || [];
	}

	static getVAAutoIncidentCreation(pageConfig, workspaceId) {
		const VAConfig = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);
		return VAConfig?.configs?.auto_incident_creation || false;
	}

	static getVANotificationConfigs(pageConfig, workspaceId) {
		const VAConfig = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);
		return VAConfig?.configs?.notifications || {};
	}

	static getMandateBusinessRules(pageConfig, workspaceId) {
		const VAConfig = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);
		return VAConfig?.configs?.mandate_business_rules || false;
	}

	static setAdvanvedVAFlag(pageConfig, workspaceId, flagValue) {
		const vaConfigOfWorkspace = WorkspaceUtils._getVaConfigOfWorkspace(
			pageConfig,
			workspaceId
		);

		if (vaConfigOfWorkspace?.configs) {
			vaConfigOfWorkspace.configs.opt_for_advance_va = flagValue;
		}
	}

	static _getVaConfigOfWorkspace(pageConfig, workspaceId) {
		const workspaces = WorkspaceUtils.getWorkspaceConfigs(pageConfig);
		const activeWorkspace = WorkspaceUtils.getWorkspace(
			workspaceId,
			workspaces
		);
		return VASettingsUtils._getVaConfig(activeWorkspace);
	}

	static multiWsEnabledWithData(currentAccount, pageConfig ) {
		return Boolean(pageConfig?.workspaces?.length);
	}
}
