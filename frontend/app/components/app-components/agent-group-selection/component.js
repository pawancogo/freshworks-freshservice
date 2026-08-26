import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object'
import { reads } from 'macro-decorators';
import { excludeBusinessAgents } from 'freshservice/utils/workspace';

export default class AgentGroupSelectionComponent extends Component {
  @service intl;
  @service fetch;
  @service('agents-groups') agentsGroups;
	@service currentUser;
	@service workspaces;

	@reads('args.groupId') groupId;
	@reads('args.agentId') agentId;
	@reads('args.workspaceId') selectedWorkspaceId;
	@reads('args.showMemberOnlyAgents') showMemberOnlyAgents;
	@reads('args.showOnlyGroupsOfSelectedAgent') showOnlyGroupsOfSelectedAgent;

	get group() {
		return this.agentsGroups.groups.findBy('id', `${this.groupId || ''}`);
	}

	get agent() {
		return this.agentsGroups.agents.findBy('id', `${this.agentId || ''}`);
	}

	get workspaceList() {
    return this.workspaces.allWorkspaces;
  }

  get selectedWorkspace() {
    return this.workspaceList.find(workspace => workspace.id === `${this.selectedWorkspaceId}`);
  }

  get groups() {
		// If a agent is selected before the group selection, then only groups of the agent should be listed
		if (!this.group && this.agent) {
			return this.agentsGroups.groups.filter(group => {
				let groupIdsSet = new Set(this.agent.groupIds);
				let agentBelongsToGroup = groupIdsSet.has(+group.id);

				// In a multiworkspace mode we additionally check if the group belongs the selected workspace as well
				if (this.selectedWorkspace) {
					if (this.showOnlyGroupsOfSelectedAgent) {
						return (group.workspaceId === +this.selectedWorkspace.id) && agentBelongsToGroup;
					} else { // List all groups if we dont need to restrict to only groups of the selected agent belongs to	
						return (group.workspaceId === +this.selectedWorkspace.id);
					}
				}
			});
		} else if (this.selectedWorkspace) {
			return this.agentsGroups.getGroupObjectsByWorkspace(+this.selectedWorkspace.id);
		} 
		return this.agentsGroups.groups;
	}

	get groupAgents() {
		let agents;
		if (this.selectedWorkspace && !this.group) {
			agents = this.agentsGroups.agents.filter(agent => {
				let workspaceIdsSet = new Set(agent.workspaceIds);
				return workspaceIdsSet.has(+this.selectedWorkspace.id);
			})
		} else if(this.group){
			if (this.showMemberOnlyAgents) {
				agents = this.agentsGroups.agents.filter((agent) => {
					let membersOfSet = new Set(agent.memberOf);
					return membersOfSet.has(+this.group.id);	
				});
			} else {
				agents = this.agentsGroups.agents.filter((agent) => {
					let groupIdsSet = new Set(agent.groupIds);
					return groupIdsSet.has(+this.group.id);
				});
			}
		} else{
			agents = this.agentsGroups.agents;
		}
		if (this.args.restrictBusinessAgents) {
			agents = excludeBusinessAgents(agents);
		}
		return agents;
	}

  @action
	onGroupChange(group){
		this.args.onGroupChange(group);
		// When there is a group change we check if the already selected agent belongs to the new group or else we clear the agent selection
		if (this.showMemberOnlyAgents && group && !this.agent?.memberOf?.includes(+group.id)) {
			this.args.onAgentChange(null);
		}
	}

	@action 
	onAgentChange(agent){
		this.args.onAgentChange(agent);
	}
}