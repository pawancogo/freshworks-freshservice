import { get, set, computed } from '@ember/object';
import { reads, readOnly } from '@ember/object/computed';
import Service, { inject as service } from '@ember/service';
import { GLOBAL_WORKSPACE_DISPLAY_ID, WORKSPACE_STATES, GLOBAL_WORKSPACE_TEMPLATE_TYPE, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { SPLITTED_PRIVILEGES_MAPPING } from 'freshservice/constants/admin/roles/common';
import { capitalize } from '@ember/string';

/**
 * This Service is used to get the details of the current user throughout the app.
 *
 * @module Services
 * @class current-user
 * @public
 */

//IMPORTANT: When adding other ember scoped module add its user attr name here if not default
const MODULE_ATTR_NAME_COLLECTION = {
	'ticket': {
		userAttrName: 'responderId',
		groupAttrName: 'groupId'
	},
	'article': {
		userAttrName: 'userId',
		groupAttrName: 'groupId'
	},
	'default': {
		userAttrName: 'agentId',
		groupAttrName: 'groupId'
	}
}

// Secret groups restriction is applicable only for below entities
// more info -  https://support.freshservice.com/en/support/solutions/articles/50000003479-maintain-confidentiality-of-sensitive-data-using-restricted-groups)
const SECRET_GROUPS_SUPPORTED_ENTITY = ['ticket']

// canIncludeGlobalWsForScopedPrivileges is overridden in MSPCurrentUser service
// But we are not using extendForMSP decorator here because we are not having es6 classes we are extending the service directly
// We will convert this to es6 class and will use extendForMSP decorator there https://github.com/freshdesk/itildesk/pull/36190
export default Service.extend({
	userId: reads('userData.user_id'),
	userName: reads('userData.user_name'),
	userEmail: reads('userData.user_email'),
	signUpUserNotVerified: reads('userData.signup_user_not_verified'),
	avatarUrl: reads('userData.avatar_url'),
	language: reads('userData.language'),
	locale: reads('userData.locale'),
	timeZone: reads('userData.time_zone'),
	timeFormat: reads('userData.time_format'),
	groups: reads('userData.groups'),
	unaccessibleSecretGroups: reads('userData.unaccessible_secret_groups'),
	groupsAndScopeWithViewChangePrivilege: reads('userData.groups_and_scope_with_view_change_privilege'),
	groupsWithManageTicketPrivilege: reads('userData.groups_with_manage_ticket_privilege'),
	hasActiveFreshId: reads('userData.has_active_freshid'),
	isAssumedUser: reads('userData.is_assumed_user'),
	preferences: reads('userData.preferences'),
	privileges: reads('userData.privileges'),
	isAdmin: reads('userData.is_admin'),
	isAgent: reads('userData.is_agent'),
	auth_token: reads('userData.auth_token'),
	currentAccount: service(),
	moment: service(),
	store: service(),
	hasDefaultDashboard: reads('userData.has_default_dashboard'),
	isRtl: false, // gets set in ApplicationRoute
	showNPSSurvey: reads('userData.show_nps_survey'),
	userFirstname: reads('userData.firstname'),
	userLastname: reads('userData.lastname'),
	userRoles: reads('userData.roles'),
	freshSurveyId: reads('userData.survey_id'),
	freshSurveyCollectorId: reads('userData.survey_collector_id'),
	userCreatedAt: reads('userData.user_created_at'),
	yirVideoUrl: reads('userData.yir_video_url'),
	sysAdminBanner: reads('userData.is_sys_admin_banner_enabled'),
	rtsToken: reads('userData.rts_token'),
	isPlayGod: reads('userData.is_play_god'),
	businessCalendar: reads('userData.business_calendar'),
	isWSPlayGod: reads('userData.is_ws_play_god'),
	isBusinessAgent: reads('userData.is_business_agent'),
	isOnboardingInitiator: reads('userData.is_onboarding_initiator'),
	isOffboardingInitiator: reads('userData.is_offboarding_initiator'),
	isWsOnboardingEnabled: reads('userData.is_ws_onboarding_enabled'),
	isSignupUser: reads('userData.is_signup_user'),
	isInsightsSettingsEnabled: reads('userData.is_insights_settings_enabled'),
	workspaceIds: readOnly('userData.workspace_ids'),
	copilotSidebarEnabledForAddon: reads('userData.copilot_sidebar_enabled_for_addon'),
	copilotSidebarEnabledForException: reads('userData.copilot_sidebar_enabled_for_exception'),

	init(){
		this._super(...arguments);
		set(this, 'userData', window.USER_ATTRIBUTES.agent);
		// set permissible_scoped_modules as scopes; for esm scopes is empty
		set(this, 'userData.scopes', this.userData?.permissible_scoped_modules);
		set(this, 'userData.esm_scopes', this.userData?.esm_scopes);
	},

	istwentyFourHrFormat: computed(function() {
		return this.timeFormat === '24h';
	}),

	userTimeFormat: computed(function () {
		return this.get('istwentyFourHrFormat') ? 'HH:mm' : 'hh:mm A';
	}),

	setStarredViews(views, module) {
		// API stores as filters, UI stores as views to be consistent across modules
		set(this, `userData.preferences.starred_${module}_filters`, views[`starred_${module}_filters`]);
	},

	getStarredViews(module) {
		// API stores as filters, UI stores as views to be consistent across modules
		let starredViews = get(this, `userData.preferences.starred_${module}_filters`) || [];
		return starredViews.map((id) => id.toString());
	},

	set perPageCount(perPage) {
		set(this, 'userData.preferences.per_page_count', perPage);
	},

	get perPageCount() {
		return get(this, 'userData.preferences.per_page_count');
	},

	get canIncludeGlobalWsForScopedPrivileges() {
		return false;
	},

	get themePreference() {
		return this.userData?.preferences?.theme_preference || 'light';
	},

	get isDarkTheme() {
		return this.themePreference === 'dark' ||
			(this.themePreference === 'system' && window.matchMedia?.('(prefers-color-scheme: dark)').matches);
	},

	isCopilotSidebarEnabled(model) {
		if (!model?.constructor?.modelName) {
			return false;
		}
		const moduleName = model.constructor.modelName;
		const groupKey = this.getAttrNameByModule(moduleName, 'groupAttrName');
		const userKey = this.getAttrNameByModule(moduleName, 'userAttrName');
		const scopeModel = {
			workspaceId: model.workspaceId,
			constructor: model.constructor,
			[groupKey]: model.changedAttributes?.()?.groupId?.[0] || model[groupKey],
			[userKey]: model[userKey],
		};
		return (
			this.copilotSidebarEnabledForException || 
			(this.copilotSidebarEnabledForAddon && this.hasScopedAbilities(['similar_incident_suggester'], scopeModel))
		);
	},

	getPreferredTableView(module) {
		return get(this, `userData.preferences.${module}_ui_preference`);
	},

	setPreferredTableView(module, preference) {
		// Full object overwrite is necessary for triggering change in nested attribute
		return set(this, 'userData.preferences', {
			...this.userData.preferences,
			[`${module}_ui_preference`]: preference
		})
	},

	getPrivilegedWorkspaceIds(privilege) {
		return (get(this, 'userData.privileged_workspaces') || {})[privilege] || [];
	},

	getPrivilegedWorkspaces(privilege, includeGlobal = false, includeDraft = true) {
		const workspaceIds = (get(this, 'userData.privileged_workspaces') || {})[privilege] || [];
		const workspaces = this.store.peekAll('workspace');
		const excludeStates = [WORKSPACE_STATES.ARCHIVED, !includeDraft && WORKSPACE_STATES.DRAFT];
		const unaccessibleWorkspaceIds = get(this, 'userData.unaccessible_workspace_ids') || [];
		const isValidWorkspace = (ws) => !excludeStates.includes(ws.state) && !unaccessibleWorkspaceIds.includes(+ws.id);

		if (workspaceIds.includes(GLOBAL_WORKSPACE_DISPLAY_ID)) {
			return workspaces.filter(ws => (includeGlobal || ws.templateType !== GLOBAL_WORKSPACE_TEMPLATE_TYPE) && isValidWorkspace(ws));
		}
		return workspaces.filter(ws => workspaceIds.includes(+ws.id) && isValidWorkspace(ws));
	},

	hasAbility(privilege, workspaceId, extraOptions = { excludeGlobalWS: false }) {
		let [resolvedPrivilege] = this.resolvePrivilegeIfSplitted([privilege]);
		const allPrivilegedWorkspaces = this.userData?.privileged_workspaces;
		const privilegedWorkspaces = allPrivilegedWorkspaces && allPrivilegedWorkspaces[resolvedPrivilege] || [];

    let { excludeGlobalWS } = extraOptions;
    const WORKSPACE_IDS = Array.isArray(workspaceId) && workspaceId?.length ? workspaceId.map(id => +id) : [+workspaceId];
    if (!excludeGlobalWS) { // check for globalWS by default, unless excludeGlobalWS is set to true
      WORKSPACE_IDS.push(GLOBAL_WORKSPACE_DISPLAY_ID);
    }

		if (workspaceId) {
			return privilegedWorkspaces?.length && WORKSPACE_IDS.some(_workspaceId => privilegedWorkspaces.includes(_workspaceId));
		} else {
			return privilegedWorkspaces?.length;
		}
	},

	resolvePrivilegeIfSplitted(privileges) {
		let resolvedPrivileges = privileges.map((privilege) => {
			if (SPLITTED_PRIVILEGES_MAPPING[privilege] && !this.currentAccount.hasTempFeature(SPLITTED_PRIVILEGES_MAPPING[privilege].flag)) {
				return SPLITTED_PRIVILEGES_MAPPING[privilege].old_privilege;
			}
			return privilege;
		});
		return resolvedPrivileges;
	},

	hasAbilities(abilities, workspaceId) {
		return abilities.some(ability => this.hasAbility(ability, workspaceId));
	},

	hasScope(scope){
		return this.userData?.esm_scopes?.includes(scope);
	},

	hasScopes(scopes) {
		return this.userData?.scopes?.some(scope => scopes.indexOf(scope) > -1) ||
				this.userData?.esm_scopes?.some(scope => scopes.indexOf(scope) > -1);
	},

	doesCurrentUserOwnsItem(model, userAttrName) {
		const modelUserValue = model[userAttrName];
		return modelUserValue && modelUserValue === this.userId;
	},

	getPrivilegeWorkspaceValue(modelWorkspaceId) {
		return (!this.currentAccount.hasTempFeature('msp_client_acl') && this.currentAccount.msp) ? GLOBAL_WORKSPACE_DISPLAY_ID : (this.currentAccount.isMultiWorkspaceMode ? modelWorkspaceId : PRIMARY_WORKSPACE_DISPLAY_ID)
	},

	// Use this method instead of hasAbilities method to check the ability for pages like show where privilege needs to be checked for an object ex: a specific ticket
	// hasAbilities can be used for index pages where privilege needs to be checked for collection of objects.
	// Applies only for scoped modules
	// There is special handling for solutions because for solutions when folder is accessible by all groups the managing group ids is empty,
	// so in that case group scope agent should be able to access that folder and groups check not needed if folder is accessible by all groups
	hasScopedAbilities(abilities, model) {
		let resolvedAbilities = this.resolvePrivilegeIfSplitted(abilities);
		let workspaceValue = this.getPrivilegeWorkspaceValue(model.workspaceId);
		let scopedPrivileges = this.userData?.scoped_privileges;
		let workspacePrivilegesMap = {[workspaceValue]: scopedPrivileges[workspaceValue]};
		if (this.canIncludeGlobalWsForScopedPrivileges) {
			workspacePrivilegesMap[GLOBAL_WORKSPACE_DISPLAY_ID] = scopedPrivileges[GLOBAL_WORKSPACE_DISPLAY_ID];
		}
		const userAttrName = this.getAttrNameByModule(model.constructor.modelName, 'userAttrName');
		const groupAttrName = this.getAttrNameByModule(model.constructor.modelName, 'groupAttrName');
		const modelGroupValue = model[groupAttrName];
		for(const [workspaceId, scopedPrivileges] of Object.entries(workspacePrivilegesMap)) {
			// scopedPrivileges = {"0": [:view_solution], "1": [], "2": [:publish_soltion]} - privileges are scoped as part of new access_control
			// eslint-disable-next-line
			for (const scope in scopedPrivileges) {
				if (scopedPrivileges[scope].includes(...resolvedAbilities))
				{
					switch (scope) {
						case "0":
							return this.hasSecretGlobalAccess(model.constructor.modelName, modelGroupValue);
						case "1":
							{
								// scope: 1 - Access to all group he is a part of
								// eslint-disable-next-line ember/no-get
								let user_groups = get(this,'userData.groups');
								if (model.constructor.modelName === 'article')
								{
									return (model.groupId.length === 0) || model.groupId.filter(groupId => user_groups.includes(groupId)).length || this.doesCurrentUserOwnsItem(model, userAttrName);
								} else {
									return (modelGroupValue && user_groups.includes(modelGroupValue)) || this.doesCurrentUserOwnsItem(model, userAttrName);
								}
							}
						case "2":
							// scope: 2 - Access to specific groups he is part of(As user role is defined)
							// eslint-disable-next-line ember/no-get
							if (get(this, 'currentAccount.accountData.features').includes("advanced_access_control"))
							{
								let privilegedGroups = this.userData?.privileged_groups[resolvedAbilities[0]][workspaceId] || [];
								if (model.constructor.modelName === 'article')
								{
									return (model.groupId.length === 0) || model.groupId.filter(groupId => privilegedGroups.includes(groupId)).length || this.doesCurrentUserOwnsItem(model, userAttrName);
								} else {
									return (modelGroupValue && privilegedGroups.includes(modelGroupValue)) || this.doesCurrentUserOwnsItem(model, userAttrName);
								}
							}
							else
								continue;
						case "3":
							// scope: 3 - Restricted access
							return this.doesCurrentUserOwnsItem(model, userAttrName);
					}
					return false;
				}
			}
		}
		return false;
	},

	hasGlobalAbilities(privilege, model) {
		let scopedPrivileges = get(this, 'userData.scoped_privileges');
		scopedPrivileges = scopedPrivileges[model.workspaceId];
		return scopedPrivileges && scopedPrivileges["0"].includes(privilege);
	},

	hasBetaFeatureEnabled(featureName, userPreferenceKey) {//unused as of aug 2022
		return this.currentAccount.hasTempFeature(featureName) && get(this, `userData.preferences.${userPreferenceKey}`);
	},

	getAttrNameByModule(module, attrName) {
		//IMPORTANT: When adding other ember scoped module add its user attr name here if not default
		const moduleAttrNameObj = MODULE_ATTR_NAME_COLLECTION[module] || MODULE_ATTR_NAME_COLLECTION['default'];
		return moduleAttrNameObj[attrName];
	},

	hasWritingAssistantEnabled(workspaceId) {
		return this.currentAccount.isWritingAssistantEnabled && (this.hasAbility('ai_writing_assistant', workspaceId) || this.currentAccount.skipFreddyAddonCheck);
	},

	/**
	 * Method to check if the user with global access level, has scoped_privilege access to entity
	 * if entity doesn't support secret_group(SECRET_GROUPS_SUPPORTED_ENTITY) - By default user will have the access
	 * If secret_gropus features is not enabled - By default user will have the access
	 * if entityGroupValue is not set - By default user will the access
	 * @param {string} modelName : string - ember data model name
	 * @param {number} modelGroupValue : number - entity group value
	 * @returns { Boolean }
	 */
	hasSecretGlobalAccess(modelName, modelGroupValue) {
		// if secret_groups feature enabled for the account
		let isSecretGroupsFeatureEnabled = this.currentAccount.hasFeature('secret_groups');
		// SECRET_GROUPS_SUPPORTED_ENTITY is array of entity names, that is supporting secret_groups
		let doesEntitySupportSecretGroups = SECRET_GROUPS_SUPPORTED_ENTITY.includes(modelName);
		// If the current user is part of secret_groups or not, unaccessibleSecretGroups - has the list of groups that user doesn't have access to it.
		let isGroupInaccessibleToUser = this.unaccessibleSecretGroups.includes(modelGroupValue);
		return doesEntitySupportSecretGroups && isSecretGroupsFeatureEnabled && modelGroupValue ? !isGroupInaccessibleToUser : true
	}
});
