/* eslint-disable ember/no-get */
import Service, { inject as service } from '@ember/service';

import { A } from '@ember/array';
import { set, get } from '@ember/object';
import { capitalize } from '@ember/string';
import { getContext } from '@ember/test-helpers';
import moment from 'moment';
import { GLOBAL_WORKSPACE_DISPLAY_ID, WORKSPACE_STATES, GLOBAL_WORKSPACE_TEMPLATE_TYPE } from 'freshservice/constants/workspace/common';

const userData = {
	language: 'en',
};

const getUserStub = () => {
	// eslint-disable-next-line ember/no-classic-classes
	return Service.extend({
		// eslint-disable-next-line
		moment: { moment },
		userId: 1,
		userName: 'Support Test',
		userEmail: 'sample@freshservice.com',
		privileges: A([]),
		scopes: A([]),
		esm_scopes: A([]),
		scoped_privileges: null,
		timeZone: 'Chennai',
		language: 'en',
		isRtl: false,
		groups: A([]),
		businessCalendar: null,
		starred_ticket_filters: A([]),
		groups_with_manage_ticket_privilege: A([]),
		groups_and_scope_with_view_change_privilege: null,
		unaccessible_secret_groups: A([]),
		userData,
		currentAccount: service(),
		store: service(),
		workspace_ids: A([]),

		set perPageCount(perPage) {
			set(this, 'userData.preferences.per_page_count', perPage);
		},

		get perPageCount() {
			// eslint-disable-next-line ember/no-get
			return get(this, 'userData.preferences.per_page_count');
		},

		hasAbility(privilege) {
			return this.privileges.indexOf(privilege) > -1;
		},

		hasAbilities(abilities) {
			return this.privileges.includes(...abilities);
  },

		hasScope(scope) {
			return this.scopes.indexOf(scope) > -1;
		},

		hasScopes(scopes) {
			return this.scopes.some(scope => scopes.indexOf(scope) > -1) ||
					this.esm_scopes.some(scope => scopes.indexOf(scope) > -1);
		},

		setStarredViews(views, module) {
			set(
				this,
				`starred_${module}_filters`,
				views[`starred_${module}_filters`]
			);
		},

		getStarredViews(module) {
			let starredFilters = get(this, `starred_${module}_filters`);
			return starredFilters.map((id) => id.toString());
		},

		getPreferredTableView(module) {
			return get(this, `userData.preferences.${module}_ui_preference`);
		},

		setPreferredTableView(module, preference) {
			return set(this, 'userData.preferences', {
				...this.userData.preferences,
				[`${module}_ui_preference`]: preference
			})
		},

		hasScopedAbilities(abilities, model) {
			abilities = Array.isArray(abilities) ? abilities : [abilities];
			// eslint-disable-next-line
			for (let scope in this.scoped_privileges) {
				if (this.scoped_privileges[scope].includes(...abilities)) {
					switch (scope) {
						case '0': // scope: 0 - Global access;
							return true;
						case '1': // scope: 1 - Access to all group he is a part of
						{
						// scope: 1 - Access to all group he is a part of
							if(model.constructor.modelName === 'article')
							{
								return (model.groupId.length === 0) || model.groupId.filter((groupId) => this.groups.includes(groupId)).length;
							} else {
								return (model.groupId.length !== 0) && model.groupId.filter((groupId) => this.groups.includes(groupId)).length;
							}
						}
						case '2': // scope: 2 - Access to specific groups he is part of(As user role is defined)
							if (
								this.currentAccount &&
								this.currentAccount.features.includes('advanced_access_control')
							) {
								let privilegedGroups =
									this.privileged_groups[abilities[0]] || [];
									if(model.constructor.modelName === 'article')
									{
										return (model.groupId.length === 0) || model.groupId.filter(groupId => privilegedGroups.includes(groupId)).length;
									} else {
										return (model.groupId.length !== 0) && model.groupId.filter(groupId => privilegedGroups.includes(groupId)).length;
									}
							} else {
								continue;
							}
						// scope: 3 - Restricted access
						case '3':
							var userId = model.userId || model.responderId || model.agentId;
							return userId === this.userId;
					}
					return false;
				}
			}
			return false;
		},

		yirVideoUrl: "https://materials.idomoo.com/2034/0000/72skl1v1fk32q1qpk362om3hk2mb39333d1o3g20r38e.mp4",

		hasGlobalAbilities(privilege) {
			return this.scoped_privileges["0"].includes(privilege)
		},

		hasBetaFeatureEnabled(featureName, userPreferenceKey) {
			return this.currentAccount.hasTempFeature(featureName) && get(this, `userData.preferences.${userPreferenceKey}`);
		},

		hasWritingAssistantEnabled(workspaceId) {
			return this.currentAccount.isWritingAssistantEnabled && (this.hasAbility('ai_writing_assistant', workspaceId) || this.currentAccount.skipFreddyAddonCheck);
		},

		isCopilotSidebarEnabled(model) {
			return this.hasScopedAbilities(['similar_incident_suggester'], model);
		},

		getPrivilegedWorkspaces(privilege, includeGlobal = false, includeDraft = true) {
			const workspaceIds = (get(this, 'userData.privileged_workspaces') || {})[privilege] || [];
			const workspaces = this.store.peekAll('workspace');
			const excludeStates = [WORKSPACE_STATES.ARCHIVED, !includeDraft && WORKSPACE_STATES.DRAFT];
			const unaccessibleWorkspaceIds = get(this, 'userData.unaccessible_workspace_ids') || [];

			if (workspaceIds.includes(GLOBAL_WORKSPACE_DISPLAY_ID)) {
				return workspaces.filter(workspace => {
					return (includeGlobal || workspace.templateType !== GLOBAL_WORKSPACE_TEMPLATE_TYPE) &&
					!excludeStates.includes(workspace.state) && !unaccessibleWorkspaceIds.includes(+workspace.id)
				});
			}
			return workspaces.filter(workspace => workspaceIds.includes(+workspace.id) && !unaccessibleWorkspaceIds.includes(+workspace.id));
		},

		getPrivilegedWorkspaceIds(privilege) {
			return (get(this, 'userData.privileged_workspaces') || {})[privilege] || [];
		},


		get groupsWithManageTicketPrivilege() {
			return this.groups_with_manage_ticket_privilege;
		},

		get groupsAndScopeWithViewChangePrivilege() {
			return this.groups_and_scope_with_view_change_privilege || {};
		},

		get unaccessibleSecretGroups() {
			return this.unaccessible_secret_groups;
		}

	});
};

const stubCurrentUser = (extendService = {}) => {
	let context = getContext();
	let { owner } = context;

	let currentUserService = getUserStub().extend(extendService);
	owner.unregister('service:current-user');
	owner.register("service:current-user", currentUserService);
};

const setUserThemePreference = (themePreference) => {
	let context = getContext();
	let { owner } = context;

	let currentUserService = owner.lookup('service:current-user');
	if (!currentUserService.userData.preferences) {
		currentUserService.userData.preferences = {};
	}
	currentUserService.userData.preferences.theme_preference = themePreference;
	var themePreferenceUpdatedEvent = new CustomEvent('FS::ThemePreferenceUpdated', { detail: { themePreference } });
	document.dispatchEvent(themePreferenceUpdatedEvent);
};

export { stubCurrentUser, setUserThemePreference };
