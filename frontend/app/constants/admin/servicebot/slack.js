import { ACTIVE_BY_DEFAULT, PlanCumulativeFeature, SURVEY_PATH, VA_OVERVIEW_IMG_URL_SLACK } from 'freshservice/constants/admin/servicebot/common';
import { capitalize } from '@ember/string';
const SLACK_MODULE_PREFIX = 'fs.slack';
const APP_TYPE = 'slack';

const SLACK_APP_SCREENSHOTS = intl => {
	return [{
		url: '/a/assets/images/slack-screenshots/commonly-asked-questions.svg',
		altText: intl.t(`${SLACK_MODULE_PREFIX}.alt_text.commonly_asked_questions`)
	},{
		url: '/a/assets/images/slack-screenshots/automatically-resolve-request.svg',
		altText: intl.t(`${SLACK_MODULE_PREFIX}.alt_text.automatically_resolve_request`)
	},{
		url: '/a/assets/images/slack-screenshots/on-demand-concierge.svg',
		altText: intl.t(`${SLACK_MODULE_PREFIX}.alt_text.on_demand_concierge`)
	},{
		url: '/a/assets/images/slack-screenshots/create-ticket-form.svg',
		altText: intl.t(`${SLACK_MODULE_PREFIX}.alt_text.create_ticket_form`)
	}]
};

const ESM_SLACK_APP_SCREENSHOTS = intl => {
	return [{
		url: '/a/assets/images/esm-slack-screenshots/create-ticket-form.svg',
		altText: intl.t(`${SLACK_MODULE_PREFIX}.alt_text.create_ticket_form`)
	},{
		url: '/a/assets/images/esm-slack-screenshots/on-demand-concierge.svg',
		altText: intl.t(`${SLACK_MODULE_PREFIX}.alt_text.on_demand_concierge`)
	}]
};

const PLAN_NAME_MAP = {
	"BusinessTeamPro": "Pro",
}

const SLACK_APP_DETAILS = (intl, plan, isAdvancedVA, config) => {
	return {
		icon: 'slack',
		title: intl.t('fs.servicebot.title', {appName: intl.t('fs.common.slack')}),
		description: intl.t(`${SLACK_MODULE_PREFIX}.app_description`),
		badge: PLAN_NAME_MAP[plan] || plan,
		badgeClass: 'ember-badge-success',
		overview: 'admin/servicebot/slack/overview',
		howToInstall: 'admin/servicebot/slack/how-to-install',
		screenshots: config.appScreenshots[APP_TYPE](intl)
	}
}

const SLACK_PLAN_DISTINCT_FEATURE_MAPPING = {
	'Starter': ['servicebot', 'collaborate', 'surveys'],
	'BusinessTeamPro': [],
	'Growth': ['on_call_management'],
	'Pro': [],
	'Enterprise': ['virtual_agent'],
	'Core': ['instant_updates', 'collaborate']
}

const ACCOUNT_FEATURES = (plan, currentAccount) => {
	let starterPlanFeatures = ['ticket_notifications', 'contextual_collaboration'];
	if (currentAccount?.hasTempFeature?.('csat_survey_serv') && plan !== 'Core') {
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

const SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING = new PlanCumulativeFeature(SLACK_PLAN_DISTINCT_FEATURE_MAPPING);

const SLACK_FEATURES_RENDER_ORDER = ['virtual_agent', 'collaborate', 'surveys', 'on_call_management'];
const SLACK_AUTH_URL = '/integrations/service_bot/slack/oauth';

const ACTIVE_BY_DEFAULT_FEATURES = ['on_call_management', 'surveys'];
const SLACK_FEATURES_INITIAL_STATE_MAP = (appFeaturesRenderOrder) => {
	return appFeaturesRenderOrder.reduce((acc, feature)=>{
		acc[feature] = true;
		if(ACTIVE_BY_DEFAULT_FEATURES.includes(feature)){
			acc[feature] = ACTIVE_BY_DEFAULT;
		}
		return acc;
	}, {});
}

const SLACK_TEAM_CONFIG = (intl, currentAccount) => {
	const isMsp = currentAccount.hasFeature('msp_plugin');
	const isEsm = currentAccount.hasTempFeature('esm');
	const isFreddyAgent = currentAccount.hasTempFeature('mee_legacy_va_migrate');
	const virtualAgent = intl.t(`fs.servicebot.${isFreddyAgent ? 'freddy_ai_agent' :'virtual_agent'}`);
	return {
		virtual_agent: {
						name: 'virtual_agent',
						title: capitalize(virtualAgent),
						description: intl.t('fs.slack.features.virtual_agent_desc'),
						iconLink: '/a/assets/images/servicebot/virtual_agent.svg',
						termsOfUse: isFreddyAgent ? 'https://www.freshworks.com/terms/supplemental-terms': '',
						fromPlanName: 'Enterprise Plan',
						state: false,
						updateState: function (apiData) {
							const isLegacyVACustomer = apiData?.configs?.legacy_va_customer;
							if(!isMsp || isEsm){
								this.state = !!apiData?.configs?.virtual_agent;
								if (!isLegacyVACustomer) {
									this.state = (!!apiData?.configs?.virtual_agent && !!apiData?.configs?.opt_for_advance_va);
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
							api: 'slack',
							parentObj: 'configs',
							payloadKey: 'virtual_agent'
						},
						subConfigs:	[
							{
							name: 'support_channel',
							title: intl.t('fs.slack.features.support_channel', { virtualAgent: virtualAgent }),
							description: intl.t('fs.slack.features.support_channel_desc', { virtualAgent: virtualAgent }),
							configOptions: {
								renderComponentPath: 'admin/servicebot/additional-configs/add-channels'
							}
						}, {
							name: 'feature_upgrade',
							showOnlyConfigComponent: true,
							apiMapping: {
								api: 'slack'
							},
							configOptions: {
								renderComponentPath: 'admin/servicebot/additional-configs/feature-upgrade'
							},
							overviewImgUrl: VA_OVERVIEW_IMG_URL_SLACK
						}]
		},
		collaborate: {
			name: 'collaborate',
			title: intl.t('fs.slack.features.collaborate'),
			description: intl.t('fs.slack.features.collaborate_desc'),
			fromPlanName: 'Starter Plan',
			iconLink: '/a/assets/images/servicebot/collaborate.svg',
			state: false,
			disabled: false,
			apiMapping: {
				api: 'slack',
				parentObj: 'collaboration',
				payloadKey: 'enabled'
			},
			updateState: function (apiData) {
				this.state = !!apiData?.configs?.enabled;
			}
		},
		on_call_management: {
			name: 'on_call_management',
			title: intl.t('fs.slack.features.on_call_management'),
			description: intl.t('fs.slack.features.on_call_management_desc'),
			active_by_default: true,
			iconLink: '/a/assets/images/servicebot/oncall_management.svg',
			renderComponentPath: 'admin/servicebot/oncall-management',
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

const REQUESTER_NOTIFICATIONS = (intl) => {
	const NOTIFICATIONS_PREFIX = `${SLACK_MODULE_PREFIX}.notifications`;
		return [
			{
				name: 'ticket_reply',
				title: intl.t(`${NOTIFICATIONS_PREFIX}.ticket_reply`)
			},
			{
				name: 'ticket_status_change',
				title: intl.t(`${NOTIFICATIONS_PREFIX}.ticket_status_change`)
			}
		];
}

const APPROVERS_NOTIFICATIONS = (intl) => {
	const NOTIFICATIONS_PREFIX = `${SLACK_MODULE_PREFIX}.notifications`;
	return [
		{
			name: 'sr_approval',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.sr_approval`)
		},
		{
			name: 'change_approval',
			title: intl.t(`${NOTIFICATIONS_PREFIX}.change_approval`)
		}
	];
}

const SLACK_SETUP = {
	NOTIFICATION_STEP: 1,
	CHANNEL_STEP: 2
}

export {
	SLACK_PLAN_DISTINCT_FEATURE_MAPPING, SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING, SLACK_MODULE_PREFIX, SLACK_APP_DETAILS,
	SLACK_FEATURES_RENDER_ORDER, SLACK_FEATURES_INITIAL_STATE_MAP, ACTIVE_BY_DEFAULT_FEATURES, ACCOUNT_FEATURES, SLACK_TEAM_CONFIG,
	SLACK_AUTH_URL, APPROVERS_NOTIFICATIONS, REQUESTER_NOTIFICATIONS, SLACK_SETUP, APP_TYPE, SLACK_APP_SCREENSHOTS, ESM_SLACK_APP_SCREENSHOTS
}
