import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { projectFormFields, WLM_FORM_PROPERTIES } from 'freshservice/constants/workload';


const DEBOUNCE_TIMEOUT = 500;
export default class ModuleWorkloadsManageAssignmentSliderEditAssignmentProjectTaskFormComponent extends Component {

	@service intl;
	@service fetch;
	@service store;

	@tracked formFields = projectFormFields(this.intl);
	@tracked key;
	@tracked name;
	@tracked members = [];
	@tracked priorityList = [];

	planProperties = WLM_FORM_PROPERTIES[this.args.assignment.entityName].planProperties;
	entityDetailsFields = WLM_FORM_PROPERTIES[this.args.assignment.entityName].details;

	get ownerId() {
		return this.args.modelSchema?.ownerId || '';
	}

	get priorityId() {
		return this.args.modelSchema.priorityId || '';
	}

	get projectTaskLink() {
		return `/a/project_management/ws/${this.key}/tasks/${this.args.modelSchema.key}`;
	}

	@task(function* (key) {
		let parentModuleData = yield this.store.queryRecord('project', { 'placeholder[id]': key });
		this.name = parentModuleData.name;
	}).restartable() fetchParentModule;

	@task(function* (term, options, preset) {
		yield timeout(DEBOUNCE_TIMEOUT);
		try {
			let userList = yield this.suggestMembers(term);
			this.members = A([{ id: null, name: '...' }]);
			if (userList.body.users.length) {
				this.members.pushObjects(userList.body.users);
			}
			if (!preset) {
				let currentMember = this.members.filter(member => +member.id === +this.ownerId);
				if (!currentMember.length && options.selected) {
					this.members.pushObject(options.selected);
				}
			}
			let selectedUser = this.ownerId && this.store.peekRecord('user', this.ownerId);
			this.appendExistingData(this.members, selectedUser ? [selectedUser] : [], 'owner', preset);
			return this.members
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() searchMembers;

	@task(function* () {

		try {
			let priorityResponse = yield this.fetch.request(`freshrelease/settings/fetch_issue_priorities?placeholder[projectId]=${this.args.modelSchema.projectKey}`, { method: 'GET' }, false);
			this.priorityList = A([{ id: null, label: '...' }, ...priorityResponse.body.priorities]);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() fetchPriority;

	@action
	showErroMessage(fieldName) {
		let condition = false;
		this.args.validationFailures?.forEach(failure => {
			if (failure.attribute === fieldName) {
				condition = true
			}
		});
		return condition;
	}

	@action
	appendExistingData(list, existingChoice, type, isFirstTime) {
		if (existingChoice && existingChoice.length && isFirstTime) {
			let filteredList = list.filter(option => +option.id !== +existingChoice[0].id);
			type === 'priority' ? this.priorityList = [...filteredList, ...existingChoice] : this.members = [...filteredList, ...existingChoice];
		}
	}

	@action
	suggestMembers(term) {
		let projectKey = this.args.modelSchema.projectKey;
		return this.fetch.request(`freshrelease/settings/suggest_assignees?placeholder[projectId]=${projectKey}&placeholder[query]=${term}`, { method: 'GET' }, false);
	}

	@action
	loadParentModule() {
		this.key = this.args.modelSchema.project.get('key');
		this.fetchParentModule.perform(this.key);
	}

	@action
	loadSuggestOptions() {
		this.fetchPriority.perform();
		this.searchMembers.perform('', {}, true, true);
	}
}
