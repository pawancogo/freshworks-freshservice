import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { inject as service } from "@ember/service";
import { action, set, setProperties } from '@ember/object';
import { task, timeout, didCancel } from 'ember-concurrency';

import moment from 'moment';

import { URLS, getResourceType } from 'freshservice/constants/app-components/project';
import JSONtoQueryString from 'freshservice/utils/json-to-querystring';
import InfinityModel from 'ember-infinity/lib/infinity-model';

const DEBOUNCE_MS = 350;
const SEARCH_TERM_MIN_LENGTH = 2;

const hashVariableNames = {
	'reporterId': 'reporters',
	'ownerId': 'members'
}

export default class ModuleProjectNewTask extends Component {
	@service store;
	@service fetch;
	@service intl;
	@service infinity;
	@service flashMessages;
	@service currentAccount;

	currentDate = new Date();

	@tracked selectedProjectKey = null;
	@tracked selectedProjectName = null;
	@tracked hasErrors = false;
	@tracked recentSearchResult = null;
	@tracked searchEnabled = false;

	constructor() {
		super(...arguments);
		this.createRecord();
		this.fetchProjects.perform();
		this.reporterSearch.perform();
	}

	createRecord() {
		this.modelSchema = this.store.createRecord('issue', this.args.config.defaultSelectedOptions);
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

	get dateFieldOptions() {
		let currentYear = this.currentDate.getFullYear();
		let currentMonth = this.currentDate.getMonth();

		return {
			dateFormat: this.currentAccount.accountDateFormat,
			allowClear: false,
			startYear: currentYear,
			endYear: (currentYear + 10),
			startMonth: currentMonth
		}
	}

	get resourceType() {
		return getResourceType(this.args.parentModel, this.args?.moduleName);
	}

	userParams(query = "") {
		return JSONtoQueryString({
			"placeholder":{
				"query": query,
				"scope": "include_guests",
				"projectId": this.selectedProjectKey
			}
		});
	}

	projectParams(query = "") {
		return JSONtoQueryString({
			"query_params":{
				"sort": "name",
				"sort_type": "asc",
				"per_page": "750",
				"q": query
			}
		});
	}

	get propertiesParams() {
		return JSONtoQueryString({
			"placeholder":{
				"projectId": this.selectedProjectKey
			}
		});
	}

	get projectListDropdownOptions() {
		return this.fetchProjects.lastSuccessful?.value;
	}

	@action
	convertIdToString(arrayList) {
		if (arrayList instanceof Array && arrayList.length) {
			return arrayList.forEach((data) => data.id = data.id.toString());
		}
	}

	@(task(function* (isSearch = false, searchValue = '') {
		if(isSearch) {
			yield timeout(DEBOUNCE_MS);

			let dropdown = document.querySelector('.ember-power-select-options');
			if(dropdown) dropdown.scrollTop = 0;
		}

		let params = { query_params:{ sort: 'name', sort_type: 'asc', per_page: '30', q: searchValue, page: 1 }};
		return yield this.infinity.model('project', params, this.EIMForProjectDropdown);
	}).drop()) fetchProjects;

	@(task(function* () {
		let projectMemberList = yield this.fetch.request(`${URLS.suggestAssignees}?${this.userParams()}`, { method: 'GET' });
		let priorityList = yield this.fetch.request(`${URLS.fetchTaskPriorities}?${this.propertiesParams}`,  { method: 'GET' });
		let issueTypeList = yield this.fetch.request(`${URLS.fetchTaskType}?${this.propertiesParams}`,  { method: 'GET' });

		let payloadResponseList = [projectMemberList.body.users, priorityList.body.priorities, issueTypeList.body.issue_types];
		payloadResponseList.forEach((arrayList) => {
			this.convertIdToString(arrayList);
		});

		return {
			'members': projectMemberList.body.users,
			'priorities': priorityList.body.priorities,
			'issueTypes': issueTypeList.body.issue_types.filter(issuetype => issuetype.level !== 'sub_task')
		}
	}).drop()) fetchFormOptions;

	@(task(function* () {
		let issueTypeList = yield this.fetch.request(`${URLS.fetchTaskType}?${this.propertiesParams}`, { method: 'GET' });

		if (issueTypeList.body.issue_types.length) {
			issueTypeList.body.issue_types.forEach(issueType => issueType.id = issueType.id.toString());
		}

		return issueTypeList.body.issue_types;
	}).drop()) issueTypeOptions;

	@(task(function* (propertyName, searchTerm, templateOptions) {
		yield timeout(DEBOUNCE_MS);

		if (searchTerm.length < SEARCH_TERM_MIN_LENGTH) {
			this.recentSearchResult = null;
			this.searchEnabled = false;
			return;
		}

		this.searchEnabled = true;
		let userURL = (propertyName === 'owner') ? `${URLS.suggestAssignees}?${this.userParams(searchTerm)}` : `${URLS.suggestReporter}?${this.userParams(searchTerm)}`;
		let targetUrl = (propertyName === 'project') ? `${URLS.fetchProjects}?${this.projectParams(searchTerm)}` : userURL;
		let searchList = yield this.fetch.request(targetUrl, { method: 'GET' });

		if (searchList.body?.users?.length) {
			searchList.body.users.forEach(user => user.id = user.id.toString());
		}

		this.recentSearchResult = (propertyName === 'project') ? searchList.body.projects : searchList.body.users;

		return templateOptions.results = this.recentSearchResult;
	}).restartable()) fieldSearch;

	@(task(function* (searchTerm) {
		let userURL = `${URLS.suggestReporter}?scope=include_guests&q=${searchTerm}`
		let response = yield this.fetch.request(userURL, { method: 'GET' });

		if (response.users?.length) {
			response.users.forEach(user => user.id = user.id.toString());
		}
		return response.users;
	}).restartable()) reporterSearch;

	@(task(function* () {
		let modelSchema = this.modelSchema;
		let { validations } = yield modelSchema.validate();

		if (modelSchema.hasDirtyAttributes && validations.isValid) {
			this.hasErrors = false;

			let payload = {
				'meta': {
					'subject': modelSchema.title
				},
				'issue': {
					'description': modelSchema.description,
					'due_by': moment(modelSchema.dueBy).format("YYYY-MM-DD HH:mm:ss"),
					'title': modelSchema.title,
					'owner_id': modelSchema.ownerId,
					'priority_id': modelSchema.priorityId,
					'reporter_id': modelSchema.reporterId,
					'issue_type_id': modelSchema.issueTypeId,
					'start_date': moment(modelSchema.startDate).format("YYYY-MM-DD HH:mm:ss")
				},
				'placeholder': {
					'projectId': modelSchema.projectId,
					'resourceId': this.args.parentModel.id.toString(),
					'resourceType': this.resourceType
				},
				'remote_resource_id': this.args.parentModel.id.toString(),
				'remote_resource_type': this.resourceType
			}

			yield this.fetch.request(URLS.createTask, {
				method: 'POST',
				body: payload
			}).then((newEntity) => {
				this.args?.saveCallback?.('project-task', newEntity, this.selectedProjectName, true);
				this.flashMessages.success(this.intl.t('freshrelease.task_associated'));
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
		} else {
			this.hasErrors = true;
		}
	}).drop()) formSubmit;

	@action
	loadMore(config) {
		if(config?.extraParams?.query_params?.page) {
			// api queryparams
			config.extraParams.query_params.page = config.currentPage + 1;
		}
		config?.canLoadMore && this.infinity.infinityLoad(config);
	}

	@action
	update(model, property, value, fieldConfig) {
		if (property === 'projectId' && value) {
			this.selectedProjectKey = value;
			this.selectedProjectName = fieldConfig.options.findBy('key', value)?.name;
			if (this.searchEnabled) {
				let selectedValue = this.recentSearchResult.find(obj => obj.key === value);
				let targetArray = this.fetchProjects.lastSuccessful.value;
				if(!targetArray?.getEach('key').includes(value)) {
					targetArray.pushObject(selectedValue);
				}
				this.selectedProjectName  = selectedValue?.name
			}

			this.fetchFormOptions.perform().then(() => {
				this.resetModel(this.modelSchema);
			}).catch((e) => {
				// in case task cancellation, do not throw any error
				if (!didCancel(e)) {
					throw e;
				}
			});
		} else if ((property === 'reporterId' || property === 'ownerId') && value && this.searchEnabled) {
			let selectedValue = this.recentSearchResult.find(obj => obj.id === value);
			let userPropertyName = hashVariableNames[property];
			let targetArray = this.fetchFormOptions.lastSuccessful.value[userPropertyName];
			if (!targetArray?.getEach('id').includes(value)) {
				targetArray.pushObject(selectedValue);
			}
		}

		set(model, property, value);
		this.searchEnabled = false;
		this.recentSearchResult = null;
	}

	@action
	resetModel(model) {
		setProperties(model, {
			priorityId: null,
			issueTypeId: null,
			reporterId: null,
			ownerId: null
		});
	}

	@action
	cancelForm() {
		this.modelSchema?.rollbackAttributes();
		this.args?.cancelCallback?.(this.modelSchema);
	}
}
