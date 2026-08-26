import Service, { inject as service } from '@ember/service';
import ENV from 'freshservice/config/environment';
import window from 'ember-window-mock';
import { reads } from 'macro-decorators';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { POD_LIST_NAMES } from 'freshservice/constants/marketplace-util';
import { NON_TIME_TRACKING_PLANS } from 'freshservice/constants/common/time-entries';

const SUSPENDED = 'suspended';
const ACTIVE = 'active';
export default class CurrentAccountService extends Service {
	@service store;
	@service cookies;

	installed_apps = [];

	get accountData(){
		return window.ACCOUNT_ATTRIBUTES.bootstrap;
	}

	// Sourced from the Redis key `TINYMCE_EDITOR_HOSTING_MODE` via
	// `modern_ui_helper#bootstrap_account`. Only `'cloud'` flips the editor to
	// Tiny Cloud; missing/empty/invalid values default to `'self-hosted'`.
	get tinyMceHostingMode() {
		return this.accountData.tinymce_editor_hosting_mode === 'cloud' ? 'cloud' : 'self-hosted';
	}

	get accountDateFormat() {
		return helpdeskDateFormats[this.dateFormat];
	}

	get isMultiWorkspaceMode() {
		return !this.isSingleWsMode;
	}

	get workspaceOrderedIds() {
		return this.accountData.workspaces_ids_ordered;
	}

	/*
        This method {hasTimeTrackingFeature} has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
    */
	// Used in TCPR modules, to find whether or not time tracking feature is available, as per the subscription plan
	get hasTimeTrackingFeature() {
		let currentPlan = this.subscription.subscription_plan;
		return !NON_TIME_TRACKING_PLANS.includes(currentPlan);
	}

	// Named as `msp` to keep it consistent with the legacy FE code check ```currentAccount.msp?```
	get msp() {
		return this.accountData.mode === 'msp';
	}

	get isEsmCloudType() {
		return this.cloudType?.name === 'ESM';
	}

	get isD42Enabled() {
		return this.hasTempFeature('itam_powered_from_device42');
	}

	get isTranslationImprovedUXEnabled() {
		return this.hasTempFeature('ai_copilot_translation_ux_improvements');
	}

	get isHamEnabled() {
		return this.isD42Enabled ? this.hasFeature('hardware_asset_management') : this.hasFeature('cmdb');
	}

	get isSamEnabled() {
		return this.isD42Enabled ? this.hasFeature('software_asset_management') : this.hasFeature('cmdb');
	}

	get hasMultiplePortals() {
		return this.portalsCount > 1;
	}

	get isAssetManagementEnabled() {
		return this.isD42Enabled
			? (this.hasFeature('hardware_asset_management') || this.hasFeature('software_asset_management'))
			: this.hasFeature('cmdb');
	}

	// TODO: Should not add copilot features as getter anymore. Should use only hasFreddyConfig method
	get isSAGeneratorEnabled() { return this.hasFreddyConfig('sa_generator_enabled') }
	get isTicketSummaryEnabled() { return this.hasFreddyConfig('ticket_summary_enabled') }
	get isTicketResolutionNotesEnabled() { return this.hasFreddyConfig('ticket_resolution_notes_enabled') }
	get isWritingAssistantEnabled() { return this.hasFreddyConfig('writing_assistant_enabled') }
	get freddyCopilotLicenseCount() { return this.hasFreddyConfig('freddy_copilot_lic_count') }
	get freddyCopilotUsedLicenseCount() { return this.hasFreddyConfig('freddy_copilot_used_lic_count') }
	get isResponseSuggesterEnabled() { return this.hasFreddyConfig('response_suggester_enabled') }
	get isFreddyConfigsEnabled() { return this.hasFreddyConfig('freddy_configs_enabled') }
	get hasFreddyInsightFeatureEnabled() { return this.hasFreddyConfig('freddy_insight_feature_enabled') }
	get hasFreddyInsightsConfigEnabled() { return this.hasFreddyConfig('freddy_insights_config_enabled') }
	get isTfsEnabled() { return this.hasFreddyConfig('is_tfs_enabled') }
	get hasFreddyInsightsEnabled() { return this.hasFreddyConfig('freddy_insights_enabled') }
	get hasVaSummarizeEnabled() { return this.hasFreddyConfig('va_summarize_enabled') }
	get showFreddyAIRoles() { return this.hasFreddyConfig('show_freddy_ai_roles') }
	get hasFreddyMigrationEnterpriseAddon() { return this.hasFreddyConfig('freddy_migration_enterprise_addon') }
	get skipFreddyAddonCheck() { return this.hasFreddyConfig('skip_freddy_addon_check') }
	get isSimilarIncidentSuggesterEnabled() { return this.hasFreddyConfig('similar_incident_suggester_enabled') }
	get isFreddyCopilotEnabled() { return this.hasFreddyConfig('freddy_copilot_enabled') }
	get isSurveyAssistEnabled() { return this.hasFreddyConfig('survey_assist_enabled') }
	get freddyAgentSkillState() { return this.hasFreddyConfig('freddy_agent_skill_state') }
	get isFreddyAgentSkillEnabled() { return this.hasFreddyConfig('freddy_agent_skill_enabled') }
	get isAgentSkillDataConfigured() { return this.hasFreddyConfig('agent_skills_configured') }
	get isFreddySkillsetEnabled() { return this.hasFreddyConfig('freddy_skillset_enabled') }


	@reads('accountData.language') language;
	@reads('accountData.portal.name') portalName;
	@reads('accountData.portal.template_preferences') portalTemplatePreference;
	@reads('accountData.portal.helpdesk_logo') helpdeskLogo;
	@reads('accountData.portal.fav_icon_url') favIconUrl;
	@reads('accountData.product') productName;
	@reads('accountData.installed_apps') installedApps;
	@reads('accountData.date_format') dateFormat;
	@reads('accountData.time_format') timeFormat;
	@reads('accountData.time_zone') timeZone;
	@reads('accountData.id') id;
	@reads('accountData.instance_id') instanceId;
	@reads('accountData.subscription') subscription;
	@reads('accountData.currency_symbol') currencySymbol;
	@reads('accountData.supported_languages') secondaryLanguages;
	@reads('accountData.custom_translations') customTranslations;
	@reads('accountData.marketplace.mkp_api_key') mkp_api_key;
	@reads('accountData.marketplace.mkp_region') mkp_region;
	@reads('accountData.full_domain') full_domain;
	@reads('accountData.organisation_domain') organisation_domain;
	@reads('accountData.marketplace.marketplace_encrypted_param') encryptedParam;
	@reads('accountData.marketplace.is_freshplugs_available') showFreshplugs;
	@reads('accountData.marketplace.pod') pod;
	@reads('accountData.marketplace.tenant_id') tenant_id;
	@reads('accountData.projects_under_migration') projectsUnderMigration;
	@reads('accountData.marketplace.auth_token') auth_token;
	@reads('accountData.marketplace.workspace_level_app_installation_enabled') workspace_level_app_installation_enabled;
	@reads('accountData.public_url_restricted') publicUrlRestricted;
	@reads('accountData.force_authn_for_public_url') forceAuthnForPublicUrl;
	@reads('accountData.is_freshid_v2_account') isFreshidV2Account;
	@reads('accountData.email_fonts') EmailFontSettings;
	@reads('accountData.is_thp_enabled') isThpEnabled; // try higher plan
	@reads('accountData.show_recommended_features') showRecommendedFeatures; // recommended cta
	@reads('accountData.has_sandbox_account') hasSandbox;
	@reads('accountData.is_sandbox_account') isSandbox;
	@reads('accountData.is_support_v2_account') isSupportV2;
	@reads('accountData.im_sandbox') isImSandbox;
	@reads('accountData.im_enabled') isImEnabled;
	@reads('accountData.im_detached_sandbox') isImDetachedSandbox;
	@reads('accountData.is_single_ws_mode') isSingleWsMode;
	@reads('accountData.more_than_one_workspace') hasMoreThanOneWorkspace;
	@reads('accountData.incident_enabled_workspaces') incidentEnabledWorkspaces;
	@reads('accountData.ams_enabled_workspaces') amsEnabledWorkspaces;
	@reads('accountData.major_incident_enabled_workspaces') majorIncidentEnabledWorkspaces;
	@reads('accountData.current_workspace_id') currentWorkspaceId;
	@reads('accountData.attachment_extension_config.extensions') allowedAttachmentExts;
	@reads('accountData.attachment_extension_config.allow_empty_extension') isEmptyAttachmentExtAllowed;
	@reads('accountData.primary_workspace_template_type') primaryWorkspaceTemplateType;
	@reads('accountData.can_switch_account_mode') canSwitchAccountMode;
	@reads('accountData.name') accountName;
	@reads('accountData.cloud_type') cloudType;
	@reads('accountData.freddy_ai_keys') freddyAiKeys;
	@reads('accountData.has_workflows_data') hasWorkflowsData;
	@reads('accountData.has_changes_data') hasChangesData;
	@reads('accountData.has_tickets_data') hasTicketsData;
	@reads('accountData.primary_workspace_ticket_id') primaryWorkspaceTicketId;
	@reads('accountData.first_change_id') firstChangeId;
	@reads('accountData.has_all_tickets_data') hasAllTicketsData;
	@reads('accountData.has_all_changes_data') hasAllChangesData;
	@reads('accountData.has_all_releases_data') hasAllReleasesData;
	@reads('accountData.has_cmdb_applications_data') hasApplicationsData;
	@reads('accountData.has_problems_data') hasProblemsData;
	@reads('accountData.delegate_eob_eof') delegateEobEof;
	@reads('accountData.change_sla_policy_enabled') isChangeSlaPolicyEnabled;
	@reads('accountData.writing_assistant_ga') writingAssistantGA;
	@reads('accountData.solution_folder_hierarchy_allowed') isSolutionFolderHierarchyAllowed;
	@reads('accountData.ticket_sharing_configs') ticketSharingConfigs;
	@reads('accountData.problem_sla_policy_enabled') isProblemSlaPolicyEnabled;
	@reads('accountData.shm_reports_enabled') isShmReportsEnabled;
	@reads('accountData.na_region_signup') NARegionSignup;
	@reads('accountData.solution_articles') solutionArticles;
	@reads('accountData.freddy_configs') freddyFeatures;
	@reads('accountData.system_user') systemUser;
	@reads('accountData.max_workspaces_limit') maxWorkspacesLimit;
	@reads('accountData.old_sandbox') hasOrIsOldSandboxAccount;
	@reads('accountData.multiturn_support_in_slack_channel') isMultiturnSupportInSlackChannel;
	@reads('accountData.list_auto_refresh_delay') listAutoRefreshDelay;
	@reads('accountData.subscription_creation_failed') isSubscriptionCreationFailed;
	@reads('accountData.csat_survey') csatSurvey;
	@reads('accountData.region') region;
	@reads('accountData.shard_region') shardRegion;
	@reads('accountData.mode') mode;
	@reads('accountData.is_employee_onboarding_enabled') isEmployeeOnboardingEnabled;
	@reads('accountData.journeys_enabled') journeysEnabled;
	@reads('accountData.virtual_agent_with_esm') virtualAgentEnabled;
	@reads('accountData.chat_ai_agent_studio_enabled') chatAiAgentStudioEnabled;
	@reads('accountData.portal.id') portalId;
	@reads('accountData.dew_styles_path') dewStylesPath;
	@reads('accountData.modern_text_editor_enabled_previously') modernTextEditorEnabledPreviously;
	@reads('accountData.dew_freddy_icon_enabled') dewFreddyIconEnabled;
	@reads('accountData.kbase_insights_temp_flag_enabled') kbaseInsightsTempFlagEnabled;
	@reads('accountData.freddy_configs.kbase_insights_toggle_eligible') isKbaseEnabled;
	@reads('accountData.freddy_configs.kbase_insights_page_visible') kbaseInsightsPageVisible;
	@reads('accountData.freddy_configs.kbase_insights_config') hasKbaseInsightsConfig;
	@reads('accountData.portal.va_testing_config') portalTestingConfig;
	@reads('accountData.assignment_policy_enabled_workspaces') assignmentPolicyEnabledWorkspaces;
	@reads('accountData.checklist_enabled') checklistEnabled;
	@reads('accountData.portals_count') portalsCount;

	constructor() {
		super(...arguments);

		// as constants need to choose the translation key between msp & non msp, we are adding this
		ENV.APP.mspEnabled = this.hasFeature('msp_plugin');

		// set workspaces store data
		this.store.pushPayload({'workspaces': this.accountData.workspaces});
	}

	hasFeature(feature) {
		return this.accountData.features.indexOf(feature) > -1;
	}

	hasWorkspaceFeature(feature) {
		return this.accountData?.workspace_features.indexOf(feature) > -1;
	}

	hasAnyFeature(...features) {
		return features.some(feature => this.accountData.features.includes(feature));
	}

	isCurrentWsIncidentEnabled() {
		return this.incidentEnabledWorkspaces.indexOf(this.currentWorkspaceId) > -1;
	}

	isCurrentWsMajorIncidentEnabled() {
		return this.majorIncidentEnabledWorkspaces?.includes(this.currentWorkspaceId);
	}

	isMajorIncidentEnabledWorkspace(wsId) {
		return this.majorIncidentEnabledWorkspaces?.includes(wsId);
	}

	isAMSEnabledWorkspace(wsId){
		return this.amsEnabledWorkspaces?.includes(wsId);
	}

	getWorkspaceNameById(id) {
		const workspace = this.accountData.workspaces.find(workspace => workspace.id === id);
		return workspace?.name;
	}

	hasAllFeatures(...features) {
		return features.every(feature => this.accountData.features.includes(feature));
	}

	hasTempFeature(feature) {
		return this.accountData.temp_features && this.accountData.temp_features[feature];
	}

	getCsrfToken() {
		return window.USER_ATTRIBUTES.meta.csrf_token || document.getElementsByName("csrf-token")[0].content;
	}

	getPodRegion() {
		return POD_LIST_NAMES[this.pod.toLowerCase()];
	}

	isSuspended() {
		return this.subscription && this.subscription.state === SUSPENDED;
	}

	isActive() {
		return this.subscription && this.subscription.state === ACTIVE;
	}

	getTinyMceContentCss() {
		const base = this.dewStylesPath;
		return [`${base}/colors.css`, `${base}/numbers.css`, `${base}/fonts.css`];
	}

	overrideAccountAttribute(attribute, value){
		/**
		 * *Updating ACCOUNT_ATTRIBUTES below as any new changes to ACCOUNT_ATTRIBUTES will be updated in backend but will reflect on Frontned only on Full page reload.
		 * TODO: This needs to revisited and use a approach without modifying the global object.
		 * ?Ref: https://github.com/freshdesk/itildesk/pull/18176/files/9a0c55edf923e528605f69cf4f4c2d81f3e29974#r1271386274
		 */

		if(!window.ACCOUNT_ATTRIBUTES) return;

		window.ACCOUNT_ATTRIBUTES.bootstrap[attribute] = value;
	}

	hasFreddyConfig(configName) {
		/**
		 * Sample usage: currentAccount.hasFreddyConfig('freddy_translations_enabled')
		 * Account Data will return value stored for the flag passed related to freddy feature
		*/
		return this.freddyFeatures?.[configName];
	}
	// Additional methods goes here ...

	/**
	 * Feature flag explanations :
	 * 1. `agent_cannot_add_requester`
	 *			- Restrict agents from creating new requester in new/edit form of ticket, change, problem
	 *      - Allow agents to perform non-agent(requester) search in requester field in new/edit form of ticket, change, problem
	 */
}
