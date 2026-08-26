import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from "@ember/service";

import { URLS, getProjectKey, getResourceType } from 'freshservice/constants/app-components/project';
import JSONtoQueryString from 'freshservice/utils/json-to-querystring';

export default class AssociationsProject extends Component {
	@service fetch;
	@service intl;
	@service currentUser;
	@service flashMessages;
	@service('project') projectService;

	@tracked newForm = true;
	@tracked detachModalTitle = null;
	@tracked detachModelData = null;
	@tracked detachUrl = null;
	@tracked showDetachConfirmModal = false;
	@tracked detachModuleName = null;
	@tracked newFormSchema = null;

	get isProjectModalOpen() {
		return this.args.showProjectModal;
	}

	get projectTaskCardConfig() {
		return this.args.config?.find(config => config.subModuleName === 'project-task');
	}

	get projectCardConfig() {
		return this.args.config?.find(config => config.subModuleName === 'project');
	}

	get isProjectsRunning() {
		return this.fetchProjectAssociations.isRunning;
	}

	get projects() {
		return this.fetchProjectAssociations.lastSuccessful?.value || [];
	}

	get isTasksRunning() {
		return this.fetchProjectIssuesAssociations.isRunning;
	}

	get tasks() {
		return this.fetchProjectIssuesAssociations.lastSuccessful?.value || [];
	}

	constructor() {
		super(...arguments);

		this.fetchProjectAssociations.perform().then(() => {
			return this.args?.projectInstance?.(this.fetchProjectAssociations);
		});
		this.fetchProjectIssuesAssociations.perform().then(() => {
			return this.args?.projectTaskInstance?.(this.fetchProjectIssuesAssociations);
		});
	}

	get resourceType() {
		return getResourceType(this.args?.model, this.args?.moduleName);
	}

	projectParam() {
		return JSONtoQueryString({
			"placeholder":{
				"resourceId": this.args.model.id,
				"resourceType": this.resourceType
			}
		});
	}

	iterateProjectData(moduleName, iterativeItem, iterateSideLoadItem, conditionKeyName, newKeyName) {
		if (iterateSideLoadItem && iterateSideLoadItem.length) {
			iterativeItem.forEach((iterativeItem) => {
				iterateSideLoadItem.forEach((item) => {
					if (item.id === iterativeItem[conditionKeyName]) {
						iterativeItem[newKeyName] = item.name;
					}
				});
			});
		}

		this.isAssociationEmpty(moduleName, null, !iterativeItem?.length);
		return A(iterativeItem);
	}

	@(task(function* () {
		let projectList = yield this.fetch.request(`${URLS.fetchLinkedProjects}?${this.projectParam()}`, {
			method: 'GET'
		}).catch(() => {
			this.isAssociationEmpty('project', null, true);
		});

		return this.iterateProjectData('project', projectList?.body?.projects, projectList?.body?.users, 'owner_id', 'ownerName');
	}).drop()) fetchProjectAssociations;

	@(task(function* () {
		let projectList = yield this.fetch.request(`${URLS.fetchLinkedTasks}?${this.projectParam()}`, {
			method: 'GET'
		}).catch(() => {
			this.isAssociationEmpty('project-task', null, true);
		});

		return this.iterateProjectData('project-task', projectList?.body?.issues, projectList?.body?.projects, 'project_id', 'projectName');
	}).drop()) fetchProjectIssuesAssociations;

	@action
	associateDelete(modelTitle, modelData) {
		let projectKey = modelData.key;

		if (modelTitle !== 'project') {
			projectKey = getProjectKey(modelData.key);
		}
		this.detachModuleName = modelTitle;
		this.detachModalTitle = modelTitle === 'project' ? this.intl.t('freshrelease.project') : this.intl.t('freshrelease.task_v3');
		this.detachModelData = modelData;

		let url = (modelTitle === 'project') ? URLS.projectUrl : URLS.projectTaskUrl;
		this.detachUrl = this.projectService.freshreleaseDomain + this.intl.formatMessage(url, {
			projectID: projectKey,
			taskID: modelData.key
		});

		this.showDetachConfirmModal = true;
	}

	@action
	detachAssociatedItem() {
		let url;
		let payload = {};
		let item = this.detachModelData;

		if (this.detachModuleName === 'project') {
			url = URLS.unlinkProject;
			payload = {
				'activity_data': {
					key: item.key,
					name: item.name
				},
				'project_key': item.key,
				'project_id': item.id.toString(),
				'remote_resource_id': this.args.model.id.toString(),
				'remote_resource_type': this.resourceType
			}
		} else {
			url = URLS.unlinkTask;
			let projectKey = getProjectKey(item.key);
			payload = {
				'activity_data': {
					key: item.key,
					name: item.title
				},
				'issue_id': item.key,
				'placeholder': {
					'projectId': projectKey,
					'resourceId': this.args.model.id.toString(),
					'resourceType': this.resourceType
				}
			}
		}
		this.fetch.request(url, {
			method: 'POST',
			body: payload
		}).then(() => {
			let list = (this.detachModuleName === 'project') ? this.fetchProjectAssociations.lastSuccessful.value : this.fetchProjectIssuesAssociations.lastSuccessful.value;
			// focus to detach button on removal of current item
			let currentIndex = list.indexOf(item);
			let nextIndex = list[currentIndex + 1] || list[currentIndex - 1];
			document.getElementById(`detach-btn-${nextIndex?.id}`)?.focus();
			if(!nextIndex) {
				document.querySelector('.association-wrapper .association-dropdown .ember-basic-dropdown-trigger')?.focus();
			}

			list.removeObject(item);
			this.showDetachConfirmModal = false;
			this.args?.afterDetachMeta?.(this.detachModalTitle, !list.length);
			this.args?.tabCountUpdate?.(-1);
			if(this.detachModuleName === 'project') {
				this.flashMessages.success(this.intl.t('freshrelease.project_dissociated'));
			} else {
				this.flashMessages.success(this.intl.t('freshrelease.task_dissociated'));
			}
		}).catch((error) => {
			let errorMessage = this.intl.t('fs.errors.something_went_wrong');
			if (error.error?.length && error.error[0].error_code != 500) {
				errorMessage = error.error[0].message;
			}
			this.flashMessages.danger(errorMessage);
		});
	}

	@action
	isAssociationEmpty(modelName, subModelName = null, value) {
		this.args?.isCardEmpty?.(modelName, subModelName, value);
	}
}
