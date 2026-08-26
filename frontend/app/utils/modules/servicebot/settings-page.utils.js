export default class VASettingsUtils {
	static shouldShowReAuth(pageConfig) {
		return pageConfig?.auth_required || pageConfig?.upgrade_available || false;
	}

	static hasLegacyVAFlag(pageConfig) {
		const vaConfig = VASettingsUtils._getVaConfig(pageConfig);
		return vaConfig?.configs?.legacy_va_customer || false;
	}

	static hasAdvancedVAFlag(pageConfig) {
		const vaConfig = VASettingsUtils._getVaConfig(pageConfig);
		return vaConfig?.configs?.opt_for_advance_va || false;
	}

	static setAdvanvedVAFlag(pageConfig, flagValue) {
		const vaConfig = VASettingsUtils._getVaConfig(pageConfig);

		if (vaConfig?.configs) {
			vaConfig.configs.opt_for_advance_va = flagValue;
		}
	}

	static getVAWhitelistedGroups(pageConfig) {
		const VAConfig = VASettingsUtils._getVaConfig(pageConfig);
		return VAConfig?.configs?.whitelisted_groups || [];
	}

	static getVAAutoIncidentCreation(pageConfig) {
		const VAConfig = VASettingsUtils._getVaConfig(pageConfig);
		return VAConfig?.configs.auto_incident_creation || false;
	}

	static getVANotificationConfigs(pageConfig) {
		const VAConfig = VASettingsUtils._getVaConfig(pageConfig);
		return VAConfig?.configs.notifications || {};
	}

	static getMandateBusinessRules(pageConfig) {
		const VAConfig = VASettingsUtils._getVaConfig(pageConfig);
		return VAConfig?.configs.mandate_business_rules || false;
	}

	static _getVaConfig(pageConfig) {
		const features = pageConfig?.feature_configs || [];
		return features?.find((conf) => conf.name === 'virtual_agent') || null;
	}
}
