import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task, timeout } from 'ember-concurrency';

const SEARCH_DEBOUNCE_MS = 350;

export default class UserAgentDropdown extends Component {

	@tracked appUsers;

	@service('agents-groups') agentsGroupsService;
	@service flashMessages;
	@service currentAccount;

	constructor() {
		super(...arguments);
		this.appUsers = this.fetchAppUsers();
	}

	get formattedAgentGroup() {
		const updatedAgentGroups = [];
		const agentGroups = this.currentAccount.isMultiWorkspaceMode
												? this.agentsGroupsService.getGroupObjectsByWorkspace(this.args.workspaceId)
												: this.agentsGroupsService.groups
		agentGroups.forEach(group => {
			if(group.agentIds?.length > 0) {
				const updatedGrp = {
					...group.toJSON(),
					id: group.id,
					name: `${group.name} (${group.agentIds.length})`
				}
				updatedAgentGroups.push(updatedGrp);
			}
		})
		return updatedAgentGroups;
	}

	async fetchAppUsers(searchInput = '') {
		return await this.args.getAppUsers(searchInput)
			.then((res) => {
				return res || [];
			})
			.catch((err) => {
				this.flashMessages.danger(err);
			});
	}

	@(task(function* (searchInput) {
		if (searchInput.length > 1) {
			yield timeout(SEARCH_DEBOUNCE_MS);
			const users = yield this.fetchAppUsers(searchInput);
			return users;
		}
	}).restartable())
	searchAppUsers;

	@action
	onAppUserSelect(val) {
		this.args.object.selectedAppUsers = val;
		if(this.args.onChange) this.args.onChange();
	}

	@action
	onAgentGroupSelect(val) {
		this.args.object.selectedAgentGroups = val;
		if(this.args.onChange) this.args.onChange();
	}

	@action
	removeUsers(val, type) {
		if(type === 'agents') {
			this.args.object.selectedAgentGroups = this.args.object.selectedAgentGroups.filter(agentGroup => agentGroup.id !== val.id);
		}
		else {
			this.args.object.selectedAppUsers = this.args.object.selectedAppUsers.filter(user => user.email !== val.email);
		}
		if(this.args.onChange) this.args.onChange();
	}

}
