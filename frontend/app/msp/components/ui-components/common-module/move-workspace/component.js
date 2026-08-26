import UiComponentsCommonModuleMoveWorkspaceComponent from 'freshservice/components/ui-components/common-module/move-workspace/component';
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { A } from '@ember/array';
import { htmlSafe } from '@ember/template';
import { task } from 'ember-concurrency';
import { DEFAULT_CLIENT_ID } from 'freshservice/constants/clients/common';
import { getAutocompleteSearchUrl, filterAgentsByWorkspaceFuntion } from 'freshservice/utils/workspace';

const EMPTY_OPTION = {
	id: undefined,
	value: '',
	name: '--'
};

export default class MspUiComponentsCommonModuleMoveWorkspaceComponent extends UiComponentsCommonModuleMoveWorkspaceComponent {
	@tracked selectedContact;
	@tracked selectedClientName;
	@tracked disabledContacts = true;
	@tracked showContactError = false;

	get showAgentControls() {
		return this.currentAccount.hasTempFeature('msp_client_acl');
	}

	get contactSearchUrl() {
		return getAutocompleteSearchUrl({ workspaceId: this.selectedWorkspace, module: this.moduleConfig.module, path: 'search/autocomplete/requesters?', setHost: true, currentAccount: this.currentAccount });
	}

	get workspaceSearchUrl() {
		return '/search/autocomplete/workspaces?state=active';
	}

	get infoComponent() {
		return `module-${this.moduleConfig.module}s/common/move-${this.moduleConfig.module}-info`;
	}

	get fieldActions() {
		return {
			selectedWorkspace: {
				overrideSearchResults: (propertyName, workspaces) => {
					return A(workspaces.filter(workspace => workspace.id !== DEFAULT_CLIENT_ID));
				}
			}
		}
	}

	moveSuccessCallback(response) {
		if(this.isSingleAction) {
			this.flashMessages.success(htmlSafe(this.intl.t('fs.tickets.move_ticket.success_msg', { client_name: this.selectedClientName })));
		}
		else {
			const failedCount = response?.failed_items?.length;
			if(failedCount > 0) {
				const successCount = this.selectedIds.length - failedCount;
				this.flashMessages.success(htmlSafe(this.intl.t('fs.tickets.move_ticket.partial_success_msg_bulk', { client_name: this.selectedClientName, success_count: successCount, total_count: this.selectedIds.length })));
			}
			else {
				this.flashMessages.success(htmlSafe(this.intl.t('fs.tickets.move_ticket.success_msg_bulk', { client_name: this.selectedClientName, count: this.selectedIds.length })));
			}
		}
		this.args.callback?.();
		this.closeModal();
	}

	@action
	onWorkspaceChange(model, property, value, dropdown) {
		const previousAgent = this.selectedAgent;
		const previousGroupId = this.selectedGroup?.id;

		this.selectedClientName = dropdown.optionGroups?.find(option => option.id === value)?.name;
		if (!this.selectedClientName) {
			return;
		}

		set(model, property, value);
		this.selectedContact = null;

		this.setAgentsAndGroups();
		const agentsForWorkspace = (this.workspaceAgentGroups.agents || []).slice(1);

		if (previousGroupId) {
			const groupAgents = agentsForWorkspace.filter((agent) =>
				agent.groupIds?.includes(+previousGroupId)
			);
			this.agentsList = [EMPTY_OPTION, ...groupAgents];
			const isStillAccessible = previousAgent?.id && groupAgents.some(
				(agent) => +agent.id === +previousAgent.id
			);
			this.selectedAgent = isStillAccessible ? previousAgent : null;
			return;
		}

		this.agentsList = this.workspaceAgentGroups.agents;

		if (!previousAgent?.id) {
			this.selectedAgent = null;
			return;
		}

		const isStillAccessible = agentsForWorkspace.some(
			(agent) => +agent.id === +previousAgent.id
		);
		this.selectedAgent = isStillAccessible ? previousAgent : null;
	}

	@action
	filterContactsByWorkspace() {
		this.disabledContacts = false;
	}

	@action
	updateContact(model, property, value) {
		set(model, property, value);
		this.showContactError = false;
	}

	/**
	 * MSP-specific override:
	 * Use agents-groups service to populate agent groups & agents
	 * for the selected client (workspace).
	 */

	@action
	filterAgentGroupsByWorkspace() {
		this.setAgentsAndGroups();
		this.disableAgentGroups = false;
		this.setAgentsListForGroup(this.selectedGroup);
	}

	setAgentsListForGroup(group) {
		if (!group?.id) {
			this.agentsList = this.workspaceAgentGroups.agents;
			return;
		}

		const workspaceId = +this.selectedWorkspace;
		let groupAgents = this.agentsGroupsService.agents.filter((agent) => {
			const isInGroup = agent.groupIds?.includes(+group.id);
			const isInWorkspace = agent.workspaceIds?.includes(workspaceId);

			return isInGroup && isInWorkspace;
		});

		groupAgents = filterAgentsByWorkspaceFuntion(
			groupAgents.filter((agent) => !agent.deleted),
			workspaceId,
			this.currentAccount,
			this.store,
			this.moduleConfig.module
		);

		this.agentsList = [EMPTY_OPTION, ...groupAgents];
	}

	setAgentsAndGroups() {
		const workspaceId = +this.selectedWorkspace;

		if (!workspaceId) {
			this.workspaceAgentGroups.agents = [];
			this.workspaceAgentGroups.groups = [];
			this.agentsList = [];
			this.disableAgentGroups = true;
			return;
		}

		const rawAgentsById = new Map(
			this.agentsGroupsService.agents.map((agent) => [+agent.id, agent])
		);

		const workspaceAgents = this.agentsGroupsService
			.getMappedAllAgentsByWorkspace(
				workspaceId,
				true,
				false,
				false,
				this.moduleConfig.module
			)
			?.filter((agent) => !agent.deleted)
			.map((agent) => {
				const rawAgent = rawAgentsById.get(+agent.id);
				const name = agent.name || agent.value;

				return {
					...agent,
					name,
					value: name,
					memberOf: rawAgent?.memberOf,
					groupIds: rawAgent?.groupIds,
					workspaceIds: rawAgent?.workspaceIds,
				};
			});

		this.workspaceAgentGroups.agents = [
			EMPTY_OPTION,
			...(workspaceAgents ?? [])
		];

		const allGroups = this.agentsGroupsService.groups.toArray();
		this.workspaceAgentGroups.groups = [EMPTY_OPTION, ...allGroups];
	}

	/**
	 * MSP-specific override:
	 * When a group is selected, show only the agents that belong to that group
	 * (still restricted to the selected client/workspace).
	 */
	@action
	onGroupChange(group) {
		if (super.onGroupChange) {
			super.onGroupChange(group);
		}
		this.setAgentsListForGroup(group);
	}

	generateMovePayload() {
		const workspaceId = +this.selectedWorkspace;
		const payload = {
			workspace_id: workspaceId,
			requester_id: +this.selectedContact?.id || null
		};
		if (this.currentAccount.hasTempFeature('msp_client_acl')) {
			payload[this.getAttributeNameByModule('group')] = +this.selectedGroup?.id || null;
			payload[this.getAttributeNameByModule('agent')] = +this.selectedAgent?.id || null;
		}

		return payload;
	}

	@(task(function* () {
		if (!this.selectedContact) {
			this.showContactError = true;
			return;
		}
		yield this.submitMoveWorkspace.perform();
	}).drop())
	submitMoveClient;
}
