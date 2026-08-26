import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { action } from '@ember/object';
import { inject as service } from "@ember/service";
import { task, timeout } from 'ember-concurrency';
import { isEmpty } from '@ember/utils';
import moment from 'moment';

import { URLS, getProjectKey, getResourceType } from 'freshservice/constants/app-components/project';
import JSONtoQueryString from 'freshservice/utils/json-to-querystring';
import InfinityModel from 'ember-infinity/lib/infinity-model';

const DEBOUNSE_MS = 350;
const SEARCH_TERM_MIN_LENGTH = 2;

export default class AssociationsProjectExistingList extends Component {
	@service fetch;
	@service intl;
	@service infinity;
	@service flashMessages;
	@service('project') projectService;

	@tracked searchTaskEnabled = false;
	@tracked searchProjectEnabled = false;
	@tracked searchDisabled = false;
	@tracked targetList = false;
	@tracked selectedProject = null;
	@tracked associateExistingItem = null;
	@tracked isAssociateBtnDisabled = true;
	@tracked searchTerm = '';
	@tracked searchText = '';

	constructor() {
		super(...arguments);
		if (this.args.modelName === 'project-task') {
			this.onProjectSearch.perform();
			this.searchDisabled = true;
		} else {
			this.fetchExistingItems.perform();
		}
	}

	// EIM - Extended Infinity Model
	get EIMForProjectDropdown() {
		return InfinityModel.extend({
			canLoadMore: true,
			afterInfinityModel() {
				let isLastPage = this?.meta?.total_pages === this?.extraParams?.query_params?.page;
				this.set('canLoadMore', !isLastPage);
			}
		});
	}

	get isDataLoading() {
		return this.onInputChange.isRunning || this.fetchExistingItems.isRunning || this.fetchIssueItems.isRunning;
	}

	get listEmptyMsg() {
		if (this.args.modelName === 'project-task') {
			return this.intl.t('fs.common.modules.associations.project_task_empty_state');
		}

		return this.intl.t('fs.common.modules.associations.project_empty_state');
	}

	projectAndTaskQueryParam(query = "", projectId) {
		return JSONtoQueryString({
			"placeholder":{
				"query": query,
				"projectId": projectId,
				"page": "",
				"limit": 30
			}
		});
	}

	projectQueryParam(sort, sortType, perPage, query) {
		return JSONtoQueryString({
			"query_params":{
				"sort": sort,
				"sort_type": sortType,
				"per_page": perPage,
				"q": query
			}
		});
	}

	@(task(function* () {
		let params = '';
		let projectParam = {
			"sort":"created_at",
			"sort_type":"desc",
			"per_page":"10",
			"setting":{
				"query_hash":[
					{
						"condition":"project_configuration.status_id",
						"operator":"is_not",
						"value":"3"
					}
				]
			}
		}

		if (this.args.modelName === 'project') {
			params = JSONtoQueryString(projectParam);
		} else {
			params = this.projectQueryParam('name', 'asc', 250, '');
		}

		let projectList = yield this.fetch.request(`${URLS.fetchProjects}?${params}`, { method: 'GET' });

		if (projectList.body.projects.length) {
			projectList.body.projects.forEach((item) => {
				item['overdueCount'] = this.overdueCount(item.end_date);
			});
		}

		return projectList.body.projects;
	}).drop()) fetchExistingItems;

	get isAssociating() {
		return this.linkExistingAssociate.isRunning;
	}

	get projectList() {
		return this.searchProjectEnabled ? this.searchItems :  this.fetchExistingItems.lastSuccessful?.value;
	}

	get projectListDropdownOptions() {
		return this.onProjectSearch.lastSuccessful?.value;
	}

	get projectIssueList() {
		return this.searchTaskEnabled ? this.searchItems :  this.fetchIssueItems.lastSuccessful?.value;
	}

	get fetchListItems() {
		let listItems = (this.args.modelName === 'project-task') ? this.projectIssueList : this.projectList;
		return listItems;
	}

	get resourceType() {
		return getResourceType(this.args.parentModel, this.args?.moduleName);
	}

	@(task(function*(searchValue) {
		yield timeout(DEBOUNSE_MS);

		const term = (this.args.modelName === 'project' || searchValue === 'task') ? this.searchText : searchValue;
		let targetSearch = searchValue;
		if (term.length < SEARCH_TERM_MIN_LENGTH) {
			this.searchTerm = '';
			this.searchTaskEnabled = false;
			this.searchProjectEnabled = false;
			return;
		}

		this.searchTerm = term;
		let urlParams = '';
		if (targetSearch == 'task') {
			this.searchTaskEnabled = true;
			urlParams = `${URLS.suggestIssues}?${this.projectAndTaskQueryParam(this.searchTerm, this.selectedProject.key)}`;
		} else {
			this.searchProjectEnabled = true;
			urlParams = `${URLS.fetchProjects}?${this.projectQueryParam('created_at', 'desc', 30, this.searchTerm)}`;
		}

		let results = yield this.fetch.request(urlParams, {
			method: 'GET'
		});

		let listItems = (targetSearch == 'task') ? results.body.issues : results.body.projects;

		if (isEmpty(listItems)){
			this.searchItems = [];
			return;
		}

		if (listItems.length) {
			listItems.forEach((item) => {
				if (targetSearch == 'task') {
					item['overdueCount'] = this.overdueCount(item.due_by);
					item['projectKey'] = getProjectKey(item.key);
				} else {
					item['overdueCount'] = this.overdueCount(item.end_date);
				}
			});
		}

		return this.searchItems = listItems;
	}).restartable()) onInputChange;

	@(task(function*(isSearch = false, searchValue = '') {
		if(isSearch) {
			yield timeout(DEBOUNSE_MS);

			let dropdown = document.querySelector('.ember-power-select-options');
			if(dropdown) dropdown.scrollTop = 0;
		}

		let params = { query_params: { sort: 'name', sort_type: 'asc', per_page: '30', page: 1, q: searchValue }}
		return yield this.infinity.model('project', params, this.EIMForProjectDropdown);
	}).restartable()) onProjectSearch;

	@(task(function* (projectKey) {
		let params = this.projectAndTaskQueryParam('', projectKey);

		let projectList = yield this.fetch.request(`${URLS.suggestIssues}?${params}`, {
			method: 'GET'
		});

		if (projectList.body.issues.length) {
			projectList.body.issues.forEach((issue) => {
				issue['overdueCount'] = this.overdueCount(issue.due_by);
				issue['projectKey'] = getProjectKey(issue.key);
			})
		}

		return projectList.body.issues;
	}).drop()) fetchIssueItems;

	@action
	overdueCount(dueDate) {
		return dueDate ? Math.max(0, moment().diff(dueDate, 'days')) : null;
	}

	@action
	setProjectFilter(item) {
		this.selectedProject = item;
		this.searchDisabled = false;
		this.targetList = 'task';
		this.fetchIssueItems.perform(item.key);
	}

	@action
	triggerOnChange() {
		if (this.args.modelName === 'project-task') {
			this.targetList = 'task';
		}
		this.onInputChange.perform(this.targetList);
	}

	@action
	keyPressed(event) {
		if (event.keyCode === 27) {
			this.searchText = "";
			this.targetList = '';
			this.fetchExistingItems.perform();
		}
	}

	@action
	resetProjectSearch(e) {
		e.preventDefault();
		e.stopPropagation();
		this.searchText = "";
		this.searchTerm = '';
		this.searchTaskEnabled = false;
		this.searchProjectEnabled = false;
		this.targetList = '';
		this.fetchExistingItems.perform();
	}

	@action
	linkAssociate(item) {
		this.associateExistingItem = item;
		this.isAssociateBtnDisabled = false;
	}

	@action
	cancelExistingList() {
		this.args?.cancelCallback?.();
	}

	@action
	loadMore(config) {
		if(config?.extraParams?.query_params?.page) {
			// api queryparams
			config.extraParams.query_params.page = config.currentPage + 1;
		}
		config?.canLoadMore && this.infinity.infinityLoad(config);
	}

	@(task(function*() {
		let url;
		let projectHash = {};
		let isProject = this.args.modelName === 'project';

		let payload = {
			'activity_data': {
				key: this.associateExistingItem.key,
				name: isProject ? this.associateExistingItem.name : this.associateExistingItem.title
			},
			'meta': {
				subject: this.args.parentModel.subject
			},
			'remote_resource_id': this.args.parentModel.id.toString(),
			'remote_resource_type': this.resourceType
		}

		if (isProject) {
			url = URLS.linkProject;
			payload['project'] = {
				'id': this.associateExistingItem.id.toString()
			}
		} else {
			url = URLS.createTask;
			payload['issue'] = {
				'id': this.associateExistingItem.key
			}

			payload['placeholder'] = {
				'projectId': this.selectedProject.key,
				'resourceId': this.args.parentModel.id.toString(),
				'resourceType': this.resourceType
			}

			projectHash = {
				'id': this.selectedProject.key,
				'name': this.selectedProject.name
			}
		}

		yield this.fetch.request(url, {
			method: 'POST',
			body: payload
		}).then((newEntity) => {
			// the last boolean false is passed to the parent component to convey that this is a existing record
			this.args?.existingCallback?.(this.args.modelName, newEntity, projectHash.name, false)
		}).catch((errorContent) => {
			if (errorContent.error[0].error_code === 'duplicate_link') {
				return this.flashMessages.danger(isProject ? this.intl.t('freshrelease.project_already_associated') : this.intl.t('freshrelease.task_already_associated'));
			}
		});
		this.targetList = '';
	}).restartable()) linkExistingAssociate;
}