import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import { API_URLS } from 'freshservice/constants/workspace/common';

const SHOW_MORE_GROUPS_LIMIT = 4;
export default class AdminModuleWorkspacesEditAgentsDetailsAgentsListComponent extends Component {
	@service store;
	@service fetch;
	@service intl;
	@service flashMessages;

	@tracked removeAgentConfirmModal = false;
	@tracked selectedAgentToRemove;
	@tracked soleLeaderGroups = [];
	@tracked hideShowMore = true;
	@tracked hiddenSoleLeaderGroups = [];
	workspaceModel = this.args.workspaceModel;
	
	get workspaceAgents() {
		if (this.args.isRestrictedWSForUser) {
			const wsAgents = Object.values(this.args.workspaceAgentsList);
			return wsAgents.filter(agent => agent.admin);
		}
		return Object.values(this.args.workspaceAgentsList)
	}

	get restrictManagerRemoval() {
		if (!this.args.workspaceModel.restricted || this.args.sectionName !== 'manager-list') return false;
		return this.workspaceAgents.length === 1;
	}

	@action
	onAgentRemove(agent) {
		this.soleLeaderGroups = [];
		this.removeAgentConfirmModal = true;
		this.selectedAgentToRemove = agent;
		this.validateSoleGroupLeaders(agent);
	}

	@action
	removeAgentFromWorkspace() {
		const options = {
			method: 'PUT',
			body: {
				workspace_id: this.workspaceModel.id
			}
		};
		this.fetch.request(this.intl.formatMessage(API_URLS.REMOVE_AGENT_URL, { userId: this.selectedAgentToRemove.id }), options)
		.then(()=>{
			this.args.getWorkspaceAgentsList.perform().then(() => {
				this.args.setWorkspaceAgents();
			});
			this.removeAgentConfirmModal = false;
			this.flashMessages.success(this.intl.t("fs.workspaces.agent_removed_successfully"));
		}).catch((error)=>{
			this.flashMessages.danger(error.message);
		});
	}

	@action
	showAllSoleLeaderGroups(){
		this.soleLeaderGroups = this.soleLeaderGroups.concat(this.hiddenSoleLeaderGroups);
		this.hideShowMore = true;
	}

	@action
	validateSoleGroupLeaders(agent){
		this.fetch.request(this.intl.formatMessage(API_URLS.GET_AGENT_GROUPS_ROLES_URL, {
			userId: agent.id,
			workspaceId: this.workspaceModel.id
		})).then((groupsAndRoles)=>{
			this.soleLeaderGroups = groupsAndRoles?.current_workspace_sole_leader_groups || [];
			this.hiddenSoleLeaderGroups = [];
			this.hideShowMore = true;
		if(this.soleLeaderGroups.length > SHOW_MORE_GROUPS_LIMIT){
			this.hideShowMore = false;
			this.hiddenSoleLeaderGroups = this.soleLeaderGroups.slice(SHOW_MORE_GROUPS_LIMIT, this.soleLeaderGroups.length);
			this.soleLeaderGroups.splice(SHOW_MORE_GROUPS_LIMIT, this.soleLeaderGroups.length);
		}
		});
	}

}
