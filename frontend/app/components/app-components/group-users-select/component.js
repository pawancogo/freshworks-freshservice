/**
 * TODO:
 * 1. Rename the component to app-components/groups-users-select
 * 2. Avoid using `notify` directly and use `this.args.schema.name` instead
 */

/**
 * This component provides
 * 1. Search and selecting multiple Agent groups, agents and requesters
 * 2. Ability to add custom email address
 *
 * Usage: Provide a schema like below for DynamicFormFor field
 * {
			name: 'notify',
			label: 'fs.common.notify_field',
			placeholder: 'fs.common.notify_field_search_text',
			inputType: 'render-component',
			required: true,
			editable: true,
			autocomplete: 'off',
			fieldOptions: {
					componentPath: 'app-components/group-users-select'
			}
    }
 */
import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task, timeout, all } from 'ember-concurrency';
import {
	TABS, GROUP_SEARCH_TERMS, AGENT_SEARCH_TERMS,
	SEARCH_DEBOUNCE, OPTION_LABEL_PATH, getCustomEmailObj
} from 'freshservice/constants/common/groups-users-field';

export default class GroupUsersSelectComponent extends Component {

	@service('agents-groups') agentsGroupsService;
	@service currentUser;
	@service store;
	@service flashMessages;
	@service intl;

	@tracked currentActiveTab;
	@tracked debounceTimer = 0;
	@tracked initialOptions = [];

	optionLabelPath = OPTION_LABEL_PATH;

	fieldActions = {
		notify: {
			createNewOptionCallback: this.createCustomNotifyEmail
		}
	};

	fieldOptions = {
		allowCreateOnBlur: true,
		selectedValueNotInOptions: true
  }

	constructor() {
		super(...arguments);
		this.setTabsConfig();
		this.setInitialOptions();
		this.setInitialActiveTab();
	}

	/**
	 * Set the tabs config
	 */
	setTabsConfig(){
		this.tabs = TABS.map((tab) => {
			return {
				...tab,
				label: this.intl.t(tab.labelKey)
			}
		});
	}

	setInitialActiveTab(){
		this.currentActiveTab = this.tabs[0]?.id;
	}

	async fetchRequesters(){

		/**
		 * Skipped /api/_/requesters api call for the users who do not have the view_contact privilege.
		 * if the user does not have the 'view_contacts' privilege, first 30 requesters will not be shown by default.
		 * They can only view requesters by performing a search to select them
		 */
		if(!this.currentUser.hasAbility('view_contacts')){
				return [];
		}
		let requesters = [];
		try {
			// Using empty query instead of findAll to avoid showing loaded requesters
			requesters = await this.store.query('requester', {});
		} catch (e) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
		return requesters;
	}

	filterRequesters(requesters){
		return requesters.filter(requester => ((requester.active || !requester.deleted) && (requester.email || requester.primaryEmail)));
	}

	filterAgents(agents) {
		return agents.filter(agent => !agent.deleted && agent.email);
	}

	filterGroups(groups) {
		return [
			...groups.filter(group => this.currentUser.groups.includes(+group.id)).sort((x, y) => x.name.localeCompare(y.name)),
			...groups.filter(group => !this.currentUser.groups.includes(+group.id))
		];
	}

	/**
	 * Set the initial Options for the power-select
	 */
	async setInitialOptions(){
		let [requesters] = await Promise.all([
			this.fetchRequesters(),
			this.agentsGroupsService.taskInstance
		]);
		let filteredRequesters = this.filterRequesters(requesters),
			filteredAgents = this.filterAgents(this.agentsGroupsService.agents),
			filteredGroups = this.filterGroups(this.agentsGroupsService.groups);

		this.initialOptions = this.getGroupsUsersTabsData(filteredGroups, filteredAgents, filteredRequesters);
	}

	/**
	 * Search for agents, groups and requesters with the passed term
	 */
	@task(function* (term) {
		clearTimeout(this.debounceTimer);
		this.debounceTimer = yield timeout(SEARCH_DEBOUNCE);

		let agentGroupRequesterSearchResult = yield all([
			this.agentsGroupsService.searchAgent(term, AGENT_SEARCH_TERMS).filter(agent => !agent.deleted && agent.email),
			this.agentsGroupsService.searchGroup(term, GROUP_SEARCH_TERMS),
			this.store.query('requester', {
				searchTerm: term,
				reqType: 'autoCompleteURL'
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
		]);

		let [agentSearchResult = [], groupSearchResult = [], requesterSearchResult = []] = agentGroupRequesterSearchResult;
		requesterSearchResult = requesterSearchResult.toArray?.() || [];

		return this.getGroupsUsersTabsData(groupSearchResult, agentSearchResult, requesterSearchResult);
	}).restartable() agentsGroupsRequestersSearch;

	get isGroupSelected() {
		return	(this.args.model?.notify || []).some((model)=> model.constructor.modelName === 'group');
	}

	/**
	 * Return the data for the tabs
	 *
	 * @param {Array} groups
	 * @param {Array} agents
	 * @param {Array} requesters
	 * @returns
	 */
	getGroupsUsersTabsData(groups, agents, requesters) {
		let usersList = [...agents, ...requesters],
			tabIdDataMap = {
				groups: groups,
				users: usersList
			};
		return this.tabs.reduce((tabsData, tab) => {
			let tabData = tabIdDataMap[tab.id] || [];
			if (tabData.length) {
				tabsData.push({
					id: tab.id,
					groupName: tab.label,
					options: tabData
				});
			}
			return tabsData;
		}, []);
	}

	createCustomNotifyEmail(value) {
		return getCustomEmailObj(value);
	}

	@action
	onSearch(term) {
		return this.agentsGroupsRequestersSearch.perform(term);
	}

	@action
	onTabChange(tab) {
		this.currentActiveTab = tab;
		const inputElement = document.querySelector('.ember-power-select-trigger-multiple-input');
		inputElement?.focus();
		const powerSelectElement = document.querySelector('.ember-power-select-multiple-list');
		if (powerSelectElement) {
			powerSelectElement.scrollTop = 0;
		}
	}

	@action
	onClose() {
		this.setInitialActiveTab();
	}

	@action
	onOptionChange(model, property, value) {
		set(model, property, value);
	}
}
