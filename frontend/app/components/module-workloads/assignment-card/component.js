import moment from 'moment';
import Component from '@glimmer/component';

import { action } from "@ember/object";
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { DELIMITER, ENTITY_TYPE_ICON, GANTT_STATUS_CATEGORY } from 'freshservice/constants/workload';
export default class ModuleWorkloadsAssignmentCardComponent extends Component {
	delimiter = DELIMITER;

	@service intl;

	@tracked showQuickEdit = false;
	@tracked didModelFetch = false;
	@tracked assignToState = false;
	@tracked hasSelection = false;

	get entityTypeIcon() {
		return ENTITY_TYPE_ICON[this.args.assignment.entityName];
	}

	get entityId() {
		return this.args.assignment.id;
	}

	get isChecked() {
		return this.args.selectionList.includes(this.entityId);
	}

	get effortPerDay() {
		if (this.args.assignment.effortPerDay) {
			let duration = moment.duration(this.args.assignment.effortPerDay, 'minutes');
			let effortTemplate = duration.hours() ? `${duration.hours()}${this.intl.t('fs.common.hour')} ` : '';
			effortTemplate += duration.minutes() ? `${duration.minutes()}${this.intl.t('fs.common.minutes')}` : '';
			return effortTemplate;
		}
		return this.intl.t('fs.common.not_set')
	}

	get statusCategoryLabel() {
		return GANTT_STATUS_CATEGORY.find((status) => status.statusCategory === this.args.assignment.statusCategory)?.label;
	}

	@action
	onEdit() {
		this.args.editAssginment(this.args.assignment);
	}

	@action
	onUpdateCheckBox(e) {
		this.hasSelection = e.target.checked;
		this.args.bulkSelectCheckCallback(e.target.checked, this.entityId);
	}

	@action
	resetGroupAgentHandler() {
		this.showQuickEdit = false;
		this.assignToState = false;
	}

	@action
	setGroupAgentHandler() {
		if (!this.args.selectionList?.length) {
			this.showQuickEdit = true;
		}
	}

	@action
	updateDidModelFetch() {
		this.didModelFetch = true;
	}

	@action
	setAssignToState(state) {
		this.assignToState = state;
	}

}
