
import { ACTIVE_BY_DEFAULT, ONCALL_PATH, PlanCumulativeFeature, SURVEY_PATH, VA_OVERVIEW_IMG_URL_MSTEAMS } from 'freshservice/constants/admin/servicebot/common';
import { capitalize } from '@ember/string';
import { PLAN_NAME } from 'freshservice/constants/admin/servicebot/app_constants';
const APP_TYPE = 'msteams';
const TEAMS_MODULE_PREFIX = 'fs.msteams';

const CHANNELS_SELECTION_LIMIT = 10;

const LEARN_MORE_AUTH_INFO = 'https://support.freshservice.com/en/support/solutions/articles/50000005574';

const APP_SCREENSHOTS = intl => {
	return [{
		url: '/a/assets/images/msteams-screenshots/get-instant-help.svg',
		altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.instant_help`)
	},{
		url: '/a/assets/images/msteams-screenshots/create-tickets.svg',
		altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.create_tickets`)
	},{
		url: '/a/assets/images/msteams-screenshots/self-service.svg',
		altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.self_service`)
	},{
		url: '/a/assets/images/msteams-screenshots/service-requests.svg',
		altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.service_requests`)
	},{
		url: '/a/assets/images/msteams-screenshots/approvals.svg',
		altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.approvals`)
	},{
		url: '/a/assets/images/msteams-screenshots/notifications.svg',
		altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.notifications`)
	}]
};

const ESM_MS_TEAMS_APP_SCREENSHOTS = intl => {
	return [{
		url: '/a/assets/images/esm-msteams-screenshots/create-tickets.svg',
		altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.create_tickets`)
	},{
		url: '/a/assets/images/esm-msteams-screenshots/approvals.svg',
		altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.approvals`)
	},{
		url: '/a/assets/images/esm-msteams-screenshots/notifications.svg',
		altText: intl.t(`${TEAMS_MODULE_PREFIX}.alt_text.notifications`)
	}]
};

const PLAN_NAME_MAP = {
	"BusinessTeamPro": "Pro",
}

const TEAMS_APP_DETAILS = (intl, plan, isAdvancedVA, config)=>{
	return {
		icon: 'ms-teams',
		title: intl.t('fs.servicebot.title', {appName: intl.t('fs.common.ms_teams')}),
		description: intl.t(`${TEAMS_MODULE_PREFIX}.app_description`),
		badge: PLAN_NAME_MAP[plan] || plan,
		badgeClass: 'ember-badge-success',
		overview: 'admin/servicebot/msteams/overview',
		howToInstall: 'admin/servicebot/msteams/how-to-install',
		screenshots: config.appScreenshots[APP_TYPE](intl)
	}
}

const TEAMS_PLAN_DISTINCT_FEATURE_MAPPING = {
	'Starter': ['servicebot', 'collaborate', 'surveys'],
	'BusinessTeamPro': [],
	'Growth': ['on_call_management'],
	'Pro': [],
	'Enterprise': ['virtual_agent'],
	'Core': ['instant_updates', 'collaborate']
}

const TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING = new PlanCumulativeFeature(TEAMS_PLAN_DISTINCT_FEATURE_MAPPING);

const TEAMS_FEATURES_RENDER_ORDER = ['virtual_agent', 'collaborate', 'surveys', 'on_call_management'];

const ACTIVE_BY_DEFAULT_FEATURES = ['on_call_management', 'surveys'];
const TEAMS_FEATURES_INITIAL_STATE_MAP = (appFeaturesRenderOrder) => {
	return appFeaturesRenderOrder.reduce((acc, feature)=>{
		acc[feature] = true;
		if(ACTIVE_BY_DEFAULT_FEATURES.includes(feature)){
			acc[feature] = ACTIVE_BY_DEFAULT;
		}
		return acc;
	}, {});
}

const MS_TEAM_CONFIG = (intl, currentAccount) => {
	const isMsp = currentAccount.hasFeature('msp_plugin');
	const isEsm = currentAccount.hasTempFeature('esm');
	const isFreddyAgent = currentAccount.hasTempFeature('mee_legacy_va_migrate');
	const virtualAgent = intl.t(`fs.servicebot.${isFreddyAgent ? 'freddy_ai_agent' :'virtual_agent'}`);
	return {
		virtual_agent: {
						name: 'virtual_agent',
						title: capitalize(virtualAgent),
						description: intl.t('fs.msteams.features.virtual_agent_desc'),
						iconLink: '/a/assets/images/servicebot/virtual_agent.svg',
						termsOfUse: isFreddyAgent ? 'https://www.freshworks.com/terms/supplemental-terms' : '',
						fromPlanName: 'Enterprise Plan',
						state: false,
						updateState: function (apiData) {
							const isLegacyVACustomer = apiData.configs.legacy_va_customer;
							if(!isMsp || isEsm){
								this.state = !!apiData.configs.ml_suggestions;
								if (!isLegacyVACustomer) {
									this.state = (!!apiData.configs.ml_suggestions && !!apiData.configs.opt_for_advance_va);
								}
							}  else {
								this.state =false;
							}
						},
						updateDisabled: function(apiData) {
							if (apiData.ai_agent_deployed) {
								this.disabled = true;
								this.showAiAgentStudioDeployedMessage = true;
								return;
							}

							this.showAiAgentStudioDeployedMessage = false;
							this.disabled = !apiData.virtual_agent_with_esm || (isMsp && !isEsm);
						},
						apiMapping: {
							api: 'msteams',
							parentObj: 'configs',
							payloadKey: 'ml_suggestions'
						},
						subConfigs:	[
							{
							name: 'support_channel',
							title: intl.t('fs.msteams.features.support_channel', { virtualAgent: virtualAgent }),
							description: intl.t('fs.msteams.features.support_channel_desc', { virtualAgent: virtualAgent }),
							configOptions: {
								renderComponentPath: 'admin/servicebot/additional-configs/add-channels'
							}
							}, {
								name: 'feature_upgrade',
								showOnlyConfigComponent: true,
								apiMapping: {
									api: 'msteams'
								},
								configOptions: {
									renderComponentPath: 'admin/servicebot/additional-configs/feature-upgrade'
								},
								overviewImgUrl: VA_OVERVIEW_IMG_URL_MSTEAMS
							}]
		},
		collaborate: {
			name: 'collaborate',
			title: intl.t('fs.msteams.features.collaborate'),
			description: intl.t('fs.msteams.features.collaborate_desc'),
			fromPlanName: 'Starter Plan',
			iconLink: '/a/assets/images/servicebot/collaborate.svg',
			state: false,
			disabled: false,
			apiMapping: {
				api: 'collaboration-config',
				parentObj: 'ms_teams',
				payloadKey: 'enabled'
			},
			updateState: function (apiData) {
				this.state = !!apiData?.configs?.enabled;
			},
			subConfigs:	[
				{
				name: 'agents_collaborate',
				title: intl.t('fs.msteams.features.agents_collaborate'),
				description: intl.t('fs.msteams.features.agents_collaborate_desc'),
				state: false,
				updateState: function (apiData) {
					this.state = !!apiData.configs.allow_channel_creation;
				},
				apiMapping: {
					api: 'collaboration-config',
					parentObj: 'ms_teams',
					payloadKey: 'allow_channel_creation'
				}
			} ]
		},
		on_call_management: {
			name: 'on_call_management',
			title: intl.t('fs.msteams.features.on_call_management'),
			description: intl.t('fs.msteams.features.on_call_management_desc'),
			active_by_default: true,
			iconLink: '/a/assets/images/servicebot/oncall_management.svg',
			renderComponentPath: ONCALL_PATH,
			fromPlanName:'Growth Plan'
		},
		surveys: {
			name: 'surveys',
			title: intl.t('fs.slack.features.surveys'),
			description: intl.t('fs.slack.features.surveys_desc'),
			active_by_default: true,
			iconLink: '/a/assets/images/servicebot/surveys.svg',
			renderComponentPath: SURVEY_PATH,
			fromPlanName: 'Starter Plan'
		}
	}
}

const ACCOUNT_FEATURES = (plan, currentAccount) => {
	let starterPlanFeatures = ['ticket_notifications', 'contextual_collaboration'];
	if(currentAccount?.hasTempFeature?.('csat_survey_serv') && plan !== PLAN_NAME.Core){
		starterPlanFeatures.push('surveys');
	}
	const planBasedFeatureMapping = {
		'Starter': starterPlanFeatures,
		'BusinessTeamPro': [],
		'Growth': ['on_call_management'],
		'Pro': [],
		'Enterprise': ['virtual_agent'],
		'Core': starterPlanFeatures
	};

	const features = new PlanCumulativeFeature(planBasedFeatureMapping)[plan];
	if (currentAccount?.virtualAgentEnabled && !features.includes('virtual_agent')) {
		features.unshift('virtual_agent');
	}
	return features;
}


const TEAMS_AUTH_URL = '/integrations/msteams/oauth';
const TEAMS_INTEGRATION_ARTICLE_LINK = 'https://support.freshservice.com/en/support/solutions/articles/50000003080-setup-virtual-agent-on-microsoft-teams'

const TEAMS_OCCASIONAL_AGENT_ARTICLE = 'https://support.freshservice.com/en/support/solutions/articles/154758-understanding-full-time-vs-occasional-agents'

const CHANNELS_COLUMNS_LIST= (intl)=>{
return [
		{
			name: 'teams',
			title: intl.t(`${TEAMS_MODULE_PREFIX}.select_teams`),
			icon: 'people-team',
			rowIdProperty: 'id',
			rowTitleProperty: 'title',
			isRowTitleHTML: true
		},
		{
			name: 'channels',
			title: intl.t('fs.servicebot.select_channels'),
			icon: 'chat-outline',
			isMultiSelect: true,
			rowIdProperty: 'id',
			rowTitleProperty: 'name',
			rowCheckedProperty: 'isWhitelisted',
			emptyMessage: intl.t(`${TEAMS_MODULE_PREFIX}.choose_teams_to_get_channels`),
			errorMessage: intl.t(`${TEAMS_MODULE_PREFIX}.unable_to_get_channels`),
			loadingMessage: intl.t(`${TEAMS_MODULE_PREFIX}.retreiving_channels`),
		}
	]
}

const AGENT_NOTIFICATIONS=(intl)=>{
const NOTIFICATIONS_PREFIX = `${TEAMS_MODULE_PREFIX}.notifications`;
	return [
		{
			name: 'agent_updated',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.ticket_assignment`)
		},
		{
			name: 'reply_added',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.reply_added_on_ticket`)
		},
		{
			name: 'note_added',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.note_added_on_ticket`)
		},
		{
			name: 'status_or_priority_changed',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.status_or_priority_changed`)
		},
		{
			name: 'group_updated',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.ticket_assignment_to_group`)
		},
		{
			name: 'service_request',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.approvals_for_service_request`)
		},
		{
			name: 'agent_change_approval',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.approvals_for_change`)
		}
	];
}

const REQUESTER_NOTIFICATIONS=(intl)=>{
	const NOTIFICATIONS_PREFIX = `${TEAMS_MODULE_PREFIX}.notifications`;
	return [
		{
			name: 'requester_ticket_reply_added',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.reply_added_on_ticket`)
		},
		{
			name: 'requester_ticket_resolved',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.ticket_resolved_or_closed`)
		},
		{
			name: 'requester_service_request_approval',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.approvals_for_service_request`)
		},
		{
			name: 'requester_change_approval',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.approvals_for_change`)
		}
	];
}

export {
	TEAMS_INTEGRATION_ARTICLE_LINK, TEAMS_OCCASIONAL_AGENT_ARTICLE, TEAMS_APP_DETAILS,
	TEAMS_PLAN_DISTINCT_FEATURE_MAPPING, TEAMS_FEATURES_RENDER_ORDER, MS_TEAM_CONFIG, ACCOUNT_FEATURES,
	ACTIVE_BY_DEFAULT_FEATURES, TEAMS_AUTH_URL, TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
	TEAMS_FEATURES_INITIAL_STATE_MAP, TEAMS_MODULE_PREFIX, CHANNELS_SELECTION_LIMIT,
	CHANNELS_COLUMNS_LIST, AGENT_NOTIFICATIONS, REQUESTER_NOTIFICATIONS, LEARN_MORE_AUTH_INFO, APP_TYPE, APP_SCREENSHOTS, ESM_MS_TEAMS_APP_SCREENSHOTS
};
