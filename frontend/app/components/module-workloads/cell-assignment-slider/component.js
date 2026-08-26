import BaseListSliderComponent from '../base-list-slider/component';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { MANAGE_ASSIGNMENT, PAGE_SIZE, COMMON_FIELD_NAMES, ENTITY_TYPE } from 'freshservice/constants/workload';


export default class ModuleWorkloadsCellAssignmentSliderComponent extends BaseListSliderComponent {
	@service dhtmlxScheduler;
	@service('workload') workloadService;
	@tracked page = 1;
	@tracked entityPlanType = MANAGE_ASSIGNMENT.STATUS.ALL;
	@tracked entityStatusType = MANAGE_ASSIGNMENT.STATUS.ALL;

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get fetchAssignmentsParams() {
		return {
			perPage: PAGE_SIZE,
			userId: this.args.userId,
			period: this.args.cellClickData.period,
			planType: this.entityPlanType,
			store: this.workloadService,
			currentEntity: this.currentEntityType,
			queryHash: this.transformWorkspaceQueryHash(this.selectedView.queryHash),
			storeFindMethod: 'fetchDayLevelInfo'
		}
	}

	transformWorkspaceQueryHash(queryHash) {
		if(!this.currentAccount.hasTempFeature('msp_ws_multi_select')) {
			return queryHash;
		}
		let params = [];
		queryHash.forEach(config => {
			let updatedConfig = Object.assign({}, config);
			if(this.currentEntityType.includes(ENTITY_TYPE.TICKET) && updatedConfig.condition === 'workspace_id') {
				updatedConfig.operator = 'is_in';
				updatedConfig.value = [{ id : updatedConfig.value }];
			}
			params.push(updatedConfig)
		});
		return params;
	}

	@action
	isAllPageDataFetched(page) {
		return this.workloadService.fetchedPagesList.includes(page) || !this.workloadService.canFetchMoreEntityData;
	}

	get sliderFilterFormFields() {
		let formSchema = {};
		formSchema.fields = this.getFilteredStatus(false);
		formSchema.fields = formSchema.fields.filter(field => field.name !== 'group_id');
		return formSchema;
	}

	get commonMultiSelectFields() {
		return { formFields: this.COMMON_FIELDS, formFieldNames: COMMON_FIELD_NAMES };
	}


	/**
	 * When Multi select is applied selected fields will be constructed.
	 * When single select is applied form fields from parent will sent.
	 * @return {object} => {formFields, formFieldNames}
	*/
	getFilterFormFields() {
		if (this.appliedEntity.length !== 1) {
			if (this.appliedEntity.includes('task') || this.appliedEntity.includes('project_task') || this.appliedEntity.length === 0) {
				return this.commonMultiSelectFields;
			}
			else {
				let { formFields, formFieldNames } = super.getFilterFormFields();
				let priorityField = formFields.find(field => field.name === 'priority');
				return { formFields: [priorityField, ...this.COMMON_FIELDS], formFieldNames: [...formFieldNames, ...COMMON_FIELD_NAMES] }
			}
		}
		return super.getFilterFormFields();
	}

	constructor() {
		super(...arguments);
		this.setEntities();
		if (this.workloadService.hasEntities) {
			this.workloadService.clearEntityTracker();
			this.setEntities();
			this.workloadService.clearEntityPaginatedLoadTracker();
			this.fetchCount.perform();
			this.fetchAssignments.perform();
		}
	}

	@task(function* () {
		this.paginationCount = 0;
		let paginationParams = { ...this.fetchAssignmentsParams, ...{ only: 'count' } };
		let countData = yield this.workloadService.fetchDayCountInfo(paginationParams);
		countData.forEach(({ response }) => {
			this.paginationCount += 'body' in response ? response.body.meta.total : response.count;
		});
	}).restartable() fetchCount;


	@action
	setEntities(entities) {
		this.appliedList = (entities && entities.length) ? entities : this.args.entityFilters.split(',');
		this.workloadService.updateAppliedEntities(this.appliedList);
	}

	@action
	setPageNav(page){
		this.page = page;
		this.fetchAssignments.perform(this.page);
	}

	@action
	closeModal() {
		this.setEntities();
		this.args.refreshMatrixData();
		this.args.updateActiveSection?.();
		this.workloadService.clearEntityTracker();
		this.dhtmlxScheduler.schedulerInstance.clearAll();
		this.workloadService.clearEntityPaginatedLoadTracker();
	}

	@action
	onAfterSave() {
		this.workloadService.clearEntityTracker();
		this.workloadService.clearSliderPaginatedData();
		this.setEntities(this.appliedList);
		this.workloadService.clearEntityPaginatedLoadTracker();
		this.onCancelEditAssignment(true);
		this.resetPagination();
	}

	@action
	applyQueries(queryHash) {
		this.savedView = queryHash;
		this.resetStateFilter = false;
		this.selectedPriority.clear();
		let hasWorkType = false;
		queryHash.forEach(config => {
			if (config.condition === 'work_type') {
				hasWorkType = true;
				this.currentEntityType = config.value;
			}
		});
		if (!hasWorkType) {
			this.currentEntityType = [];
		}
		this.workloadService.clearEntityTracker();
		this.setEntities(this.currentEntityType);
		this.workloadService.clearEntityPaginatedLoadTracker();
		this.workloadService.clearSliderPaginatedData();
		this.resetPagination();
	}
}
