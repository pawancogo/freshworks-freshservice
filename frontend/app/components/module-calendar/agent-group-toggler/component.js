import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { ENTITY_TYPE } from 'freshservice/constants/workload';

const SEARCH_DEBOUNCE = 300;

export default class ModuleCalendarAgentGroupTogglerComponent extends Component {
	@service intl;
	@service store;
	@service currentUser;
	@service('work-calendar') workCalendarService;
	@service('agents-groups') agentsGroupsService;

	@tracked activeTab = null;
	@tracked selectedAgent = null;
	@tracked selectedGroup = null;

	get isAgentTabActive() {
		return this.args.selectedTab === 'agent';
	}

	get isGroupTabActive() {
		return this.activeTab === 'group';
	}

	get unassignedUser() {
		let options = { id: '0', displayName: this.intl.t('fs.common.unassigned') }
		options.id = this.args.currentEntity === ENTITY_TYPE.CHANGE ? '-1' : '0';
    return options; 
	}

	get currentUserOption() {
		return [{ id: this.currentUser.userId.toString(), displayName: this.currentUser.userName }];
	}

	get allGroupOption() {
		return { id: '-1', name: this.intl.t('fs.common.all') };
	}

	get pmRequestersWithoutCurrentUser() {
		return !this.currentUser.isAgent ? this.args.pmRequestersResult.requesters.filter(requester => requester.id !== this.currentUser.userId.toString()) : this.args.pmRequestersResult.requesters;
	}

	get projectAgentOptions() {
		let loggedInUserOption = !this.currentUser.isAgent ? this.currentUserOption : A([this.store.peekRecord('agent', this.currentUser.userId)]);
		return A([...this.pmRequestersWithoutCurrentUser, this.unassignedUser, ...loggedInUserOption, ...this.nonDeletedWithoutCurrentAgent])
	}

	get nonDeletedWithoutCurrentAgent() {
		return !this.currentUser.isAgent ? [] : this.agentsGroupsService.agents.toArray().filterBy('deleted', false).filter((user) => user.id !== this.currentUser.userId.toString());
	}

	get allAgentsWithoutCurrentAgent(){
		return !this.currentUser.isAgent ? [] : this.agentsGroupsService.agents.toArray().filter((user) => user.id !== this.currentUser.userId.toString());
	}

	get activeAgents() {
		let currentAgent = this.currentUser.isAgent ? this.store.peekRecord('agent', this.currentUser.userId) : [];
		let moduleSpecificAgents = this.args.currentEntity === ENTITY_TYPE.CHANGE ? this.allAgentsWithoutCurrentAgent : this.nonDeletedWithoutCurrentAgent;
		let defaultOptions = this.args.currentEntity === 'all' ? A([currentAgent, ...moduleSpecificAgents]) : A([currentAgent, this.unassignedUser, ...moduleSpecificAgents]);
		return this.args.currentEntity === 'project_task' ? this.projectAgentOptions : defaultOptions;
	}

	get allGroups() {
		let groups = this.args.currentEntity === 'project_task' ? [] : this.agentsGroupsService.groups.toArray();
		return this.args.currentEntity === 'all' ? A([...groups]) : A([this.allGroupOption, ...groups]);
	}

	@action
	initInitialState() {
		this.activeTab = ['agent', 'group'].indexOf(this.args.selectedTab) !== -1 ? this.args.selectedTab : 'agent';
		this.selectedAgent = this.args.selectedAgentId && this.activeAgents.findBy('id', this.args.selectedAgentId.toString().split(',')[0]) || this.activeAgents.findBy('id', this.currentUser.userId.toString());
		this.selectedGroup = this.allGroups.findBy('id', this.args.selectedGroupId) || (this.allGroups.length > 1 ? this.allGroups.objectAt(1) : this.allGroups.firstObject);
	}

	@action
	async searchAgent(searchTerm) {
		await timeout(SEARCH_DEBOUNCE);
		if (this.args.currentEntity === 'project_task') {
			this.args.setPMRequesters(await this.workCalendarService.fetchPMRequesters(searchTerm));
		}
		searchTerm = searchTerm.trim().toLocaleLowerCase();
		let filtered = this.activeAgents.filter((agent) => {
			return (agent.name && agent.name.toLocaleLowerCase().indexOf(searchTerm) !== -1)
				|| (agent.displayName.toLocaleLowerCase().indexOf(searchTerm) !== -1)
				|| (agent.email && agent.email.toLocaleLowerCase().indexOf(searchTerm) !== -1);
		});
		return filtered;
	}

	@action
	switchTabTo(tabName) {
		this.activeTab = tabName;
		this.args.onChange({ type: tabName, userId: this.selectedAgent.id, groupId: this.selectedGroup.id });
	}

	@action
	onSelectAgent(agent) {
		this.selectedAgent = agent;
		let selectedGroup = this.selectedGroup ? this.selectedGroup.id : null;
		this.args.onChange({ type: this.activeTab, userId: agent.id, groupId: selectedGroup });
	}

	@action
	onSelectGroup(group) {
		this.selectedGroup = group;
		let selectedAgent = this.selectedAgent ? this.selectedAgent.id : null;
		this.args.onChange({ type: this.activeTab, userId: selectedAgent, groupId: group.id });
	}
}
