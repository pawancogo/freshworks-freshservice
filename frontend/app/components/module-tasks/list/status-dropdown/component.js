import StatusDropdown from 'freshservice/components/ui-components/quick-assign/status-dropdown/component';
import { computed } from '@ember/object';

export default class ModuleTasksListEmberTableComponentsStatusDropdownComponent extends StatusDropdown {

	@computed('args.row.taskableType')
	get allStatusChoices() {
		let taskable = this.args.options.config.taskableType[this.args.row.taskableType];
		return this.args.options.config.moduleSpecificTaskStatusChoice[taskable];
	}

	get statusChoices() {
		return this.allStatusChoices.filter(choice => choice.choice_options.deleted === "false");
	}

	get statusValue() {
		/**
		 * For project tasks, taskableType is empty, so we won't get list of choices to get status
		 * using statusName bcz its available for tpcr and project tasks
		 */
		return this.args.row.statusName;
	}

	get getCurrentStatus() {
		return this.allStatusChoices?.find(choice => choice.id == this.args.row.status);
	}

	get isDeletedChoice() {
		return this.getCurrentStatus?.choice_options?.deleted === "true";
	}
}