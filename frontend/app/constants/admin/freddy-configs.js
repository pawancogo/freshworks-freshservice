import { TFS_V2_FLAG } from 'freshservice/constants/admin/tfs-constants';
import { shouldShowStsProcessingBadge } from 'freshservice/utils/freddy-configs/sts-consent-checks';

const CONFIG_API_PATH = 'freddy-configs';
const DISABLED_STATE = 'disabled';
const ENABLED_STATE = 'enabled';
const TEMP_FEATURE = 'tempFeature';
const ACCOUNT_ATTR = 'accountAttr';
const VIRTUAL_AGENT_ROUTE = '/admin/home?search=servicebot';
//? The mappings below except 'summarize' may require modification in the future, depending on the actual temp_feature flag names that will be created. Currently, the flag names being used are the same as the actual names

//?accountAttrName - Account attribute name is the flag name which tells both config and temp_feature is enabled
const NAME_FEATURE_MAP = {
	'va_summarize': {
		flag: 'servicebot_chatgpt',
		accountAttrName:'va_summarize_enabled',
		flagType: TEMP_FEATURE
	},
  'email_bot': {
    accountAttrName: 'email_bot_enabled'
  },
  'kbase_insights': {
		accountAttrName: 'kbase_insights_config'
  },
	'virtual_agent_portal': {
		accountAttrName: 'virtual_agent_portal_enabled'
	},
	'sa_generator': {
		flag: 'solution_article_generator',
		accountAttrName:'sa_generator_enabled',
		flagType: TEMP_FEATURE
	},
	'writing_assistant': {
		accountAttrName:'writing_assistant_enabled',
		flagType: ACCOUNT_ATTR
	},
	'response_suggester': {
		flag: 'response_suggester',
		accountAttrName: 'response_suggester_enabled',
		flagType: TEMP_FEATURE
	},
	'ticket_summary': {
		flag: 'ticket_summary',
		accountAttrName: 'ticket_summary_enabled',
		flagType: TEMP_FEATURE
	},
	'ticket_resolution_notes': {
		accountAttrName: 'ticket_resolution_notes_enabled'
	},
	'freddy_insights': {
		flag: 'freddy_insights',
		accountAttrName: 'freddy_insights_enabled',
		flagType: TEMP_FEATURE
	},
	'similar_incident_suggester': {
		accountAttrName: 'similar_incident_suggester_enabled',
	},
	'ticket_field_suggester': {
		flag: 'ticket_field_suggester_feature',
		accountAttrName: 'is_tfs_enabled',
		flagType: ACCOUNT_ATTR
	},
	'test_case_generator': {
		accountAttrName: 'freddy_test_case_generator_enabled'
	},
	'translations': {
		accountAttrName: 'freddy_translations_enabled'
	},
	'freddy_post_incident_report': {
		accountAttrName: 'freddy_post_incident_report_enabled',
	},
	'initiating_change_suggester': {
		accountAttrName: 'initiating_change_suggester_enabled',
		flagType: TEMP_FEATURE
	},
	'survey_assist': {
		flag: 'csat_survey_serv',
		accountAttrName: 'survey_assist_enabled',
		flagType: TEMP_FEATURE
	},
	'agent_skills': {
		accountAttrName: 'freddy_agent_skill_enabled',
		flagType: ACCOUNT_ATTR
	},
	'skillset': {
		accountAttrName: 'freddy_skillset_enabled',
		flagType: ACCOUNT_ATTR
	}
}

//Configs that cannot be toggled on/off from UI and can only be toggled on/off from backend
const STATIC_CONFIGS = [];

//Only if "allowed" attribute is true, the respective config panel will get rendered. Ref : frontend/app/components/admin/freddy-configs/configs/template.hbs
const FREDDY_CONFIGS = (intl, currentAccount, freddyConfigsApiData = {}) => {
	const PURCHASE_ADDON_MESSAGE = intl.t('freddy_configs.purchase_freddy_copilot_addon');
	const isFreddyCopilotEnabled = (currentAccount.isFreddyCopilotEnabled || currentAccount.skipFreddyAddonCheck);
	const isNewFreddyInsightsEnabled = currentAccount.hasFreddyConfig('freddy_insights_feature');
	const isKbaseInsightsBetaTagDisabled = currentAccount.hasFreddyConfig('kbase_insights_beta_tag_disabled');
	const isKbaseInsightsEnabled = !(currentAccount.hasKbaseInsightsConfig);
	const roleFrictionFreddyAccessInfo = intl.t('freddy_configs.freddy_access_permissions_info');
	const kbaseTopicRecomendationInfo = intl.t('freddy_configs.kbase_topic_recomendationInfo');
	const enableFreddyAgentInfo = intl.t('fs.portals.list.enable_freddy_agent_info');
	const isVaTestingEnabled = (currentAccount.portalTestingConfig?.testing_mode && currentAccount.portalTestingConfig?.enabled);
	const isKbaseInsightsGreyout = currentAccount.kbaseInsightsTempFlagEnabled && currentAccount.hasFeature('kbase_insights') && !currentAccount.isFreddyCopilotEnabled;
	const isSkillFeatureEnabled = currentAccount.hasTempFeature('itsm_irp_agent_skills') && currentAccount.hasFeature('skill_based_routing') && ['Enterprise'].includes(currentAccount.subscription?.subscription_plan);
	const isSkillsetFeatureEnabled = currentAccount.hasTempFeature('freddy_skillsets') && currentAccount.hasFeature('freddy_skillsets') && ['Enterprise'].includes(currentAccount.subscription?.subscription_plan);
	const ticketSummaryMap = () => {
		const ticketConfig = {
			name: 'ticket_summary',
			isDisabled: !isFreddyCopilotEnabled,
			configOptions: {
				hideWhenDeactivated: false,
				hintMessage: isFreddyCopilotEnabled ? '' : PURCHASE_ADDON_MESSAGE
			}
		};
		ticketConfig.title = intl.t('freddy_configs.summary_generator');
		ticketConfig.description = intl.t('freddy_configs.summary_generator_desc');
		ticketConfig.configOptions.renderComponentPath = 'admin/freddy-configs/additional-configs/summary-generator';
		return ticketConfig;
	}
	const virtualAgent = intl.t(`fs.servicebot.${currentAccount.hasTempFeature('mee_legacy_va_migrate') ? 'freddy_ai_agent' :'virtual_agent'}`);
	const isTFSv2 = currentAccount.hasTempFeature(TFS_V2_FLAG);
	const useBotsConversationalSupportCopy =
		currentAccount.hasTempFeature('conversational_support_in_gchat_channel') &&
		currentAccount.hasTempFeature('exai_gchat_integration_exception');

	let config = [
		{
			name: 'virtual_agent',
			title: intl.t('freddy_configs.freddy_self_service'),
			description: intl.t('freddy_configs.self_service_desc', { virtualAgent: virtualAgent }),
			allowed: currentAccount.hasFeature('virtual_agent'),
			configOptions:{
				icon: 'freddy-self-service'
			},
			subConfigs:[
				{
					name: 'va_summarize',
					title: useBotsConversationalSupportCopy
						? intl.t('freddy_configs.bots_conversational_support')
						: intl.t('freddy_configs.conversational_support'),
					description: useBotsConversationalSupportCopy
						? intl.t('freddy_configs.bots_conversational_support_desc')
						: intl.t('freddy_configs.conversational_support_desc', { virtualAgent: virtualAgent }),
					isHidden: currentAccount.hasFeature('msp_plugin'),
					configOptions: {
						renderComponentPath: 'admin/freddy-configs/additional-configs/conversational-support'
					}
				},
        {
          name:'email_bot',
          title: intl.t('freddy_configs.email_bot'),
          description: intl.t('freddy_configs.email_bot_desc'),
          isHidden: !currentAccount.hasFeature('sas')
        },
				{
					name:'virtual_agent_portal',
					title: intl.t('fs.portals.list.title_singular'),
					description: isVaTestingEnabled ? intl.t('fs.portals.list.add_test_users_desc', { portalUrl: `${window.location.origin}/itil/portals` }): intl.t('fs.portals.list.title_singular_desc'),
					isHidden: !(currentAccount.isSupportV2 && !currentAccount.hasFeature('msp_plugin') && currentAccount.hasTempFeature('mee_virtual_agent_portal')),
					configOptions: {
						showHintOnToggleOff: (currentAccount.hasTempFeature('mee_va_controlled_rollout') && !currentAccount.hasFreddyConfig('virtual_agent_portal_enabled')),
						hintMessage: enableFreddyAgentInfo,
						customComponentPath: 'admin/freddy-configs/additional-configs/portal-rollout-popup',
						renderComponentPath: 'admin/freddy-configs/additional-configs/support-portal-additional-config'
					}
				}
			],
		},
		{
			name: 'copilot',
			title: intl.t('freddy_configs.freddy_copilot'),
			description: intl.t('freddy_configs.copilot_desc'),
			configOptions:{
				icon: 'freddy-copilot'
			},
			subConfigs:[
				{
					name: 'writing_assistant',
					title: intl.t('freddy_configs.writing_assistant'),
					description: intl.t('freddy_configs.writing_assistant_desc'),
					isDisabled: !isFreddyCopilotEnabled,
					configOptions: {
						hintMessage: !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE
					}
				},
				{
					name: 'kbase_insights',
					title: intl.t('freddy_configs.kbase_insights'),
					description: intl.t('freddy_configs.kbase_insights_desc'),
					isDisabled: isKbaseInsightsGreyout,
					isHidden: !(currentAccount.isKbaseEnabled || isKbaseInsightsGreyout),
					configOptions: {
						showHintOnToggleOff: isKbaseInsightsEnabled,
						hintMessage: currentAccount.isKbaseEnabled ?  kbaseTopicRecomendationInfo : !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE,
						isInBeta: !isKbaseInsightsBetaTagDisabled,
					}
				},
				{
					name: 'sa_generator',
					title: intl.t('freddy_configs.solution_article_generator'),
					description: intl.t('freddy_configs.solution_article_generator_desc'),
					isDisabled: !isFreddyCopilotEnabled,
					configOptions: {
						hintMessage: !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE
					}
				},
				{
					name: 'response_suggester',
					title: intl.t('freddy_configs.reply_suggester'),
					description: intl.t('freddy_configs.reply_suggester_desc'),
					isDisabled: !isFreddyCopilotEnabled,
					configOptions: {
						hintMessage: !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE
					}
				},
				{ ...ticketSummaryMap() },
				{
					name: 'ticket_resolution_notes',
					title: intl.t('freddy_configs.resolution_note_generator'),
					description: intl.t('freddy_configs.resolution_note_generator_desc'),
					isDisabled: !isFreddyCopilotEnabled,
					configOptions: {
						hintMessage: !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE
					}
				},
				{
					name: 'similar_incident_suggester',
					title: intl.t('freddy_configs.similar_incident_suggester', { moduleType: 'Ticket' }),
					description: intl.t('freddy_configs.incident_suggester_desc', { moduleType: 'tickets' }),
					isHidden: currentAccount.isEsmCloudType,
					isDisabled: !(isFreddyCopilotEnabled || currentAccount.hasFreddyMigrationEnterpriseAddon),
					configOptions: {
						hintMessage: !(isFreddyCopilotEnabled || currentAccount.hasFreddyMigrationEnterpriseAddon) && PURCHASE_ADDON_MESSAGE,
						renderComponentPath: 'admin/freddy-configs/additional-configs/sts-consent-banner',
						showProcessingBadge: shouldShowStsProcessingBadge(currentAccount, freddyConfigsApiData),
					}
				},
				{
					name: 'initiating_change_suggester',
					title: intl.t('freddy_configs.initiating_change_suggester'),
					description: intl.t('freddy_configs.initiating_change_suggester_desc'),
					isDisabled: !isFreddyCopilotEnabled,
					isHidden: currentAccount.isEsmCloudType,
					configOptions: {
						hintMessage: !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE,
						isInBeta: true
					}
				},
				{
					name: 'ticket_field_suggester',
					title: intl.t('freddy_configs.ticket_field_suggester'),
					description: isTFSv2 ? intl.t('fs.tfs.config.tfs_config_desc') : intl.t('freddy_configs.ticket_field_suggester_desc'),
					isDisabled: !(isFreddyCopilotEnabled || currentAccount.hasFreddyMigrationEnterpriseAddon),
					configOptions: {
						hideWhenDeactivated: true,
						renderComponentPath: 'admin/freddy-configs/additional-configs/ticket-field-suggester',
						hintMessage: !(isFreddyCopilotEnabled || currentAccount.hasFreddyMigrationEnterpriseAddon)? PURCHASE_ADDON_MESSAGE : intl.t('freddy_configs.freddy_is_learning')
					}
				},
				{
					name: 'freddy_post_incident_report',
					title: intl.t('freddy_configs.freddy_post_incident_report'),
					description: intl.t('freddy_configs.freddy_post_incident_report_desc'),
					isDisabled: !isFreddyCopilotEnabled,
					isHidden: !(currentAccount.hasFeature('major_incident')),
					configOptions: {
						hintMessage: !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE
					}
				},
				{
					name: 'test_case_generator',
					title: intl.t('freddy_configs.test_case_generator'),
					description: intl.t('freddy_configs.test_case_generator_desc'),
					isDisabled: !isFreddyCopilotEnabled,
					isHidden: currentAccount.isEsmCloudType,
					configOptions: {
						titleTooltip: intl.t('freddy_configs.test_case_generator_tooltip'),
						hintMessage: !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE
					}
				},
				{
					name: 'translations',
					title: intl.t('freddy_configs.translator'),
					description: intl.t('freddy_configs.translator_desc'),
					isDisabled: !isFreddyCopilotEnabled,
					configOptions: {
						hintMessage: !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE
					}
				},
				{
					name: 'survey_assist',
					title: intl.t('freddy_configs.survey_assist'),
					description: intl.t('freddy_configs.survey_assist_desc'),
					isDisabled: !isFreddyCopilotEnabled,
					isHidden: !(currentAccount.hasTempFeature('csat_survey_serv')),
					configOptions: {
						hintMessage: !isFreddyCopilotEnabled && PURCHASE_ADDON_MESSAGE
					}
				}
			],
			allowed: true
		},
		{
			name: 'freddy_insights_section',
			title: intl.t('freddy_configs.freddy_insights'),
			description: intl.t('freddy_configs.insights_desc'),
			configOptions:{
				isInBeta: !isNewFreddyInsightsEnabled,
				icon: 'freddy-insights'
			},
			subConfigs:[
				{
					name: 'freddy_insights',
					title: intl.t('freddy_configs.conversational_insights'),
					description: intl.t('freddy_configs.conversational_insights_desc'),
					isDisabled: !isNewFreddyInsightsEnabled,
					configOptions: {
						showHintWhenEnabled: isNewFreddyInsightsEnabled,
						showHintWhenToggleOffState: isNewFreddyInsightsEnabled,
						hintMessage: (isNewFreddyInsightsEnabled && roleFrictionFreddyAccessInfo)
					}
				}
			],
			allowed: !currentAccount.isEsmCloudType ? isNewFreddyInsightsEnabled : true
		},
		{
			name: 'skills_section',
			allowed: isSkillFeatureEnabled,
			configOptions:{
				hidePanelHeader: true // Hide the panel header
			},
			subConfigs:[
				{
					name: 'agent_skills',
					toggleStateComponentPath: 'admin/freddy-configs/configs/skill-toggle-state'
				}
			],
		},
		{
			name: 'skillset_section',
			allowed: isSkillsetFeatureEnabled,
			configOptions:{
				hidePanelHeader: true // Hide the panel header
			},
			subConfigs:[
				{
					name: 'skillset',
					title: intl.t('freddy_configs.skillsets'),
					description: intl.t('freddy_configs.skillsets_desc'),
					configOptions: {
						hasNewTag: true
					}
				}
			]
		}
	];

	return config;
};

export {
  FREDDY_CONFIGS, CONFIG_API_PATH, NAME_FEATURE_MAP,VIRTUAL_AGENT_ROUTE,
  STATIC_CONFIGS, DISABLED_STATE, ENABLED_STATE, ACCOUNT_ATTR
};
