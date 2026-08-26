import MS_TEAMS from 'freshservice/constants/admin/servicebot/msteams';
import SLACK from 'freshservice/constants/admin/servicebot/slack';
import GCHAT from 'freshservice/constants/admin/servicebot/gchat';
import { ONCALL_PATH } from 'freshservice/constants/admin/servicebot/common';

const PLAN_NAME = {
	Core: 'Core'
}

const SERVICEBOT_APP_CONSTANTS = {
	msteams: (intl, plan, isAdvancedVA, currentAccount, config) => {
		return {
			appType: MS_TEAMS.APP_TYPE,
			APIMappings: MS_TEAMS.APIMAPPINGS,
			learnMoreAuthInfo: MS_TEAMS.LEARN_MORE_AUTH_INFO,
			appSupportLink:
				'https://support.freshservice.com/en/support/solutions/articles/50000003636-rename-servicebot-in-microsoft-teams',
			customizeAppLink:
				'https://admin.teams.microsoft.com/policies/manage-apps',
			featureRenderOrder: getPlanBasedOrder(
				plan,
				config.appFeaturesRenderOrder[MS_TEAMS.APP_TYPE],
				MS_TEAMS.TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
				currentAccount,
				MS_TEAMS.APP_TYPE
			),
			accountFeatures: MS_TEAMS.ACCOUNT_FEATURES(plan, currentAccount),
			appDetails: MS_TEAMS.TEAMS_APP_DETAILS(intl, plan, isAdvancedVA, config),
			authUrl: MS_TEAMS.TEAMS_AUTH_URL,
			planCumulativeFeatureMapping:
				MS_TEAMS.TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
			featuresInitialStateMap: MS_TEAMS.TEAMS_FEATURES_INITIAL_STATE_MAP(
				config.appFeaturesRenderOrder[MS_TEAMS.APP_TYPE]
			),
			modulePrefix: MS_TEAMS.TEAMS_MODULE_PREFIX,
			oncallPath: ONCALL_PATH,
			defaultFeatures: MS_TEAMS.ACTIVE_BY_DEFAULT_FEATURES,
			deleteAPI:
				'/integrations/marketplace_apps/msteams-freshservice/uninstall',
			parentRoutePath: 'admin.msteams',
			fullAppName: intl.t('fs.common.ms_teams'),
			sidePane: {
				customizeBot: {
					title: 'fs.msteams.info.customize_title',
					description: 'fs.msteams.info.customize_app_desc',
					howToCustomize: 'fs.msteams.info.how_to_customize',
					buttonText: 'fs.msteams.info.customize_button'
				},
				exploreApps: {
					title: 'fs.slack.knowledgeRepositories.title',
					description: 'fs.slack.knowledgeRepositories.desc',
					buttonText: 'fs.slack.knowledgeRepositories.btn',
					url: '/a/admin/marketplace/gallery?route=home'
				}
			}
		};
	},
	slack: (intl, plan, isAdvancedVA, currentAccount, config) => {
		return {
			appType: SLACK.APP_TYPE,
			featureRenderOrder: getPlanBasedOrder(
				plan,
				config.appFeaturesRenderOrder[SLACK.APP_TYPE],
				SLACK.SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING,
				currentAccount,
				SLACK.APP_TYPE
			),
			accountFeatures: SLACK.ACCOUNT_FEATURES(plan, currentAccount),
			appDetails: SLACK.SLACK_APP_DETAILS(intl, plan, isAdvancedVA, config),
			authUrl: SLACK.SLACK_AUTH_URL,
			appSupportLink:
				'https://support.freshservice.com/en/support/solutions/articles/50000003330-renaming-the-servicebot-in-slack',
			deleteAPI: '/api/_/slack',
			planCumulativeFeatureMapping: SLACK.SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING,
			featuresInitialStateMap: SLACK.SLACK_FEATURES_INITIAL_STATE_MAP(
				config.appFeaturesRenderOrder[SLACK.APP_TYPE]
			),
			modulePrefix: SLACK.SLACK_MODULE_PREFIX,
			oncallPath: ONCALL_PATH,
			defaultFeatures: SLACK.ACTIVE_BY_DEFAULT_FEATURES,
			//Features applicable only for first workspace
			firstWorkspaceFeatures: [...SLACK.ACTIVE_BY_DEFAULT_FEATURES, 'collaborate'],
			parentRoutePath: 'admin.slack',
			fullAppName: intl.t('fs.common.slack'),
			sidePane: {
				customizeBot: {
					title: 'fs.slack.info.customize_title',
					description: 'fs.slack.info.customize_app_desc',
					howToCustomize: 'fs.slack.info.how_to_customize',
					buttonText: 'fs.slack.info.customize_button',
					customizeBotText: 'fs.slack.info.customize_bot',
					descriptionForMultiWs: 'fs.slack.info.multi_ws_desc'
				},
				announcement: {
					title: 'fs.slack.announcement.announce_title',
					description: 'fs.slack.announcement.announce_desc',
					buttonText: 'fs.slack.announcement.announce_btn'
				},
				exploreApps: {
					title: 'fs.slack.knowledgeRepositories.title',
					description: 'fs.slack.knowledgeRepositories.desc',
					buttonText: 'fs.slack.knowledgeRepositories.btn',
					url: '/a/admin/marketplace/gallery?route=home'
				}
			},
			hasStepper: true
		};
	},
	gchat: (intl, plan, isAdvancedVA, currentAccount, config) => {
		return {
			appType: GCHAT.APP_TYPE,
			featureRenderOrder: getPlanBasedOrder(
				plan,
				config.appFeaturesRenderOrder[GCHAT.APP_TYPE],
				GCHAT.GCHAT_PLAN_CUMULATIVE_FEATURE_MAPPING,
				currentAccount,
				GCHAT.APP_TYPE
			),
			accountFeatures: GCHAT.ACCOUNT_FEATURES(plan, currentAccount),
			appDetails: GCHAT.GCHAT_APP_DETAILS(intl, plan, isAdvancedVA, config),
			authUrl: GCHAT.GCHAT_AUTH_URL,
			appSupportLink: 'https://support.freshservice.com/en/support/solutions/articles/50000013860-freshservice-integration-with-servicebot-for-google-chat',
			deleteAPI: '/api/_/gchat',
			planCumulativeFeatureMapping: GCHAT.GCHAT_PLAN_CUMULATIVE_FEATURE_MAPPING,
			featuresInitialStateMap: GCHAT.GCHAT_FEATURES_INITIAL_STATE_MAP(
				config.appFeaturesRenderOrder[GCHAT.APP_TYPE]
			),
			modulePrefix: GCHAT.GCHAT_MODULE_PREFIX,
			oncallPath: ONCALL_PATH,
			defaultFeatures: GCHAT.ACTIVE_BY_DEFAULT_FEATURES,
			parentRoutePath: 'admin.gchat',
			fullAppName: intl.t('fs.gchat.title'),
			sidePane: {
				customizeBot: {
					title: 'fs.gchat.info.customize_title',
					description: 'fs.gchat.info.customize_app_desc',
					howToCustomize: 'fs.gchat.info.learn_more'
				},
				exploreApps: {
					title: 'fs.gchat.knowledgeRepositories.title',
					description: 'fs.gchat.knowledgeRepositories.desc',
					buttonText: 'fs.gchat.knowledgeRepositories.btn',
					url: '/a/admin/marketplace/gallery?route=home'
				}
			}
		};
	}
};

const FLAG_BASED_SERVICE_BOT_FEATURES = {
	surveys: 'csat_survey_serv'
};

const getPlanBasedOrder = (
	plan,
	featureRenderOrder,
	planCumulativeFeatureMapping,
	currentAccount
) => {
	const ORDER_LIST = featureRenderOrder.reduce(
		(acc, feature) => {
			if (
				FLAG_BASED_SERVICE_BOT_FEATURES[feature] &&
				!currentAccount?.hasTempFeature?.(
					FLAG_BASED_SERVICE_BOT_FEATURES[feature]
				)
			) {
				return acc;
			}

			const planFeatures = planCumulativeFeatureMapping[plan];
			planFeatures.includes(feature)
				? acc.accountFeatures.push(feature)
				: acc.availableFeatures.push(feature);
			return acc;
		},
		{ accountFeatures: [], availableFeatures: [] }
	);

	/**
	 * In non enterprise plan, if VA is enabled due to THP, then VA should still be at the top, so concatting other way around
	 * Otherwise, VA will be concatenated at the end if its disabled
	 * In lower plans without THP, acountFeatures will be empty
	 */
	if (currentAccount?.virtualAgentEnabled) {
		return ORDER_LIST.availableFeatures.concat(ORDER_LIST.accountFeatures);
	}

	if (currentAccount?.isEsmCloudType) {
		return ORDER_LIST.accountFeatures;
	}

	return ORDER_LIST.accountFeatures.concat(ORDER_LIST.availableFeatures);
};

export { SERVICEBOT_APP_CONSTANTS, getPlanBasedOrder, PLAN_NAME };
