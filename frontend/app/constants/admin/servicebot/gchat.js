import { ACTIVE_BY_DEFAULT, PlanCumulativeFeature } from 'freshservice/constants/admin/servicebot/common';
import { capitalize } from '@ember/string';

const APP_TYPE = 'gchat';

// Module/i18n prefix for GChat strings
const GCHAT_MODULE_PREFIX = 'fs.gchat';

// OAuth/authorization URL to kick off install
const GCHAT_AUTH_URL = '/integrations/service_bot/gchat/oauth';

// Feature render order for install/settings UI
const GCHAT_FEATURES_RENDER_ORDER = ['virtual_agent'];

// Features active by default (first workspace) for GChat
const ACTIVE_BY_DEFAULT_FEATURES = [];

// Initial toggle state map for install page
const GCHAT_FEATURES_INITIAL_STATE_MAP = (appFeaturesRenderOrder = []) => {
	return appFeaturesRenderOrder.reduce((acc, feature) => {
		acc[feature] = true;
		if (ACTIVE_BY_DEFAULT_FEATURES.includes(feature)) {
			acc[feature] = ACTIVE_BY_DEFAULT;
		}
		return acc;
	}, {});
};

// SETTINGS PAGE plan mapping (distinct, non-cumulative).
// Used by:
// - Settings Key Features (right pane and plan lists)
// - Feature gating in get-config-details (to disable or show plan-tags)
const GCHAT_PLAN_DISTINCT_FEATURE_MAPPING = {
	'Starter': ['servicebot'],
	'BusinessTeamPro': [],
	'Growth': [],
	'Pro': [],
	'Enterprise': ['virtual_agent'],
	'Core': []
};

// SETTINGS PAGE cumulative mapping derived from the distinct mapping above
const GCHAT_PLAN_CUMULATIVE_FEATURE_MAPPING = new PlanCumulativeFeature(GCHAT_PLAN_DISTINCT_FEATURE_MAPPING);

// INSTALL PAGE plan mapping (independent of settings)
// Shows these features in the Install -> Overview Key Features section.
const GCHAT_INSTALL_PLAN_DISTINCT_FEATURE_MAPPING = {
	Starter: ['servicebot', 'freddy_ai_agent', '24_7_support', 'seamless_sync'],
	BusinessTeamPro: [],
	Growth: [],
	Pro: [],
	Enterprise: [],
	Core: []
};
const GCHAT_INSTALL_PLAN_CUMULATIVE_FEATURE_MAPPING =
	new PlanCumulativeFeature(GCHAT_INSTALL_PLAN_DISTINCT_FEATURE_MAPPING);

// Per-account computed features (used by right-pane features list) - same as MS Teams
const ACCOUNT_FEATURES = (plan, currentAccount) => {
	const starterPlanFeatures = ['ticket_notifications'];
	const planBasedFeatureMapping = {
		Starter: starterPlanFeatures,
		BusinessTeamPro: [],
		Growth: [],
		Pro: [],
		Enterprise: ['virtual_agent'],
		Core: starterPlanFeatures
	};

	const features = new PlanCumulativeFeature(planBasedFeatureMapping)[plan];
	if (currentAccount?.virtualAgentEnabled && !features.includes('virtual_agent')) {
		features.unshift('virtual_agent');
	}
	return features;
};

// Screenshots shown in the install page (non-ESM vs ESM)
// Use GChat screenshots (replace/add as assets are available)
const GCHAT_APP_SCREENSHOTS = (intl) => {
	return [{
		url: '/a/assets/images/gchat-screenshots/create-tickets.jpg',
		altText: intl.t(`${GCHAT_MODULE_PREFIX}.alt_text.create_tickets`)
	},{
		url: '/a/assets/images/gchat-screenshots/summary.jpg',
		altText: intl.t(`${GCHAT_MODULE_PREFIX}.alt_text.summary`)
	},{
		url: '/a/assets/images/gchat-screenshots/ticket-search.jpg',
		altText: intl.t(`${GCHAT_MODULE_PREFIX}.alt_text.search_tickets`)
	}];
};

const ESM_GCHAT_APP_SCREENSHOTS = (intl) => {
	return [{
		url: '/a/assets/images/gchat-screenshots/create-tickets.jpg',
		altText: intl.t(`${GCHAT_MODULE_PREFIX}.alt_text.create_tickets`)
	},{
		url: '/a/assets/images/gchat-screenshots/summary.jpg',
		altText: intl.t(`${GCHAT_MODULE_PREFIX}.alt_text.summary`)
	},{
		url: '/a/assets/images/gchat-screenshots/ticket-search.jpg',
		altText: intl.t(`${GCHAT_MODULE_PREFIX}.alt_text.search_tickets`)
	}];
};

// High-level app metadata consumed by UiComponents::AppInstallPage
const GCHAT_APP_DETAILS = (intl, _plan, _isAdvancedVA, config) => {
	const screenshots = config?.appScreenshots?.[APP_TYPE]?.(intl) || [];
	return {
		title: intl.t(`${GCHAT_MODULE_PREFIX}.title`),
		icon: 'google-chat',
		description: intl.t(`${GCHAT_MODULE_PREFIX}.app_description`),
		// badge: 'Beta',
		// badgeClass: 'ember-badge-warning',
		screenshots,
		overview: 'admin/servicebot/gchat/overview',
		howToInstall: 'admin/servicebot/gchat/how-to-install'
	};
};

// Feature configuration for settings/overview panes
const GCHAT_CONFIG = (intl, currentAccount) => {
	const isFreddyAgent = currentAccount.hasTempFeature('mee_legacy_va_migrate');
	const virtualAgent = intl.t(`fs.servicebot.${isFreddyAgent ? 'freddy_ai_agent' : 'virtual_agent'}`);

	return {
		virtual_agent: {
			name: 'virtual_agent',
			title: capitalize(virtualAgent),
			description: intl.t(`${GCHAT_MODULE_PREFIX}.features.virtual_agent_desc`),
			iconLink: '/a/assets/images/servicebot/virtual_agent.svg',
			termsOfUse: isFreddyAgent ? 'https://www.freshworks.com/terms/supplemental-terms' : '',
			fromPlanName: 'Enterprise Plan',
			state: false,
			updateState: function (apiData) {
				const isLegacyVACustomer = apiData?.configs?.legacy_va_customer;
				this.state = !!apiData?.configs?.virtual_agent;
				if (!isLegacyVACustomer) {
					this.state = (!!apiData?.configs?.virtual_agent && !!apiData?.configs?.opt_for_advance_va);
				}
			},
			updateDisabled: function (apiData) {
				if (apiData.ai_agent_deployed) {
					this.disabled = true;
					this.showAiAgentStudioDeployedMessage = true;
					return;
				}

				this.showAiAgentStudioDeployedMessage = false;
				this.disabled = !apiData?.virtual_agent_with_esm;
			},
			apiMapping: {
				api: 'gchat',
				parentObj: 'configs',
				payloadKey: 'virtual_agent'
			}
		}
	};
};

/** Notification keys align with `virtual_agent.configs.notifications` from GET/PUT `/api/_/gchat`. */
const GCHAT_AGENT_NOTIFICATIONS = (intl) => {
	const prefix = `${GCHAT_MODULE_PREFIX}.notifications`;
	return [
		{
			name: 'ticket_reply',
			title: intl.t(`${prefix}.ticket_reply`),
		},
		{
			name: 'ticket_status_change',
			title: intl.t(`${prefix}.ticket_status_change`),
		},
	];
};

const GCHAT_REQUESTER_NOTIFICATIONS = (intl) => {
	const prefix = `${GCHAT_MODULE_PREFIX}.notifications`;
	return [
		{
			name: 'sr_approval',
			title: intl.t(`${prefix}.sr_approval`),
		},
		{
			name: 'change_approval',
			title: intl.t(`${prefix}.change_approval`),
		},
	];
};

// Default export to align with how app_constants imports modules (like MS_TEAMS/SLACK)
export {
	APP_TYPE,
	GCHAT_MODULE_PREFIX,
	GCHAT_AUTH_URL,
	GCHAT_FEATURES_RENDER_ORDER,
	ACTIVE_BY_DEFAULT_FEATURES,
	GCHAT_PLAN_CUMULATIVE_FEATURE_MAPPING,
	GCHAT_FEATURES_INITIAL_STATE_MAP,
	GCHAT_PLAN_DISTINCT_FEATURE_MAPPING,
	GCHAT_APP_DETAILS,
	GCHAT_CONFIG,
	ACCOUNT_FEATURES,
	GCHAT_APP_SCREENSHOTS,
	ESM_GCHAT_APP_SCREENSHOTS,
	GCHAT_INSTALL_PLAN_DISTINCT_FEATURE_MAPPING,
	GCHAT_INSTALL_PLAN_CUMULATIVE_FEATURE_MAPPING,
	GCHAT_AGENT_NOTIFICATIONS,
	GCHAT_REQUESTER_NOTIFICATIONS,
};

