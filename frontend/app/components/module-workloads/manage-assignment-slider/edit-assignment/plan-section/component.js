import Component from '@glimmer/component';

import { action } from '@ember/object';
import { later } from '@ember/runloop';
import { storageFor } from "ember-local-storage";
import { inject as service } from '@ember/service';
import { timeZone } from 'freshservice/constants/date-time';
import { ENTITY_TYPE } from 'freshservice/constants/workload';
import { TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import { FROALA_OPTIONS, FROALA_OPTIONS_PROJECT_MANAGEMENT } from 'freshservice/constants/froala-editor/workload';

export default class ModuleWorkloadsManageAssignmentSliderEditAssignmentPlanSectionComponent extends Component {

	@service intl;
	@service store;
	@service currentUser;
	@service flashMessages;

	@storageFor("workload") workLoadStorage;

	defaultFields = ['description'];
	projectTaskEffortPlaceholder = 'Eg: 1w 2d 3h 4m';
	ITILEffortPlaceholder = 'Eg: 1h 10m';

	get module() {
		return TASK_TYPE_MAPPING[this.args.modelSchema.taskableType]
	}

	get projectLink() {
		return `/a/project_management/ws/${this.args.key}`;
	}

	get options() {
		let froalaOptions = this.args.assignment.entityName === ENTITY_TYPE.PROJECT_TASK ? FROALA_OPTIONS_PROJECT_MANAGEMENT : FROALA_OPTIONS;
		if (this.args.assignment.focusType) {
			froalaOptions = { ...froalaOptions, autofocus: false }
		}
		return froalaOptions;
	}

	get planFields() {
		return this.args.formFields.filter(field => {
			if (!this.args.applyBusinessRules(this.args.planProperties, field, 'hidden')) {
				return field;
			}
		});
	}

	get timezoneToggleState() {
		return !this.workLoadStorage.get('optOutAgentTimezone').includes(this.currentUser.userId);
	}

	get showBanner() {
		let agentId = this.args.modelSchema.get(this.args.agentKey);
		let hasPlannedEffort = this.planFields.filter(field => field.name === 'planned_effort');
		let canShowBanner = agentId === "-1" || agentId === -1 || !agentId ? false : true && (this.planFields.length && this.planFields.length > hasPlannedEffort.length);
		let zoneOffset = timeZone.find(zone => zone.value === this.currentUser.timeZone)?.name;
		return canShowBanner && (zoneOffset !== this.args.zoneOffset);
	}

	get parentModuleLink() {
		return this.module === 'tickets' ? `/a/tickets/${this.args.modelSchema.taskableDisplayId}` : `/itil/${this.module}/${this.args.modelSchema.taskableDisplayId}`
	}

	/**
	 * identifies the type of model field
	 * @param {{}} field Model field
	 * @return {string} Type of field
	*/
	fieldType(field) {
		return field.name.includes('date') || field.name.includes('due_by') ? 'date' : 'text';
	}

	@action
	handleTimezoneSwitch() {
		let workloadStorageItems = this.workLoadStorage.get('optOutAgentTimezone');
		if (typeof workloadStorageItems === 'string') {
			workloadStorageItems = JSON.parse(workloadStorageItems);
		}
		if (this.workLoadStorage.get('optOutAgentTimezone').includes(this.currentUser.userId)) {
			this.workLoadStorage.set('optOutAgentTimezone', workloadStorageItems.filter(user => +user !== +this.currentUser.userId));
		}
		else {
			this.workLoadStorage.set('optOutAgentTimezone', [...workloadStorageItems, this.currentUser.userId]);
		}
	}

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
	getValidationFailureMessages(fieldName) {
		let failureMessage = '';
		this.args.validationFailures?.forEach(failure => {
			if (failure.attribute === fieldName) {
				failureMessage = failure.message
			}
		});
		return failureMessage;
	}

	@action
	handleEffortFocus(fieldName) {
		later(this, () => {
			if (fieldName === 'description' && !this.args.assignment.focusType) {
				document.querySelector('#wlm-edit-assignments-description .fr-element.fr-view')?.focus()
			}
			if (this.args.assignment.focusType === 'plannedEffort') {
				let plannedEffortElement = document.querySelector('#effort-form-field-wrapper input');
				plannedEffortElement && plannedEffortElement?.focus({ preventScroll: true });
			}
		}, 500);
	}

}
