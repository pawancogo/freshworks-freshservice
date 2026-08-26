import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class ModuleAmsMapServiceCreate extends Component {

	@service store;
	@service currentUser;
	@service currentAccount;
	@service('agents-groups') agentsGroupsService;

	get workspaceList() {
		return this.currentUser.getPrivilegedWorkspaces('manage_ci');
	}

	get selectedWsId() {
		return this.currentAccount.isMultiWorkspaceMode 
						? (+this.args.selectedWorkspace?.id || this.workspaceList.map(({ id }) => +id)) 
						: null;
	}

	get groupsList() {
		return this.getGroupsChoices(this.selectedWsId);
	}

	get agentsList() {
		return this.getAgentsChoices(this.args.selectedGroup?.id, this.selectedWsId);
	}

	get selectedAgentOption() {
		const agent = this.args.selectedAgent;
		return agent ? {value: agent.name, ...agent} : null;
	}

	getGroupsChoices(workspaceId) {
		if(this.currentAccount.isMultiWorkspaceMode && workspaceId) {
			return this.agentsGroupsService.getMappedAllGroupsByWorkspace(+workspaceId);
		} else {
			return this.agentsGroupsService.getMappedAllGroups();
		}
	}

	getAgentsChoices(groupId, workspaceId) {
		let choices = [];
		const isWsIdExist = workspaceId;

		//If Ws is selected
		if(isWsIdExist) {
			choices = this.agentsGroupsService
								.getMappedAllAgentsByWorkspace(+workspaceId, true)
								?.filter(agent => !agent.deleted);
		}

		// If group is selected
		if(groupId) {
			choices = this.agentsGroupsService
								.getMappedAgentsByGroup(groupId+'')
								?.filter(agent => !agent.deleted);
		} 

		//If none selected
		if(!groupId && !isWsIdExist) {
			choices = this.agentsGroupsService.getMappedAllActiveAgents();
		}
		return choices;
	}

	@action
	onUpdateWorkspace(value) {
    this.args.onUpdate(value, null, null);
	}

	@action
	onUpdateGroup(value) {
    this.args.onUpdate(this.args.selectedWorkspace, value, null);
	}

	@action
	onUpdateAgent(value) {
		this.selectedAgent = value;
    this.args.onUpdate(this.args.selectedWorkspace, this.args.selectedGroup, value);
	}
}