import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { htmlSafe } from '@ember/template';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';

import { API_URLS, MAX_GROUPS_TO_SHOW, MAX_ROLES_TO_SHOW, TOAST_MESSAGES, GROUP_SCOPES, WS_ROLES_SCOPE_LEVELS, WORKSPACE_MANAGER_ROLES } from 'freshservice/constants/workspace/common';
import { FREDDY_AI_COPILOT_PRIVILEGES } from "freshservice/constants/admin/roles/common";
import { validateRoles, constructRolesRequestData, getRolesScopeOperators } from 'freshservice/utils/workspaces-utils';
import { deepCloneNestedObject } from 'freshservice/utils/common';

export default class AgentDetailsComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;

	@tracked isExpanded = false;
	@tracked allGroups = [];
	@tracked memberGroups = [];
	@tracked observerGroups = [];
	@tracked currentAgentRoles = [];
	@tracked editAgentsModal = false;
	@tracked showAllGroupsOrRolesModal = false;
	@tracked modifiedRolesPermissionModal = false;
	@tracked isMemberGroup = false;
	@tracked showGroups = false;
	@tracked roles = [];
	@tracked groupsListToShowInModal = [];
	@tracked showGroupRemovalConfirmInfo = false;
	@tracked modifiedRolesPermissions = [];
	@tracked showFreddyCopilotLicenseExhaustedText = false;
	@tracked showPromoteDemoteModal = false;
	@tracked isManagerDemotedToAgent = false;
	@tracked isAgentPromotedToWorkspaceManager;
	@tracked managerSubRole = this.agentData['license_type'] === 'it_agent' ? WORKSPACE_MANAGER_ROLES[this.currentAccount.isEsmCloudType ? 'business_agent' : 'it_agent'][0] : 'IT/Business Team Supervisor';

	isGroupsUpdated = false;
	isRolesUpdated = false;
	updatedRoleFields = [];
	maxGroupsToBeShown = MAX_GROUPS_TO_SHOW;
	maxRolesToBeShown = MAX_ROLES_TO_SHOW;
	agentData = this.args.agent;
	workspaceModel = this.args.workspaceModel;
	updatedMemberGroups = [];
	updatedObserverGroups = [];
	gotGroupsAndRolesData = false;
	freddyAIRoles = [];

	scope = getRolesScopeOperators(this.intl).reduce((scopes, scope)=>{
		scopes[scope.value] = scope.text;
		return scopes;
	}, {});

	get limitedMemberGroups() {
		return this.memberGroups.slice(0, this.maxGroupsToBeShown);
	}

	get isClientAclEnabled() {
		return this.currentAccount.hasTempFeature('msp_client_acl');
	}

	get limitedObserverGroups() {
		return this.observerGroups.slice(0, this.maxGroupsToBeShown);
	}

	get limitedRoles() {
		return this.roles.slice(0, this.maxRolesToBeShown);
	}

	get remainingMemberGroups() {
		return this.memberGroups.length - this.maxGroupsToBeShown;
	}

	get remainingObserverGroups() {
		return this.observerGroups.length - this.maxGroupsToBeShown;
	}

	get remainingRoles() {
		return this.roles.length - this.maxRolesToBeShown;
	}

	get alreadyHaveFreddyRole() {
		return this.currentAgentRoles.some(role => this.freddyAIRoles.includes(String(role.fieldName)));
	}

	get promoteDemoteConfig() {
		let userConfig = { user_name: this.agentData.name, sub_role: this.managerSubRole, ws_admin: "Workspace Admin" };
		if (this.isManagerDemotedToAgent) {
			return {
				title: this.intl.t('fs.workspaces.remove_workspace_manager', userConfig),
				description: this.intl.t('fs.workspaces.remove_workspace_manager_desc', userConfig)
			}
		}
		return {
			title: this.intl.t('fs.workspaces.elevate_workspace_manager', userConfig),
			description: this.intl.t('fs.workspaces.elevate_workspace_manager_desc', userConfig)
		};
	}

	get isManagerModal() {
		return this.args.sectionName === 'manager-list';
	}

	get editModalHeaderConfig() {
		return {
			title: this.isManagerModal ? 'fs.workspaces.edit_workspace_manager' : 'fs.common.edit_agent',
			description: `fs.workspaces.${this.isManagerModal ? 'edit_manager_desc' : 'edit_agent_desc'}`
		}
	}

	get disableAgentRemoveBtn() {
		return !this.args.canEditAgents || (this.isManagerModal && this.args.restrictManagerRemoval);
	}

	constructor() {
		super(...arguments);
		if(this.args.expandIntially && this.args.canViewAgentsGroupsAndRoles) {
			this.showHideGroupsAndRoles();
		}
	}

	@action
	showAllGroups(isMemberGroup) {
		this.groupsListToShowInModal = isMemberGroup ? this.memberGroups : this.observerGroups;
		this.isMemberGroup = isMemberGroup;
		this.showGroups = true;
		this.showAllGroupsOrRolesModal = true;
	}

	@action
	showAllRoles() {
		this.showGroups = false;
		this.showAllGroupsOrRolesModal = true;
	}

	@action
	onGroupsAddOrChange(memberGroups, observerGroups) {
		this.updatedMemberGroups = memberGroups;
		this.updatedObserverGroups = observerGroups;
		this.allGroups = this.updatedMemberGroups.concat(this.updatedObserverGroups);
		this.isGroupsUpdated = true;
	}

	@action
	onAgentDetailsEdit() {
		if(this.gotGroupsAndRolesData) {
			this.setAgentDetailsForModal();
		} else {
			this.getAgentGroupsAndRolesData.perform(true);
		}
	}

	setAgentDetailsForModal() {
		this.allGroups = this.memberGroups.concat(this.observerGroups);
		this.currentAgentRoles = this.constructRoleData(this.roles);
		this.updatedRoleFields = this.currentAgentRoles;
		this.isGroupsUpdated = false;
		this.isRolesUpdated = false;
		this.editAgentsModal = true;
		this.showGroupRemovalConfirmInfo = false;
	}

	disableRoleRemoval(role) {
		if (!this.isManagerModal || !this.args.restrictManagerRemoval) return false;
		let licenseType = this.agentData['license_type'];
		let managerRoles = licenseType === 'business_agent' || this.currentAccount.isEsmCloudType
			? Object.values(WORKSPACE_MANAGER_ROLES).flat()
			: WORKSPACE_MANAGER_ROLES[this.agentData.license_type] || [];
		return managerRoles.includes(role);
	}

	@action
	handleGroupRemovalConfirmation(canShow) {
		this.showGroupRemovalConfirmInfo = canShow;
	}

	constructRoleData(rolesData) {
		return rolesData.map((roleData)=>{
			return {
				fieldName: roleData.role.id,
				selectedFieldChoice: [{text: roleData.role.name, value: roleData.role.id }],
				conditionName: roleData.scope.id,
				selectedConditionChoice: [{text: roleData.scope.name, value: roleData.scope.id }],
				selectedGroups: roleData.groups.map((group) => group.id),
				isDisabled: this.disableRoleRemoval(roleData.role.name)
			};
		});
	}

	@action showHideGroupsAndRoles() {
		if(this.isExpanded) {
			this.isExpanded = false;
		} else {
			if (this.gotGroupsAndRolesData) {
				this.onAgentDetailsExpand();
				return;
			}
			if (!this.args.isRestrictedWSForUser) {
				this.getAgentGroupsAndRolesData.perform(false);
			}
		}
	}

	onAgentDetailsExpand() {
		this.isExpanded = true;
	}

	@(task(function* (isAgentEdit) {
		yield this.fetch.request(this.intl.formatMessage(API_URLS.GET_AGENT_GROUPS_ROLES_URL, {
			userId: this.args.agent.id,
			workspaceId: this.workspaceModel.id
		})).then((groupsAndRoles)=>{
			this.gotGroupsAndRolesData = true;
			this.memberGroups = groupsAndRoles.member_of.map(group => this.store.peekRecord('group', group.group_id));
			this.observerGroups = groupsAndRoles.observer_of.map(group => this.store.peekRecord('group', group.group_id));
			this.updatedMemberGroups = this.memberGroups;
			this.updatedObserverGroups = this.observerGroups;
			this.roles = this.getRolesData(groupsAndRoles.roles_and_scope);
			if(isAgentEdit) {
				this.setAgentDetailsForModal();
			} else {
				this.onAgentDetailsExpand();
				this.getAllRolesElevatedOrBlockedInfo.perform(this.roles);
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t(TOAST_MESSAGES.GENERIC_ERROR));
		});
	}).restartable()) getAgentGroupsAndRolesData;

	@(task(function* () {
		yield this.fetch.request(this.intl.formatMessage(API_URLS.GET_LIST_OF_ELEVATED_BLOCKED_PERMISSION, { userId: this.args.agent.id }))
			.then((modifiedPermissions) => {
				const workspaceModifiedPermission = modifiedPermissions[+this.workspaceModel.id];
				let modifiedRolesPermissionsList = [];
				workspaceModifiedPermission.forEach((permissionData)=>{
						let rolePermissions = [];

						WS_ROLES_SCOPE_LEVELS.forEach(scope_level => {
							if ((permissionData[scope_level] || []).length) {
								rolePermissions.push({
									scope_level,
									permissions: permissionData[scope_level]
								});
							}
						});
						if(Object.keys(rolePermissions).length > 0) {
							const roleInfo = this.roles.find((roleData) => roleData.role.id == permissionData.role_id);
							modifiedRolesPermissionsList.push({
								name: roleInfo.role.name,
								scope: roleInfo.scope.name,
								assignment_scope: GROUP_SCOPES.includes(permissionData.assignment_scope) ? 'groups' : permissionData.assignment_scope,
								role_permissions: rolePermissions
							});
						}
				});
				this.modifiedRolesPermissions = modifiedRolesPermissionsList;
		});
	}).restartable()) getAllRolesElevatedOrBlockedInfo;

	getRolesData(rolesData) {
		let roles = [];
		rolesData.forEach(role => {
			roles.push({
				role: { id: role.role_id, name: role.role_name },
				scope: { id: role.scope, name: this.scope[role.scope] },
				groups: this.getGroupsData(role.group_id)
			})
		});
		return roles;
	}

	constructUpdatedRolesDataForView(roleFields) {
		return roleFields.map((role)=>{
			return {
				role: { id: role.selectedFieldChoice[0].value, name: role.selectedFieldChoice[0].text },
				scope: { id: role.selectedConditionChoice[0].value, name: role.selectedConditionChoice[0].text },
				groups: this.getGroupsData(role.selectedGroups)
			}
		})
	}

	getGroupsData(groupIds = []) {
		return groupIds.map((groupId) => {
			const group = this.store.peekRecord('group', groupId);
			return { id: group.id, name: group.name };
		});
	}

	@action
	onRolesUpdate(fields) {
		this.updatedRoleFields = fields;
		this.isRolesUpdated = true;
		this.handleFreddyAILicenseAvailability();
	}

	validateUserRoles() {
		let updatedRoles = deepCloneNestedObject(this.updatedRoleFields);
		const validatedData = validateRoles(updatedRoles);
		let isValidRoles = validatedData.isValid;
		if(!isValidRoles) {
			this.currentAgentRoles = validatedData.roleFields;
			this.updatedRoleFields = this.currentAgentRoles;
		}
		return isValidRoles;
	}

	isRolePromoteOrDemote() {
		let updatedRoleIds = this.updatedRoleFields.map(role => role.fieldName.toString());
		let businessRoleIds = [];
		let itRoleIds = [];
		let isAllManagerRolesPresent = false;

		this.store.peekAll('role').forEach(role => {
			if (WORKSPACE_MANAGER_ROLES['business_agent'].includes(role.name)) businessRoleIds.push(role.id);
			if (WORKSPACE_MANAGER_ROLES['it_agent'].includes(role.name)) itRoleIds.push(role.id);
		});
		
		if (this.args.agent['license_type'] === 'business_agent' || this.currentAccount.isEsmCloudType) {
			let isEveryBusinessRolePresent = businessRoleIds.every(roleId => updatedRoleIds.includes(roleId.toString()));
			isAllManagerRolesPresent = isEveryBusinessRolePresent || (!this.currentAccount.isEsmCloudType && itRoleIds.every(roleId => updatedRoleIds.includes(roleId.toString())));
		} else {
			isAllManagerRolesPresent = itRoleIds.every(roleId => updatedRoleIds.includes(roleId.toString()));
		}

		if(this.isManagerModal) {
			this.isManagerDemotedToAgent = !isAllManagerRolesPresent;
		} else {
			this.isAgentPromotedToWorkspaceManager = isAllManagerRolesPresent;
		}
		return this.isManagerDemotedToAgent || this.isAgentPromotedToWorkspaceManager;
	}

	@action
	updateAgentDetails(promoteOrDemote = false) {
		let updatedRoles = [];
		if(this.updatedRoleFields.length > 0) {
			const isValidRoles = this.validateUserRoles();
			if(isValidRoles) {
				updatedRoles = constructRolesRequestData(this.updatedRoleFields, this.isClientAclEnabled ? this.workspaceModel.id : null);
			} else {
				return;
			}
		}

		if(!promoteOrDemote) {
			this.showPromoteDemoteModal = this.isRolePromoteOrDemote();
			if (this.showPromoteDemoteModal) return;
		}

		const params = {
			user_ids: [this.agentData.id],
			api_agent: {
				workspace_id: +this.workspaceModel.id,
				member_of: this.updatedMemberGroups.map(group => +group.id),
				observer_of: this.updatedObserverGroups.map(group => +group.id)
			}
		};
		// API server expects that roles are not included when updating the current user's information.
		if(this.agentData?.id != this.currentUser.userId)
		{
			params.api_agent.roles = updatedRoles;
		}
		const options = {
			method: 'PUT',
			body: params
		};
		this.fetch.request(API_URLS.AGENT_BULK_ADD_UPDATE_URL, options)
		.then(()=>{
			this.flashMessages.success(htmlSafe(this.getSuccessMessage()));
			if(this.isGroupsUpdated) {
				this.memberGroups = this.updatedMemberGroups;
				this.observerGroups = this.updatedObserverGroups;
			}
			if(this.isRolesUpdated) {
				this.roles = this.constructUpdatedRolesDataForView(this.updatedRoleFields);
				this.getAllRolesElevatedOrBlockedInfo.perform();
			}
			this.editAgentsModal = false;
			this.showPromoteDemoteModal = false;
			promoteOrDemote && this.args.getWorkspaceAgentsList.perform();
		}).catch((error) => {
			let message = this.intl.t(TOAST_MESSAGES.GENERIC_ERROR);
			if(error.errors && error.errors.length > 0) {
				message = error.errors[0].message;
			}
			this.flashMessages.danger(message);
		});
	}

	getSuccessMessage() {
		if (this.isManagerDemotedToAgent || this.isAgentPromotedToWorkspaceManager) {
			let userConfig = { user_name: `${this.agentData.name} (${this.agentData.email})` };
			return this.isManagerDemotedToAgent ? this.intl.t("fs.workspaces.remove_workspace_manager_success", userConfig)
				:this.intl.t("fs.workspaces.elevate_workspace_manager_success", userConfig);
		}
		return this.intl.t("fs.workspaces.agent_updated_successfully");
	}

	handleFreddyAILicenseAvailability() {
		if (this.freddyAIRoles.length) {
			if (this.alreadyHaveFreddyRole) return;

			const hasFreddyRoleAdded = this.updatedRoleFields.some(role => this.freddyAIRoles.includes(role.fieldName));

			if (hasFreddyRoleAdded) {
				const availableLicenses = this.currentAccount.freddyCopilotLicenseCount - this.currentAccount.freddyCopilotUsedLicenseCount;
				this.showFreddyCopilotLicenseExhaustedText = availableLicenses == 0;
			} else {
				this.showFreddyCopilotLicenseExhaustedText = false;
			}
		}
	}

	@action
	setFreddyAIRoles(roles) {
		if (this.currentAccount.isFreddyCopilotEnabled && this.currentAccount.freddyCopilotLicenseCount > 0) {
			roles.forEach(role => {
				if (role.privileges.some(privilege => FREDDY_AI_COPILOT_PRIVILEGES.includes(privilege))) {
					this.freddyAIRoles.push(role.id);
				}
			});
		}
	}
}
