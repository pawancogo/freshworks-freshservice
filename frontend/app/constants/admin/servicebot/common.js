const PLAN_ORDER_ARR = ['Starter', 'BusinessTeamPro', 'Growth', 'Pro', 'Enterprise'];
const ACTIVE_BY_DEFAULT = 'active-by-default';
const ONCALL_PATH = 'admin/servicebot/oncall-management';
const SURVEY_PATH = 'admin/servicebot/surveys';
const BR_CONFIG_NAME = 'mandate_business_rules';
const ONCALL_URL = 'https://support.freshservice.com/en/support/solutions/articles/50000003776-how-to-use-freshservice-on-call-management';
const VA_FEATURE_LIST = function(intl){
	return [
		intl.t('fs.servicebot.advanced_va.actionable_summary'),
		intl.t('fs.servicebot.advanced_va.multi_turn_support'),
		intl.t('fs.servicebot.advanced_va.support_channel'),
		intl.t('fs.servicebot.advanced_va.formless_service_request')
	];
};

const VA_LEARN_MORE = 'https://support.freshservice.com/en/support/solutions/articles/50000009428';
const VA_OVERVIEW_IMG_URL_MSTEAMS = '/a/assets/images/freddy/msteams-demo-video.svg';
const VA_OVERVIEW_IMG_URL_SLACK = '/a/assets/images/freddy/slack-demo-video.svg';
const VA_OVERVIEW_VIDEO_URL = 'https://freshworks.wistia.com/medias/szczl9igfw';

const PlanCumulativeFeature = function(planDistinctFeatureMapping){
	this.Starter = [...planDistinctFeatureMapping.Starter];
	this.BusinessTeamPro = [...this.Starter, ...planDistinctFeatureMapping.BusinessTeamPro];
	this.Growth = [...this.Starter, ...planDistinctFeatureMapping.Growth];
	this.Pro = [...this.Growth, ...planDistinctFeatureMapping.Pro];
	this.Enterprise = [...this.Pro, ...planDistinctFeatureMapping.Enterprise];

	// currently, teams is not configured in MSP mode and hence Core is not available here
	if (planDistinctFeatureMapping.Core){
		this.Core = [...planDistinctFeatureMapping.Core];
	}
}

const ACCOUNT_FEATURE_TO_CONFIG_MAP = {
	contextual_collaboration: 'collaborate'
}
const ALWAYS_ENABLED_FEATURES = ['ticket_notifications'];

const TEAMS_LOADING_ERROR_CODE = 417;

export {
	PLAN_ORDER_ARR,
	ACTIVE_BY_DEFAULT,
	ONCALL_PATH,
	BR_CONFIG_NAME,
	ONCALL_URL,
	PlanCumulativeFeature,
	VA_FEATURE_LIST, VA_LEARN_MORE,
	VA_OVERVIEW_IMG_URL_MSTEAMS, VA_OVERVIEW_IMG_URL_SLACK,
	VA_OVERVIEW_VIDEO_URL,
	SURVEY_PATH,
	ACCOUNT_FEATURE_TO_CONFIG_MAP,
	TEAMS_LOADING_ERROR_CODE,
	ALWAYS_ENABLED_FEATURES
}
