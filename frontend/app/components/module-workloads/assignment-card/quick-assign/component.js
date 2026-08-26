import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { API_TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import { ENTITY_TYPE, AGENT_KEY_MAPPING } from 'freshservice/constants/workload';

const EDITABLE = 'isEditable';
const DEBOUNCE_TIMEOUT = 500;
const SUGGEST_PROJECT_MEMBERS = 'freshrelease/settings/suggest_assignees';
export default class ModuleWorkloadsAssignmentCardQuickAssignComponent extends Component {

	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@service('workload') workloadService;
	@tracked model;

	isRTL = false;
	selectedRows = [];

	get searchPlaceholder() {
		if (this.args.assignment.entityName === ENTITY_TYPE['PROJECT_TASK']) {
			return 'fs.common.search_agents_requesters';
		}
		return '';
	}

	get projectKey() {
		return this.args.assignment.humanDisplayId.split('-')[0];
	}

	get agentKey() {
		return AGENT_KEY_MAPPING[this.args.assignment.entityName]
	}

	constructor() {
		super(...arguments);
		this.getExistingModel();
	}

	@task(function* (canOveride) {

		if (!this.args.didModelFetch || canOveride) {
			if (this.args.assignment.entityName === ENTITY_TYPE.IT_TASK) {
				let currentTask = this.store.peekAll(ENTITY_TYPE.IT_TASK).filterBy('humanDisplayId', this.args.assignment.humanDisplayId)[0];
				let moduleName = API_TASK_TYPE_MAPPING[currentTask.taskableType];
				this.model = yield this.store.findRecord(this.args.assignment.entityName, this.args.assignment.id, {
					adapterOptions: {
						[`${moduleName}_id`]: currentTask.taskableDisplayId,
						moduleName
					}
				});
				this.model.displayId = +this.model.id;
			}
			else if (this.args.assignment.entityName === ENTITY_TYPE.PROJECT_TASK) {
				this.model = yield this.store.findRecord('issue', this.args.assignment.id, {
					adapterOptions: {
						'project_id': this.projectKey
					}
				});
			}
			else {
				this.model = yield this.store.findRecord(this.args.assignment.entityName, this.args.assignment.displayId);
			}
			this.args.updateDidModelFetch();
		}
		else {
			this.getExistingModel();
		}
		if (this.model) {
			set(this.model, 'isEditable', this.args.assignment.isEditable);
		}
		this.handleShowQuickAssign()
	}).restartable() fetchEntityModel;

	@(task(function* (searchName) {
		yield timeout(DEBOUNCE_TIMEOUT);
		let members = yield this.fetch.request(`${SUGGEST_PROJECT_MEMBERS}?placeholder[projectId]=${this.projectKey}&placeholder[query]=${searchName}`, { method: 'GET' }, false);
		let agents = members.body.users.map(agent => { return { ...agent, displayName: agent.name } })
		return agents;
	}).restartable())
	loadProjectMembersList;

	@action
	agentAssignSuccessCallback(quickAssignResponse, response) {
		let errorMessage = response?.failed_flash?.[0];
		if (errorMessage) {
			this.flashMessages.danger(errorMessage);
		}
		else {
			if (!this.args.isCellSlider) {
				this.args.refreshMatrixData();
			}
			this.fetchEntityModel.perform(true);
			this.workloadService.clearSliderList();
			this.workloadService.clearSliderItems();
			this.workloadService.clearEntityTracker();
			this.workloadService.clearSliderPaginatedData();
			this.workloadService.clearEntityPaginatedLoadTracker();
			this.workloadService.updateSliderItemsList(this.args.appliedList);
			this.workloadService.updateAppliedEntities(this.args.appliedList);
			this.args.resetPagination();
		}
	}

	@action
	initiateFetchModel() {
		this.fetchEntityModel.perform();
	}

	@action
	handleShowQuickAssign() {
		if (this.args.assignment.entityName !== ENTITY_TYPE.TICKET) {
			set(this.model, EDITABLE, this.args.assignment.isEditable);
		}
	}

	@action
	getExistingModel() {
		if (this.args.assignment.entityName === 'project_task') {
			this.model = this.store.peekRecord('issue', this.args.assignment.id);
		}
		else {
			let entities = this.store.peekAll(this.args.assignment.entityName).filterBy('humanDisplayId', this.args.assignment.humanDisplayId);
			this.model = entities[0];
		}
		if (this.model) {
			set(this.model, 'isEditable', this.args.assignment.isEditable);
		}
	}
}
