import BaseListSliderComponent from '../base-list-slider/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { MANAGE_ASSIGNMENT, COMMON_FIELD_NAMES, DEFAULT_MULTI_SORT_OPTIONS } from 'freshservice/constants/workload';


export default class ModuleWorkloadsManageAssignmentSliderComponent extends BaseListSliderComponent {

	@tracked entityPlanType = MANAGE_ASSIGNMENT.STATUS.ALL;
	@tracked entityStatusType = MANAGE_ASSIGNMENT.STATUS.ALL;
	@tracked assignmentToBeEdited = this.args.ganttAssignment;
	@tracked page = 1;

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get showBackLink() {
		return this.args.hideShowBackLink;
	}

	get sliderFilterFormFields() {
		let formSchema = {};
		formSchema.fields = this.getFilteredStatus();
		formSchema.fields = formSchema.fields.filter(field => field.name !== 'group_id');
		return formSchema;
	}

	get commonMultiSelectFields() {
		return { formFields: this.COMMON_FIELDS, formFieldNames: COMMON_FIELD_NAMES };
	}

	get sortOptions() {
		if (this.appliedList.length !== 1) {
			let defaultOptions = DEFAULT_MULTI_SORT_OPTIONS;
			let defaultMultiSelectSort = super.sortOptions.filter(sortOption => defaultOptions.includes(sortOption));
			return defaultMultiSelectSort;
		}
		return super.sortOptions;
	}

	constructor() {
		super(...arguments);
		if (this.workloadService.hasEntities) {
			this.workloadService.clearSliderList();
			this.workloadService.clearSliderItems();
			this.workloadService.clearSliderPaginatedData();
			this.workloadService.updateSliderItemsList(this.workloadService.selectedEntityTypes);
			this.fetchCount.perform();
			this.fetchAssignments.perform();
		}
	}
	/**
	 * When Multi select is applied selected fields will be constructed.
	 * When single select is applied form fields from parent will sent.
	 * @return {object} => {formFields, formFieldNames}
	*/
	getFilterFormFields() {
		if (this.appliedEntity.length !== 1) {
			if (this.appliedEntity.includes('project_task') || this.workloadService.selectedEntityTypes.includes('project_task')) {
				return this.commonMultiSelectFields;
			} else if (this.appliedEntity.includes('task') || this.appliedEntity.length === 0) {
				let { formFields, formFieldNames } = super.getFilterFormFields();
				let workspaceField = formFields.find(field => field.name === 'workspace_id');
				if (workspaceField) {
					return { formFields: [workspaceField, ...this.COMMON_FIELDS], formFieldNames: formFieldNames }
				}
				return this.commonMultiSelectFields;
			}
			else {
				let { formFields, formFieldNames } = super.getFilterFormFields();
				let priorityField = formFields.find(field => field.name === 'priority');
				let workspaceField = formFields.find(field => field.name === 'workspace_id');
				if (workspaceField) {
					return { formFields: [priorityField, workspaceField, ...this.COMMON_FIELDS], formFieldNames: [...formFieldNames, ...COMMON_FIELD_NAMES] }
				}
				return { formFields: [priorityField, ...this.COMMON_FIELDS], formFieldNames: [...formFieldNames, ...COMMON_FIELD_NAMES] }
			}
		}
		return super.getFilterFormFields();
	}

	@action
	onCancelEditAssignment(didSave) {
		if (this.showBackLink) {
			this.args.closeSlider();
			this.currentModelSchema?.rollbackAttributes();
			this.assignmentToBeEdited = null;
		}
		else {
			if (didSave) {
				this.resetPagination();
			}
			super.onCancelEditAssignment(didSave);
		}
	}

	@action
	setPageNav(page) {
		this.page = page;
		this.fetchAssignments.perform(this.page);
	}

	@action
	onAfterSave() {
		this.workloadService.clearSliderList();
		this.workloadService.clearSliderItems();
		this.workloadService.clearSliderPaginatedData();
		this.workloadService.updateSliderItemsList(this.appliedList);
		this.onCancelEditAssignment(true);
		this.resetPagination();
		this.args.refreshMatrixData();
	}

	@action
	applyQueries(queryHash) {
		this.savedView = queryHash;
		let hasWorkType = false;
		this.selectedPriority.clear();
		this.resetStateFilter = false;
		queryHash.forEach(config => {
			if (config.condition === 'work_type') {
				hasWorkType = true;
				this.currentEntityType = config.value;
			}
		});
		this.workloadService.clearSliderList();
		this.workloadService.clearSliderItems();
		this.appliedList = hasWorkType ? this.currentEntityType : this.workloadService.selectedEntityTypes;
		this.workloadService.updateSliderItemsList(this.appliedList);
		this.workloadService.clearSliderPaginatedData();
		this.resetPagination();
	}
}
