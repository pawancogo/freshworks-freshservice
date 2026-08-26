import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';
import { action } from '@ember/object';
import { isPresent } from '@ember/utils';

import { API_URLS, TEMPLATE_TYPES, TOAST_MESSAGES, MAX_BULK_AGENTS, WORKSPACE_MANAGER_ROLES, GROWTHPLAN, getAddMemberModalConfig } from 'freshservice/constants/workspace/common';
import { BUSINESS_FULLTIME, IT_FULLTIME, IT_OCCASIONAL } from 'freshservice/constants/common/licenses';
import { FREDDY_AI_COPILOT_PRIVILEGES } from "freshservice/constants/admin/roles/common";

import { validateRoles, constructRolesRequestData } from 'freshservice/utils/workspaces-utils';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { set, computed } from '@ember/object';

export default class AdminModuleWorkspacesEditAgentsDetailsAddAgentsModalComponent extends Component {
	@service fetch;
	@service store;
	@service intl;
	@service flashMessages;
	@service currentAccount;

	@tracked selectedAgentsToAdd = [];
	@tracked isRequesterAdded = false;
	@tracked memberGroups = [];
	@tracked observerGroups = [];
	@tracked roleFieldsWithErrInfo = [];
	@tracked selectedRequestersWithLicense = [];
	@tracked showFreddyCopilotLicenseExhaustedText = false;
	@tracked showPromoteAgentModal = false;
	@tracked promotedAgents;
	@tracked baInItErrorMsgConfig;

	availableLicenses = this.args.workspaceMetaData.available_licenses;
	hasBusinessAgentAddon = this.args.workspaceMetaData.business_agent_addon;
	addedRoleFields = [];
	maxAgents = MAX_BULK_AGENTS;
	templateTypes = TEMPLATE_TYPES;
	freddyAIRoles = [];
	userRoles = {};

	get wsAgentsIds() {
		return this.isManagerModal ? Object.keys(Object.fromEntries(this.args.workspaceManagers)).map((id) => parseInt(id)) 
			: this.args.wsAgentsIds;
	}

	get requesterSearchUrl() {
		let url = API_URLS.SEARCH_REQUESTER_URL;
		if (!this.isManagerModal) return url;
		return url.concat(`&exclude_business_agents=${this.isITWorkspaceType}`);
	}

	get addedMemberObserverGroups() {
		return this.memberGroups.concat(this.observerGroups);
	}

	get isWorkspaceAgentsNotSelected() {
		return this.selectedAgentsToAdd.length === 0;
	}

	get isITWorkspaceType() {
		if(this.args.workspaceModel.templateType === this.templateTypes.blank_template) {
			return this.args.workspaceModel.preferences.business_function === this.templateTypes.it;
		} else {
			return this.args.workspaceModel.templateType === this.templateTypes.it;
		}
	}

	get modalConfig() {
		let config = getAddMemberModalConfig(this.intl);
		return config[this.args.activeModal || 'agent-list'];
	}

	get isGrowthPlan() {
		let currentPlan = this.currentAccount.subscription.subscription_plan;
		return GROWTHPLAN.includes(currentPlan);
	}

	get managerRoleList() {
		let roleList = ['fs.workspaces.manager_role_point_1'];
		return this.isGrowthPlan ? roleList.concat(['fs.workspaces.manager_role_growth_point_2']) : 
			roleList.concat(['fs.workspaces.manager_role_point_2', 'fs.workspaces.manager_role_point_3']);
	}

	get isClientAclEnabled() {
		return this.currentAccount.hasTempFeature('msp_client_acl')
	}

	get licenseTypes() {

		let licenseOptions = [];

		if(!this.currentAccount.isEsmCloudType && this.hasBusinessAgentAddon && !this.isITWorkspaceType) {
			const businessFullTime = this.getLicenseType(BUSINESS_FULLTIME, {
				availableLicenseCount: this.currentlyAvailableLicenses.business_licenses,
				disabled: !this.currentlyAvailableLicenses.business_licenses
			});
			licenseOptions.push(businessFullTime);
		}

		const itFullTime = this.getLicenseType(IT_FULLTIME, {
			availableLicenseCount: this.currentlyAvailableLicenses.technical_licenses,
			disabled: !this.currentlyAvailableLicenses.technical_licenses
		});

		const itOccasional = this.getLicenseType(IT_OCCASIONAL, {
			availableLicenseCount: this.availableLicenses.day_passes,
		});

		licenseOptions.push(itFullTime, itOccasional);

    return licenseOptions;
  }

  get promoteDemoteConfig() {
		if (this.selectedAgentsToAdd.length === 0) return {} ;
		let nameConfig = { user_name: this.selectedAgentsToAdd[0].value }
		let isMultiAgent = this.selectedAgentsToAdd.length > 1;
		return {
			title: this.intl.t(`fs.workspaces.${isMultiAgent ? 'elevate_workspace_manager_plural' : 'elevate_workspace_manager'}`, nameConfig),
			description: this.intl.t(`fs.workspaces.${isMultiAgent ? 'elevate_workspace_manager_desc_plural' : 'elevate_workspace_manager_desc'}`, nameConfig)
		};
	}

	get isManagerModal() {
		return this.args.activeModal === 'manager-list';
	}

	getLicenseType(src, { availableLicenseCount, disabled = false }) {
		return {
			...src,
			display_name: this.hasBusinessAgentAddon ? this.intl.t(src.display_name) : this.intl.t(src.display_name_unless_biz_addon),
			available_license_count: availableLicenseCount,
			available_license_text: this.getAvailableLicenseText(availableLicenseCount, src.typeText),
			disabled
		};
	}

	getAvailableLicenseText(count, type) {

		// Todo: handle unlimited case
		const available = count && `${count} ` || '';
		
		const prefix = count > 1 ? 'multiple_' : count === 1 ? '' : 'no_';

		return `(${available}${this.intl.t(`fs.applications.detail.license.text.${prefix}${type}_available`)})`; 
	}

	@computed('selectedRequestersWithLicense.@each.license')
	get currentlyAvailableLicenses() {
		let business_licenses = this.availableLicenses.business_licenses,
		technical_licenses = this.availableLicenses.technical_licenses;
		this.selectedRequestersWithLicense.forEach(requester => {
			if(requester.license) {
				if(requester.license.name === 'business_agent' && business_licenses) {
					--business_licenses;
				}
				else if(requester.license.name === 'it_agent' && !requester.license.occasional && technical_licenses) {
					--technical_licenses;
				}
			}
		});

		return { business_licenses, technical_licenses };
	}

	@action
	onGroupsAddOrChange(memberGroups, observerGroups) {
		this.memberGroups = memberGroups;
		this.observerGroups = observerGroups;
	}
	
	@action
	onRolesAdd(rolesData) {
		this.addedRoleFields = rolesData;
		this.setBaInItErrorMsgConfig();
		this.handleFreddyAILicenseAvailability();
	}

	@action
	onLicenseTypeChange(user, licenseType) {
		set(user, 'license', licenseType);
	}

	validateUserRoles() {
		const addedRoles = deepCloneNestedObject(this.addedRoleFields);
		const validatedData = validateRoles(addedRoles);
		const isValidRoles = validatedData.isValid;
		if(!isValidRoles) {
			this.roleFieldsWithErrInfo = validatedData.roleFields;
		}
		return isValidRoles;
	}

	setRequestersWithLicense() {
		this.selectedRequestersWithLicense = this.selectedAgentsToAdd
		.reject(user => user.helpdesk_agent)
		.map(requester => {
			// setting initial license if already not selected for the requester
			if(!requester.license) {
				set(requester, 'license', this.licenseTypes.find(type => !type.disabled));
			}
			return requester;
		});
	}

	getShowPromoteAgentModal(addedRoles) {
		let businessRoleIds = [];
		let itRoleIds = [];
		let agentLicenseType;

		this.store.peekAll('role').forEach(role => {
			if (WORKSPACE_MANAGER_ROLES['business_agent'].includes(role.name)) businessRoleIds.push(role.id);
			if (WORKSPACE_MANAGER_ROLES['it_agent'].includes(role.name)) itRoleIds.push(role.id);
		});

		addedRoles = addedRoles.map(role => role.role_id.toString());
		let promotedAgents = this.selectedAgentsToAdd.filter((agent) => {
			agentLicenseType = agent.helpdesk_agent ? agent['license_type'] : agent.license.name;
			if (agentLicenseType === 'business_agent' || this.currentAccount.isEsmCloudType) {
				return businessRoleIds.every(roleId => addedRoles.includes(roleId.toString())) || 
					(!this.currentAccount.isEsmCloudType && itRoleIds.every(roleId => addedRoles.includes(roleId.toString())));
			}
			return itRoleIds.every(roleId => addedRoles.includes(roleId.toString()));
		});

		this.showPromoteAgentModal = promotedAgents.length > 0;
		this.promotedAgents = promotedAgents;
		return this.showPromoteAgentModal;
	}

	getSuccessMessage(promoteAgent) {
		if (!promoteAgent && !this.isManagerModal) return this.intl.t('fs.workspaces.agents_added_successfully');

		let members = this.isManagerModal ? this.selectedAgentsToAdd : this.promotedAgents;
		return this.intl.t(
			`fs.workspaces.${members.length > 1 ? 
				'add_manager_success_plural' : 
				`${this.isManagerModal ? 'add_manager_success' : 'elevate_workspace_manager_success'}`}`, 
			{ user_name: `${members[0].value} (${members[0].email})`, count: members.length } 
		);
	}

	async handleFreddyAILicenseAvailability() {
		if (this.freddyAIRoles.length) {
			const hasFreddyRoleAdded = this.addedRoleFields.some(role => this.freddyAIRoles.includes(role.fieldName));

			if (hasFreddyRoleAdded) {
				let usersWithFreddyRoleCount = 0;

				for (const agent of this.selectedAgentsToAdd) {
					// Fetch workspace permissions only for helpdesk agents not for requesters
					if (agent.helpdesk_agent && !this.userRoles[agent.id]) {
						try {
							const workspacePermissions = await this.fetch.request(this.intl.formatMessage(API_URLS.GET_LIST_OF_ELEVATED_BLOCKED_PERMISSION, { userId: agent.id }));
							this.userRoles[agent.id] = Object.values(workspacePermissions).flatMap(roleArray => roleArray.map(role => String(role.role_id)));
						} catch (error) {
							this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
							return null;
						}
					}

					const userHasFreddyRole = this.userRoles[agent.id]?.some(role => this.freddyAIRoles.includes(role));
					if (userHasFreddyRole) {
						usersWithFreddyRoleCount++;
					}
				}

				const availableLicenses = this.currentAccount.freddyCopilotLicenseCount - this.currentAccount.freddyCopilotUsedLicenseCount;
				this.showFreddyCopilotLicenseExhaustedText = (this.selectedAgentsToAdd.length - usersWithFreddyRoleCount) > availableLicenses;
			} else {
				this.showFreddyCopilotLicenseExhaustedText = false;
			}
		}
	}

	@action
	onUsersSelect() {
		this.isRequesterAdded = this.selectedAgentsToAdd.some((user) => !user.helpdesk_agent);
		
		if(this.isRequesterAdded || this.selectedRequestersWithLicense.length > 0) {
			this.setRequestersWithLicense();
		}
		this.setBaInItErrorMsgConfig();
		this.handleFreddyAILicenseAvailability();
	}

	setBaInItErrorMsgConfig() {
		if (this.isITWorkspaceType && !this.isManagerModal) {
			let isAdminRoleAdded = this.addedRoleFields.some(role => role.selectedFieldChoice[0].text === 'Workspace Admin');
			let addedBusinessAgents = this.selectedAgentsToAdd.filter((user) => user.license_type === 'business_agent');
			let totalAddedBusinessAgents = addedBusinessAgents.length;
			this.baInItErrorMsgConfig = {
				show: isAdminRoleAdded && isPresent(addedBusinessAgents),
				message: htmlSafe(this.intl.t(`fs.workspaces.add_business_agent_in_it_workspace_error.message_${totalAddedBusinessAgents > 2 ? 'more' : totalAddedBusinessAgents}`, 
					{ user_name_1: addedBusinessAgents[0]?.value, user_name_2: addedBusinessAgents[1]?.value, ws_admin: "Workspace Admin", count: totalAddedBusinessAgents - 2 })),
			}
		}

	}

	@action
	bulkAddAgents(promoteAgent = false) {
		let roles = [];
		const workspacesId = Number(this.args.workspaceModel.id);

		if(this.addedRoleFields.length > 0) {
			const isValidRoles = this.validateUserRoles();
			if(!isValidRoles) return;
			roles = constructRolesRequestData(this.addedRoleFields, this.isClientAclEnabled ? workspacesId : null);
		}

		if (!this.isManagerModal && !promoteAgent) {
			if (this.getShowPromoteAgentModal(roles)) return;
		}
		const params = {
			workspace_id: workspacesId,
			user_ids: this.selectedAgentsToAdd.map(agent => agent.id),
			user_licenses: this.selectedRequestersWithLicense.reduce((requesters, user) => { 
				requesters[user.id] = { name: user.license.name, occasional: user.license.occasional }; 
				return requesters; 
			}, {}),
			api_agent: {
				workspace_id: workspacesId,
				member_of: this.memberGroups.map(group => Number(group.id)),
				observer_of: this.observerGroups.map(group => Number(group.id)),
				roles: roles,
				promote_as_managers: this.isManagerModal
			}
		};
		const options = {
			method: 'PUT',
			body: params
		};
		this.fetch.request(API_URLS.AGENT_BULK_ADD_UPDATE_URL, options)
		.then((workspaceData)=>{
			let isRequesterAdded = this.selectedRequestersWithLicense.length > 0;
			this.selectedRequestersWithLicense = [];
			this.showPromoteAgentModal = false;
			this.store.pushPayload(workspaceData);
			this.args.getWorkspaceAgentsList.perform().then(() => {
				this.args.setWorkspaceAgents();
			});
			this.args.onAgentAdditionSuccess();
			if(Object.keys(params.user_licenses).length > 0) {
				this.args.getWorkspaceMetaData.perform();
			}
			this.flashMessages.success(htmlSafe(this.getSuccessMessage(promoteAgent)));
			this.selectedAgentsToAdd = [];
			if(isRequesterAdded) {
				this.flashMessages.success(this.intl.t("fs.workspaces.requesters_converted_to_agents"));
			}
		}).catch((error) => {
			if(error.errors && error.errors.length > 0) {
				this.flashMessages.danger(error.errors[0].message || this.intl.t(TOAST_MESSAGES.GENERIC_ERROR));
			}
		})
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
