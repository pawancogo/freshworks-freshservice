import { timeZoneMap } from 'freshservice/constants/date-time';
import { getAccountDomain } from 'freshservice/utils/common';

const CSAT_TOKEN_URL = 'csat/token';
const SURVEY_SERV_MFE_EVENTS = {
	init: 'survey_eux:init',
	onload: 'survey_eux:on-load-success',
	route: 'survey_mfe:route',
	refresh: 'survey_mfe:refresh_token',
	stateChange: 'survey_mfe:survey-state-change',
	emailCollectorFormChange: 'survey_mfe:email-collector-form-change',
	slackCollectorFormChange: 'survey_mfe:slack-collector-form-change',
	slackCollectorFormSave: 'survey_mfe:slack-collector-form-save',
	teamsCollectorFormChange: 'survey_mfe:teams-collector-form-change',
	teamsCollectorFormSave: 'survey_mfe:teams-collector-form-save',
	emailCollectorAfterFormSave: 'survey_mfe:email-collector-form-save-button',
	slackCollectorAfterFormSave: 'survey_mfe:slack-collector-form-save-button',
	teamsCollectorAfterFormSave: 'survey_mfe:teams-collector-form-save-button',
	breadcrumb: 'survey_mfe:breadcrumb',
	setData: 'survey_eux:set-local-storage',
	builderTabChange: 'survey_mfe:builder-tab-change',
	surveyStateChange: 'survey_mfe:survey-state-change',
	surveyDeleteStateUpdate: 'survey_mfe:delete-survey',
	updateAccessRole: 'survey_eux:update-props'
};

const COLLECTOR = 'collector';

const SURVEY_EDIT_REGEX = /\/survey\/(.*)\/edit/;
const GLOBAL_SURVEY_URL = `/ws/1/a/admin/surveys/{survey_id}/edit`;
const SURVEY_UPLOAD_IMAGE_URL = `ws/{ws_id}/satisfaction-surveys/{id}/upload-images`;

const SURVEY_ROUTE_CHANGE = {
	edit: 'SURVEY-EDIT',
	list: 'SURVEY-LIST',
	new: 'SURVEY-CREATE',
	tabSwitch: 'TOGGLE_COLLECTOR_VIEW'
};

const ITIL_SURVEY_ROUTES = {
	edit: 'admin.surveys.edit',
	list: 'admin.surveys.index',
	new: 'admin.surveys.new'
};

const getSurveyNavTabs = (currentUser, wsId) => {
	const tabs = [{
		name: 'surveys',
		component: 'ui-components/survey-serv',
		visible: true
	}, {
		name: 'triggers',
		component: 'admin/module-surveys/triggers',
		visible: currentUser.hasAbility('view_triggers', wsId)
	}];

	return tabs.filter(tab => tab.visible);
};

const SURVEY_LOCALE_MAPPING = {
	'zh-CN': 'zh-cn',
	'ja-JP': 'ja',
	'lv-LV': 'lv',
	'nb-NO': 'no',
	'pt-BR': 'pt-br',
	'pt-PT': 'pt-pt',
	'es-LA': 'es-la',
	'ru-RU': 'ru',
	'sv-SE': 'sv',
	'zh-TW': 'zh-tw',
	'cy-GB': 'cy',
};

const SURVEY_SERV_MFE_CONFIG = (currentAccount, currentUser, intl, dateFormat, dateTimeFormat, surveyWorkspaceId) => {
	let accountDomain = getAccountDomain(currentAccount);

	return {
		role: 'CUSTOM',
		access: [],
		product: 'freshservice',
		hostConfig: {
			translations: {
				'builder.tab_options.collect_responses': intl.t('fs.surveys.tabs.triggers')
			},
			accountMeta: {
				"enabled_features": '[]'
			},
			supportedLanguages: [],
			current_workspace_id: surveyWorkspaceId || currentAccount.currentWorkspaceId,
			workspaces: [],
			tabOptions: {
				collector: {
					hidden: false
				}
			},
			dateFormat: dateFormat,
			dateTimeFormat: dateTimeFormat,
			region: currentAccount.region,
			plan: currentAccount.subscription?.subscription_plan?.toLowerCase(),
			dependent_apis: {
				'agents': `${accountDomain}/api/_/csat/contacts/:id`,
				'agents_search': `${accountDomain}/api/_/csat/contacts/search`
			}
		},
		surveyServAuthInfo: {
			"jwt_token": "",
			"account": {
				"id": currentAccount.id,
				"timezone": timeZoneMap[currentUser.timeZone],
				"time_format": currentUser.timeFormat === '24h' ? '24' : '12',
				"company_name": null,
				"brand_color": "#E50913",
				"logo_url": "",
				"favicon_url": "",
				"verified": true,
				"dkim_domain": null,
				"dkim_verified": false,
				"api_key": null
			},
			"user": {
				"id": currentUser.userId,
				"email": currentUser.userEmail,
				"first_name": currentUser.userFirstname,
				"last_name": currentUser.userLastname,
				"verified": currentUser.signUpUserNotVerified,
				"locale": currentUser.language
			}
		}
	}
};

const FREDDY_FEATURE_CONFIG = '["freddy_feature", "can_enhance", "build_it_for_me", "can_rephrase", "generate_question_choices", "generate_email_subject_preheader", "generate_email_body"]';
const PERMISSION_ACCESS_MAP = {
	view_surveys: 'survey:read',
	create_surveys: 'survey:create',
	edit_surveys: 'survey:write',
	delete_surveys: 'survey:delete'
};

const COLLECTOR_TRIGGER_TYPES = {
	1: 'TRANSACTIONAL',
	2: 'RECURRING'
};
const SURVEY_COUNT_API = 'ws/{ws_id}/satisfaction-surveys/count';
const SURVEY_MAX_LIMIT_PER_WORKSPACE = 100;
const SURVEY_SERV__TEST_ORGIN = 'https://freshservice.com';

export {
	SURVEY_SERV_MFE_EVENTS,
	SURVEY_EDIT_REGEX,
	SURVEY_ROUTE_CHANGE,
	ITIL_SURVEY_ROUTES,
	CSAT_TOKEN_URL,
	SURVEY_LOCALE_MAPPING,
	SURVEY_SERV_MFE_CONFIG,
	getSurveyNavTabs,
	FREDDY_FEATURE_CONFIG,
	COLLECTOR,
	PERMISSION_ACCESS_MAP,
	GLOBAL_SURVEY_URL,
	COLLECTOR_TRIGGER_TYPES,
	SURVEY_SERV__TEST_ORGIN,
	SURVEY_COUNT_API,
	SURVEY_MAX_LIMIT_PER_WORKSPACE,
	SURVEY_UPLOAD_IMAGE_URL
};
