import Component from "@glimmer/component";

import { A } from '@ember/array';
import { action } from "@ember/object";
import { later } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import { tracked } from "@glimmer/tracking";
import { storageFor } from 'ember-local-storage';
import { inject as service } from '@ember/service';
import { PEOPLE_VIEW, GROUPS_VIEW, PROJECTS_VIEW, API_URLS, FILTER_API_URLS, SUMMARY_VALUE, ACTIVE_PROJECT_STATUS, FILTER_PROJECT_HASH } from "freshservice/constants/workload";


const PER_PAGE_CONSTANT = 30;
const MEMBER_TYPE = 'members';
const PROJECT_FILTER = 'project-filter';
const EMPTY_META_STATE = {
	meta: {
		total: 1,
		total_pages: 1
	}
}

const FILTER_QUERY_MAPPING = {
	[PEOPLE_VIEW]: 'user_ids',
	[GROUPS_VIEW]: 'group_ids',
	[PROJECTS_VIEW]: 'project_ids',
}
export default class ModuleWorkloadPeopleFilterComponent extends Component {
	perPage = PER_PAGE_CONSTANT;

	@service intl;
	@service fetch;
	@service currentUser;
	@service flashMessages;
	@service('workload') workloadService;
	@storageFor('workload') workloadLocalStorage;

	@tracked isActive = false;
	@tracked currentView = PEOPLE_VIEW;
	@tracked loggedInAgentGroups = [];
	@tracked selectedChoicesPeople = [];
	@tracked selectedChoicesGroup = [];
	@tracked selectedChoicesProjects = [];
	@tracked peopleOptions = [];
	@tracked projectOptions = [];
	@tracked defaultPeopleOptions = [];
	@tracked defaultProjectOptions = [];
	@tracked page = 1;
	@tracked totalPages = 0;
	@tracked updateCount = true;
	@tracked querySearchTerm = '';

	recentPeopleOptions = [];
	recentProjectOptions = [];
	recentGroupOptions = [];
	setOptions = {
		[PEOPLE_VIEW]: A([]),
		[PROJECTS_VIEW]: A([]),
		[GROUPS_VIEW]: A([])
	}

	get selectedChoice() {
		if (this.currentView === GROUPS_VIEW) {
			return this.selectedChoicesGroup;
		}
		else if (this.currentView === PROJECTS_VIEW) {
			return this.selectedChoicesProjects;
		}
		else {
			return this.selectedChoicesPeople;
		}
	}

	get currentOptions() {
		if (this.currentView === GROUPS_VIEW) {
			return this._uniqueArray([...this.recentGroupOptions, ...this.loggedInAgentGroups]);
		}
		else if (this.currentView === PROJECTS_VIEW) {
			return this.querySearchTerm ? this._uniqueArray(this.projectOptions) : this._uniqueArray([...this.recentProjectOptions, ...this.projectOptions]);
		}
		else {
			return this.querySearchTerm ? this._uniqueArray(this.peopleOptions) : this._uniqueArray([...this.recentPeopleOptions, ...this.peopleOptions]);
		}
	}

	get canManageGroupMembersWorkload() {
		return this.currentUser.hasAbility('manage_group_members_workload');
	}

	get canManageProjectMembersWorkload() {
		return this.currentUser.hasAbility('manage_project_members_workload');
	}

	get canManageGroupOrProjectMembersWorkload() {
		return this.canManageGroupMembersWorkload || this.canManageProjectMembersWorkload;
	}

	get suggestOptions(){
		return this.currentView === PEOPLE_VIEW ? this.defaultPeopleOptions : this.defaultProjectOptions;
	}

	constructor() {
		super(...arguments);
		this.setDefaults(this._validateQueryParams(this.args.model));
		this.initFilterSection();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		let filterContainer = document.getElementById('wlm-module-container');
		filterContainer && filterContainer.removeEventListener('click', this.schedulerContainerHandler);
	}

	/**
	 * @param
	 * @return {null}
	*/
	initFilterSection() {
		let filterContainer = document.getElementById('wlm-module-container');
		filterContainer && filterContainer.addEventListener('click', this.schedulerContainerHandler);
	}

	/**
	 * @param
	 * @return {null}
	*/
	resetCurrentPage() {
		this.page = 1;
	}

	/**
	 * @param {[]} list
	 * @return {string} Ids
	*/
	getIds(list) {
		return list.map(item => item.id).join(',');
	}

	/**
	 * @param
	 * @return {null}
	*/
	queryFallback() {
		this.resetCurrentPage();
		this.setCurrentView(PEOPLE_VIEW);
		this.args.resetFilter({
			queryParams: {
				date: this.args.model.date,
				entity_filters: this.args.model.entity_filters,
				effort_view: this.args.model.effort_view,
				filter: PEOPLE_VIEW,
				page: 1,
				per_page: PER_PAGE_CONSTANT,
				group_ids: null,
				user_ids: null,
				project_ids: null
			}
		})
		this.fetchUsers.perform();
		this.isActive = false;
	}

	/**
	 * @param
	 * @return {null}
	*/
	setDefaults(isValidParams) {
		let { page, filter } = this.args.model;
		this.page = page;
		if (!isValidParams) {
			this.page = 1;
		}
		if (![PEOPLE_VIEW, GROUPS_VIEW, PROJECTS_VIEW].includes(filter)) {
			later(this, () => {
				this.queryFallback();
				this.fetchAssociatedGroups.perform(false);
			}, 500);
		}
		else {
			this.setFilterValues(true);
		}
	}

	/**
	 * @param {bool} performAction
	 * @return {null}
	*/
	setFilterValues(performAction) {
		let { filter, group_ids, user_ids, project_ids } = this.args.model;
		this.setCurrentView(filter);
		this.handlePeopleFilter(user_ids, performAction);
		this.handleProjectFilter(project_ids, performAction);
		this.handleGroupFilter(group_ids, performAction);
	}

	/**
	 * @param {object} users
	 * @return {null}
	*/
	updatePaginationAttributes(userList) {
		this.totalPages = userList.meta.total;
		this.toggleUpdateCount(userList.meta.total_pages);
	}

	/**
	 * @param {string,bool} groupIds,performAction
	 * @return {null}
	*/
	handleGroupFilter(groupIds, performAction) {
		if (this.currentView === GROUPS_VIEW) {
			if (groupIds && this.canManageGroupMembersWorkload) {
				let groupOptions = groupIds.split(',');
				if (!this.loggedInAgentGroups.length) {
					this.fetchAssociatedGroups.perform(true, groupOptions);
				}
				else {
					this.setGroupUsers(groupOptions, performAction);
					this.setRankedGroupOptions();
				}
			}
			else {
				later(this, () => { this.queryFallback(); }, 500);
			}
		}
		else {
			if (!this.loggedInAgentGroups.length) {
				this.fetchAssociatedGroups.perform(false);
			}
		}
	}

	/**
	 * @param {string,bool} userIds,performAction
	 * @return {null}
	*/
	handlePeopleFilter(userIds, performAction) {
		if (this.currentView === PEOPLE_VIEW) {
			if (performAction) {
				if (userIds && this.canManageGroupOrProjectMembersWorkload) {
					this.page = 1;
					this.args.resetFilter({ queryParams: { page: 1 } });
					this.fetchUsers.perform(userIds);
				}
				else {
					this.fetchUsers.perform();
				}
			}
		}
	}

	/**
	 * @param {string,bool} userIds,performAction
	 * @return {null}
	*/
	setGroupUsers(groupOptions, performAction) {
		let loggedInAgentFilteredGroups = this.loggedInAgentGroups.filter(group => groupOptions.includes((group.id).toString()));
		this.selectedChoicesGroup = loggedInAgentFilteredGroups;
		this.recentGroupOptions = loggedInAgentFilteredGroups;
		this.setOptions[GROUPS_VIEW] = loggedInAgentFilteredGroups;
		if (!loggedInAgentFilteredGroups.length) {
			this.queryFallback();
		}
		else if (performAction) {
			this.fetchUsers.perform(this.getIds(this.selectedChoicesGroup))
		}
	}

	/**
	 * @param {string,bool} projectIds,performAction
	 * @return {null}
	*/
	handleProjectFilter(projectIds, performAction) {
		if (this.currentView === PROJECTS_VIEW) {
			if (performAction) {
				if (projectIds && this.canManageProjectMembersWorkload) {
					this.fetchProjectsById.perform();
				}
				else {
					later(this, () => {
						this.queryFallback();
					}, 500);
				}
			}
		}
	}

	/**
	 * @param {number} total
	 * @return {}
	*/
	toggleUpdateCount(total) {
		this.updateCount = total < 2 ? false : true;
		this.args.updateHasPagination(this.updateCount);
	}

	/**
	 * @param {[]} choices
	 * @return {}
	*/
	updateOptions(choices) {
		if (this.currentView === PEOPLE_VIEW) {
			this.selectedChoicesPeople = choices;
			this.setOptions[PEOPLE_VIEW] = choices;
			this.recentPeopleOptions = choices;
		}
	}

	/**
	 * @param {[],string} choices,key
	 * @return {[]}
	*/
	removeDuplicates = (choices, key) => {
		const duplicates = choices.reduce((seen, obj) => ((seen[obj[key]] = obj[key] in seen), seen), {});
		return choices.filter((obj) => !duplicates[obj[key]]);
	}

	/**
	 * @param {string} ids
	 * @return {[]}
	*/
	fetchMembers(userIds) {
		let membersUrl = `?page=${this.page}&per_page=${this.perPage}`;
		if (userIds.length) {
			membersUrl += `&ids=${userIds}`;
		}
		switch (this.currentView) {
			case PEOPLE_VIEW:
				membersUrl = `${API_URLS[this.currentView]}${membersUrl}`;
				break;
			case PROJECTS_VIEW:
			case GROUPS_VIEW:
				membersUrl = `${FILTER_API_URLS[this.currentView]}${membersUrl}`;
				break;
		}
		return this.fetch.request(membersUrl, { method: 'GET' }, true);
	}

	/**
	 * @param {}
	 * @return {[]}
	*/
	fetchGroups() {
		return this.fetch.request(API_URLS.AGENT_GROUPS, {
			method: 'GET'
		}, false);
	}

	/**
	 * @param {string} projectIds
	 * @return {[]}
	*/
	fetchFilteredProjects(queryParams) {
		return this.fetch.request(`${FILTER_API_URLS[PROJECT_FILTER]}${queryParams}placeholder[query]=`, {
			method: 'GET'
		}, false)
	}

	/**
	 * @param {pointerEvent} event
	 * @return {}
	*/
	schedulerContainerHandler = (event) => {
		if (event && event.target && event.target.hasAttribute("data-wlm-filter-reset")) {
			this.clear();
		}
	}

	/**
	 * Checks the validity of effortView and entity filters
	 * @param {object} queryParams
	 * @return {boolean} returns the validity of the provided query params 
	 * @memberof ModuleWorkloadPeopleFilterComponent
	*/
	_validateQueryParams(queryParams) {
		return this._checkEffortView(queryParams) && this._checkEntityFilter(queryParams);
	}

	/**
	 * Provides an unique array of options
	 * @param {[]} choices
	 * @param {string} [key='id']
	 * @return {[]} uniqueChoices -> Filtered unique choices 
	 * @memberof ModuleWorkloadPeopleFilterComponent
	*/
	_uniqueArray(choices, key = 'id') {
		let uniqueChoices = [...new Map(choices.map(item =>
			[item[key], item])).values()];
		let selectedIds = this._getSelectedIds();
		return uniqueChoices.filter(choice => !selectedIds.includes(choice.id));
	}

	/**
	 * Get the Ids of the selected choices
	 * @return {[]} returns array of Ids
	 * @memberof ModuleWorkloadPeopleFilterComponent
	*/
	_getSelectedIds() {
		return this.selectedChoice.map(choice => choice.id);
	}

	/**
	 * Validates the value provided as effort view params
	 * @param {string} params
	 * @return {boolean}
	 * @memberof ModuleWorkloadPeopleFilterComponent
	*/
	_checkEffortView(params) {
		return 'effort_view' in params && Object.values(SUMMARY_VALUE).includes(params.effort_view);
	}

	/**
	 * Returns merged choices -> reversed selected options and recent options 
	 * @return {[]} 
	 * @memberof ModuleWorkloadPeopleFilterComponent
	*/
	_rankSuggestChoices(recentOptions){
		let reverseSelectedOptions = this.workloadService.reverseChoices(this.selectedChoice);
		return [...reverseSelectedOptions, ...recentOptions];
	}

	/**
	 * Validates the value provided as entity filters params
	 * @param {string} params
	 * @return {boolean}
	 * @memberof ModuleWorkloadPeopleFilterComponent
	*/
	_checkEntityFilter(params) {
		return 'entity_filters' in params && (params['entity_filters'].split(',').every(item => this.workloadService.allowedEntities.includes(item)));
	}

	@task(function* (userIds = '') {
		try {
			let userList = yield this.fetchMembers(userIds);
			userList = yield userList.json();
			this.updatePaginationAttributes(userList);
			if (userList.users.length) {
				if (!userIds.length) {
					this.args.setUsers(userList, MEMBER_TYPE);
					this.isActive = false;
				}
				else {
					userList.meta.count = this.selectedChoice.length;
					this.args.setUsers(userList);
					this.updateOptions(userList.users);
					this.isActive = true;
				}
			}
			else {
				this.queryFallback();
			}

		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.workload.people_filter.members_error'), error);
		}
	}).restartable() fetchUsers;

	@task(function* () {
		try {
			let queryParams = this.workloadService.constructFRQuery(FILTER_PROJECT_HASH, { id: this.args.model.project_ids, 'project_configuration.status_id': ACTIVE_PROJECT_STATUS });
			let filteredProjectList = yield this.fetchFilteredProjects(queryParams);
			this.selectedChoicesProjects = filteredProjectList.body.projects;
			this.setOptions[PROJECTS_VIEW] = filteredProjectList.body.projects;
			this.recentProjectOptions = filteredProjectList.body.projects;
			this.fetchUsers.perform(this.getIds(this.selectedChoice));
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.workload.people_filter.projects_error'), error);
		}
	}).restartable() fetchProjectsById;

	@task(function* (performFilter, groupOptions) {
		if (this.canManageGroupMembersWorkload) {
			try {
				let agentGroupList = yield this.fetchGroups();
				this.loggedInAgentGroups = agentGroupList.groups.map(group => { return { id: group.id, name: group.name } });
				if (performFilter) {
					this.setGroupUsers(groupOptions, performFilter);
				}
				this.setRankedGroupOptions();
			} catch (error) {
				this.flashMessages.danger(this.intl.t('fs.workload.people_filter.groups_error'), error);
			}
		}

	}).restartable() fetchAssociatedGroups;

	@action
	onChange(value, dropdown) {
		let filteredChoices = this.removeDuplicates(value, 'id');
		switch (this.currentView) {
			case PEOPLE_VIEW:
				this.selectedChoicesPeople = filteredChoices;
				break;
			case PROJECTS_VIEW:
				this.selectedChoicesProjects = filteredChoices;
				break;
			case GROUPS_VIEW:
				this.selectedChoicesGroup = value;
				break;
		}
		dropdown.actions.close();
	}

	@action
	clear(closeDropdown) {
		this.args.setUsers({ users: [], meta: EMPTY_META_STATE.meta });
		this.setOptions = {
			[PEOPLE_VIEW]: [],
			[PROJECTS_VIEW]: [],
			[GROUPS_VIEW]: []
		}
		this.selectedChoicesPeople = [];
		this.selectedChoicesProjects = [];
		this.selectedChoicesGroup = [];
		this.queryFallback();
		if (closeDropdown) {
			closeDropdown();
		}
	}

	@action
	emptyDropdown() {
		switch (this.currentView) {
			case GROUPS_VIEW:
				this.selectedChoicesGroup = [];
				break;
			case PEOPLE_VIEW:
				this.selectedChoicesPeople = [];
				break;
			case PROJECTS_VIEW:
				this.selectedChoicesProjects = [];
				break;
		}
	}

	@action
	setCurrentView(view) {
		this.currentView = view;
		this.setRankedOptionsforAutoSuggest();
	}

	@action
	applyFilter(closeDropdown) {
		this.resetCurrentPage();
		if (!this.selectedChoice.length) {
			this.clear(closeDropdown);
			return
		}
		let filteredUsers = { users: this.selectedChoice, meta: { ...EMPTY_META_STATE.meta, total: this.selectedChoice.length } }
		this.setOptions[PEOPLE_VIEW] = [];
		this.setOptions[PROJECTS_VIEW] = [];
		this.setOptions[GROUPS_VIEW] = [];
		switch (this.currentView) {
			case PEOPLE_VIEW:
				this.setOptions[PEOPLE_VIEW] = this.selectedChoice;
				this.updatePaginationAttributes(filteredUsers);
				this.args.setUsers(filteredUsers);
				break;
			case PROJECTS_VIEW:
			case GROUPS_VIEW:
				this.setOptions[this.currentView] = this.selectedChoice;
				this.fetchUsers.perform(this.getIds(this.selectedChoice));
				break;
		}
		this.updateRecentOptions();
		this.resetSelectedOptions();
		this.args.resetFilter({
			queryParams: {
				...this.args.model,
				page: 1,
				filter: this.currentView,
				[FILTER_QUERY_MAPPING[this.currentView]]: this.getIds(this.selectedChoice)
			}
		})
		this.isActive = true;
		closeDropdown();
	}

	@action
	setFilterOptions(options, searchTerm) {
		switch (this.currentView) {
			case PEOPLE_VIEW:
				this.querySearchTerm = searchTerm;
				this.peopleOptions = options;
				if (!searchTerm) this.defaultPeopleOptions = options;
				break;
			case PROJECTS_VIEW:
				this.querySearchTerm = searchTerm;
				this.projectOptions = options;
				if (!searchTerm) this.defaultProjectOptions = options;
				break;
		}
	}

	@action
	onPageChange(page) {
		this.page = page;
		this.args.resetFilter({ queryParams: { page } });
		this.setFilterValues(true);
		this.args.onPageChange(page);
	}

	@action
	setSelectedOptions() {
		let { filter } = this.args.model;
		this.setCurrentView(filter);
		switch (filter) {
			case GROUPS_VIEW:
				this.selectedChoicesGroup = this.setOptions[GROUPS_VIEW];
				this.selectedChoicesPeople = A([]);
				this.selectedChoicesProjects = A([]);
				break;
			case PEOPLE_VIEW:
				this.selectedChoicesPeople = this.setOptions[PEOPLE_VIEW];
				this.selectedChoicesGroup = A([]);
				this.selectedChoicesProjects = A([]);
				break;
			case PROJECTS_VIEW:
				this.selectedChoicesProjects = this.setOptions[PROJECTS_VIEW];
				this.selectedChoicesGroup = A([]);
				this.selectedChoicesPeople = A([]);
				break
		}
	}

	@action
	resetSelectedOptions() {
		[PEOPLE_VIEW, PROJECTS_VIEW, GROUPS_VIEW].map(view => {
			if (view !== this.currentView) {
				this.setOptions[view] = A([]);
				switch (view) {
					case GROUPS_VIEW:
						this.selectedChoicesGroup = A([]);
						break;
					case PROJECTS_VIEW:
						this.selectedChoicesProjects = A([]);
						break;
					case PEOPLE_VIEW:
						this.selectedChoicesPeople = A([]);
						break;
				}
			}
		})
	}

	@action
	updateRecentOptions() {
		switch (this.currentView) {
			case PEOPLE_VIEW:
				this.recentPeopleOptions = this._rankSuggestChoices(this.recentPeopleOptions);
				break;
			case PROJECTS_VIEW:
				this.recentProjectOptions = this._rankSuggestChoices(this.recentProjectOptions);
				break;
			case GROUPS_VIEW:
				this.recentGroupOptions = [...this.workloadService.reverseChoices(this.selectedChoice), ...this.currentOptions];
				break;
		}
		let existingOrder = this.getStoredFilters();
		let mergedChoices = this.getIds([...this.workloadService.reverseChoices(this.selectedChoice), ...this.currentOptions].slice(0, 30));
		this.workloadService.storeToLocalStore(existingOrder, this.currentView, mergedChoices);
	}

	@action
	setRankedGroupOptions(){
		let recentFilters = this.getStoredFilters();
		if (recentFilters && isPresent(recentFilters[this.currentUser.userId]) && isPresent(recentFilters[this.currentUser.userId][GROUPS_VIEW])) {
			let rankedGroups = recentFilters[this.currentUser.userId][GROUPS_VIEW].split(',');
			let loggedInGroupIds = this.getIds(this.loggedInAgentGroups).split(',');
			let rankedGroupOptions = [];
			rankedGroups.forEach(item => {
				let groupOption = this.loggedInAgentGroups[loggedInGroupIds.indexOf(item)];
				if (groupOption) {
					rankedGroupOptions.push(groupOption)
				}
			})
			this.recentGroupOptions = rankedGroupOptions;
		}
	}

	@action
	async rankPeopleOptions(){
		let recentFilters = this.getStoredFilters();
		if (recentFilters && isPresent(recentFilters[this.currentUser.userId]) && isPresent(recentFilters[this.currentUser.userId][PEOPLE_VIEW])) {
			try {
				let userList = await this.fetchMembers(recentFilters[this.currentUser.userId][PEOPLE_VIEW]);
				userList = await userList.json();
				let rankedUserList = recentFilters[this.currentUser.userId][PEOPLE_VIEW].split(',');
				let rankedUserIds = this.getIds(userList.users).split(',');
				let rankedUserOptions = [];
				rankedUserList.forEach(item => {
					let user = userList.users[rankedUserIds.indexOf(item)];
					if (user) {
						rankedUserOptions.push({ id: user.id, name: user.name })
					}
				})
				this.recentPeopleOptions = rankedUserOptions;
			}
			catch {
				this.flashMessages.danger(this.intl.t('fs.workload.people_filter.members_error'));
			}
		}
	}

	@action
	async rankProjectOptions(){
		let recentFilters = this.getStoredFilters();
		if (recentFilters && isPresent(recentFilters[this.currentUser.userId]) && isPresent(recentFilters[this.currentUser.userId][PROJECTS_VIEW])) {
			try {
				let queryParams = this.workloadService.constructFRQuery(FILTER_PROJECT_HASH, { id: recentFilters[this.currentUser.userId][PROJECTS_VIEW], 'project_configuration.status_id': ACTIVE_PROJECT_STATUS });
				let filteredProjectList = await this.fetchFilteredProjects(queryParams);
				let rankedProjectList = recentFilters[this.currentUser.userId][PROJECTS_VIEW].split(',');
				let rankedProjectIds = this.getIds(filteredProjectList.body.projects).split(',');
				let rankedProjectOptions = [];
				rankedProjectList.forEach(item => {
					let project = filteredProjectList.body.projects[rankedProjectIds.indexOf(item)];
					if (project) {
						rankedProjectOptions.push({ id: project.id, name: project.name })
					}
				})
				this.recentProjectOptions = rankedProjectOptions;
			}
			catch {
				this.flashMessages.danger(this.intl.t('fs.workload.people_filter.members_error'));
			}
		}
	}

	@action
	getStoredFilters() {
		return this.workloadLocalStorage.get('recentFilters');
	}

	@action
	setRankedOptionsforAutoSuggest(){
		if(this.currentView === PEOPLE_VIEW && !this.defaultPeopleOptions.length){
			this.rankPeopleOptions();
		}
		else if(this.currentView === PROJECTS_VIEW && !this.defaultProjectOptions.length){
			this.rankProjectOptions();
		}
	}
}