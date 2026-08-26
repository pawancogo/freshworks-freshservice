import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { computed } from '@ember/object';
import { taskFormFields, WLM_FORM_PROPERTIES } from 'freshservice/constants/workload';
import { getStatusOptions, TASKS, API_TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';

export default class ModuleWorkloadsManageAssignmentSliderEditAssignmentTaskFormComponent extends Component {

	@service intl;
	@service currentAccount;
	@service('workload') workloadService;
	@service store;
	@service('tasks') tasksService;

	formFields = taskFormFields(this.intl, this.currentAccount, getStatusOptions);
	planProperties = this.workloadService.isWorkloadEnabled ? WLM_FORM_PROPERTIES.planProperties : [];
	entityDetailsFields = WLM_FORM_PROPERTIES[this.args.assignment.entityName].details;

	constructor() {
		super(...arguments);
		this.fetchTaskFields.perform();
	}

	@task(function* () {
		let taskableType = API_TASK_TYPE_MAPPING[this.args.modelSchema.taskableType];
		if(taskableType) {
			let fields = this.store.peekAll(`${taskableType}-task-field`);
			if(!fields.length) {
				fields = yield this.store.query(`${taskableType}-task-field`, { include_deleted_choices : true })
			}
			let dynamicStatusField = fields.findBy('name', 'status');
			this.statusField.choices = dynamicStatusField.choices;
		}
	}) fetchTaskFields;

	get statusField() {
		return this.formFields.find(field => field.name === 'status');
	}

	@computed('args.modelSchema.status', 'fetchTaskFields.lastPerformed.isFinished')
	get updatedFormFields() {
		//need to hide due date if ola paused and status is not closed.
		let statusValue = this.statusField.choices.find(choice => choice.id == this.args.modelSchema.status);
		if(statusValue?.choice_options?.ola_timer === "false" && this.args.modelSchema.status !== TASKS.TASK_STATUS.CLOSED) {
			return this.formFields.filter(field => field.name !== 'due_date');
		}
		return this.formFields;
	}
}
