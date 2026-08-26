import {
	TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
	MS_TEAM_CONFIG
} from 'freshservice/constants/admin/servicebot/msteams';
import { SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING, SLACK_TEAM_CONFIG } from 'freshservice/constants/admin/servicebot/slack';
import { ACCOUNT_FEATURE_TO_CONFIG_MAP } from 'freshservice/constants/admin/servicebot/common';
import { GCHAT_CONFIG, GCHAT_PLAN_CUMULATIVE_FEATURE_MAPPING } from 'freshservice/constants/admin/servicebot/gchat';

const CONFIG_DATA = {
	msteams: (intl, currentAccount) => MS_TEAM_CONFIG(intl, currentAccount),
	slack: (intl, currentAccount) => SLACK_TEAM_CONFIG(intl, currentAccount),
	gchat: (intl, currentAccount) => GCHAT_CONFIG(intl, currentAccount)
};

const getFeatureConfig = ({ apiData, appType, plan, configData, workspaceId, currentAccount }) => {
	let featureConfigs;

	/** If slack workspaces present, get configs from the active workspace */
	if (apiData.workspaces && workspaceId) {
		const workspace = apiData.workspaces.find(
			(workspace) => workspace.id === workspaceId
		);
		featureConfigs = workspace?.feature_configs;
	} else {
		featureConfigs = apiData?.feature_configs;
	}

	const featureApiData = featureConfigs?.find(
		(config) => config.name === configData.name
	);

	configData.updateState?.(featureApiData);
	configData.subConfigs?.forEach((config) => {
		config.updateState?.(featureApiData);
	});
	configData.updateDisabled?.(apiData);

	return updatePlanBasedData(plan, appType, configData, currentAccount);
};

const updatePlanBasedData = (plan, appType, configData, currentAccount) => {
	// Use the appName to get the correct cumulative features. Earlier it always took msteams mapping
	const appPlanCumulativeFeatureMapping = {
		msteams: TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
		slack: SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING,
		gchat: GCHAT_PLAN_CUMULATIVE_FEATURE_MAPPING
	};
	const basePlanFeatures = appPlanCumulativeFeatureMapping[appType][plan];
	/**
	 * In non enterprise plan, if VA is enabled due to THP, it should be enabled, despite the usual mapping
	 */
	const isMsp = currentAccount.hasFeature('msp_plugin');
	const isEsm = currentAccount.hasTempFeature('esm');

	let planFeatures = [...basePlanFeatures];

	if (currentAccount?.virtualAgentEnabled || (isMsp && !isEsm)) {
		if (!planFeatures.includes('virtual_agent')) {
			planFeatures.push('virtual_agent');
		}
	}

	if (planFeatures && !planFeatures.includes(configData.name)) {
		configData.state = false;
		configData.renderComponentPath = 'admin/servicebot/msteams/plan-tags';
	}
	return configData;
};

const getFeatureTitles = (intl, features, translationParams, modulePrefix = 'fs.msteams') => {
	return features?.map((feature) => {
		return intl.t(`${modulePrefix}.feature_mapping.${feature}`, translationParams);
	});
};

const getEnabledFeatureTitles = (intl, features, config, translationParams, modulePrefix = 'fs.msteams') => {
	const enabledFeatures = features?.filter((feature) => {
		//mapping[feature] || feature
		feature = ACCOUNT_FEATURE_TO_CONFIG_MAP[feature] || feature;
		const isEnabled =
			config[feature]?.active_by_default || config[feature]?.state;
		return !config[feature]?.disabled && isEnabled;
	});

	return getFeatureTitles(intl, enabledFeatures, translationParams, modulePrefix);
};

export {
	CONFIG_DATA,
	getFeatureConfig,
	getFeatureTitles,
	getEnabledFeatureTitles
};
