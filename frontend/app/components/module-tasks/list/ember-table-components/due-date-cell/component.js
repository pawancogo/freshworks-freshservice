import DateComponent from 'freshservice/components/ui-components/ember-table-wrapper/common-cell-components/date-cell/component';
import { computed } from '@ember/object';
import moment from 'moment';
import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';

export default class ModuleTasksListEmberTableComponentsDueDateCellComponent extends DateComponent {
	completedStatusId = MODULE_CONFIG.completedStatusId;

	get showInfoDetail() {
		let nonCompletedStatus = this.args.row.status !== this.completedStatusId;
		if (this.args.row.projectTask) {
			/**
			 * Special handling for project tasks:
			 * - For project tasks, both `status` and `statusName` properties are strings.
			 * - The `status` property is translated, while `statusName` is not.
			 * - Checking if the task is completed using the untranslated `statusName` property.
			 */
			nonCompletedStatus = this.args.row.statusName !== 'Completed';
		}
		return {
			overDue: nonCompletedStatus  && moment().isAfter(moment(this.args.row.dueDate)),
			olaPaused: nonCompletedStatus && this.statusChoices?.find(status => status.id == this.args.row.status)?.choice_options?.ola_timer === 'false'
		}
	}

	@computed('args.row.taskableType')
	get statusChoices() {
		let taskable = this.args.options.config.taskableType[this.args.row.taskableType];
		return this.args.options.config.moduleSpecificTaskStatusChoice[taskable];
	}  
}