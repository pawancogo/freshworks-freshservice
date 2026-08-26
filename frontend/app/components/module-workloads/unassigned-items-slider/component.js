import BaseListSliderComponent from '../base-list-slider/component';

import { action, set } from '@ember/object';
import { pluralize } from 'ember-inflector';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { getStatusOptions } from 'freshservice/constants/common/tasks';
import { constructBulkAssignmentPayload } from 'freshservice/utils/workload';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { MANAGE_ASSIGNMENT, ENTITY_TYPE, PAGE_SIZE, UNASSIGNED_USER_ID, UNASSIGNED_FILTER_FIELDS, getWorkloadFilterTypes, AGENT_ASSIGN_ONLY_MODULES, BULK_ASSIGN_ENDPOINTS, PICK_UP_MAPPING, BULK_ASSIGN_ERROR_MAPPING, PROJECT_TASK_ME_USER_ID } from 'freshservice/constants/workload';
const DEBOUNCE_TIMEOUT = 500;
const PCR_MODULES = [ENTITY_TYPE.PROBLEM, ENTITY_TYPE.CHANGE, ENTITY_TYPE.RELEASE];
const EntityTypeSortOptions = {
	task: ['due_date', 'created_at', 'updated_at', 'status'],
	project_task: ['created_at', 'updated_at', 'planned_start_date', 'planned_end_date', 'priority_id', 'status_id', 'due_by'],
	ticket: ['due_by', 'created_at', 'updated_at', 'priority', 'status'],
	problem: ['due_by', 'created_at', 'updated_at', 'priority', 'status'],
	change: ['created_at', 'updated_at', 'planned_start_date', 'planned_end_date', 'priority', 'status'],
	release: ['created_at', 'updated_at', 'planned_start_date', 'planned_end_date', 'priority', 'status']
};

export default class ModuleWorkloadsUnassignedItemsSliderComponent extends BaseListSliderComponent {
	@service intl;
	@service fetch;
	@service currentUser;
	@service moduleFields;
	@service flashMessages;
	@service('workload') workloadService;

	@tracked page = 1;
	@tracked bulkFailedItemsInfo;
	@tracked bulkSelectedItems;
	@tracked bulkActionsFailedTicketsModal = false;
	@tracked entityPlanType = MANAGE_ASSIGNMENT.STATUS.ALL;
	@tracked statusChoice = MANAGE_ASSIGNMENT.STATUS.ALL;
	@tracked priorityChoice = MANAGE_ASSIGNMENT.STATUS.ALL;
	@tracked groupChoice = MANAGE_ASSIGNMENT.STATUS.ALL;
	@tracked projectChoice = MANAGE_ASSIGNMENT.STATUS.ALL;

	globalWorkspace = GLOBAL_WORKSPACE_DISPLAY_ID;
	FILTER_FIELDS = UNASSIGNED_FILTER_FIELDS;
	COMMON_FIELDS = [
		{
			"name": "work_type",
			"label": "fs.workload.assignment.work_type",
			"choices": this.workloadService.selectedEntityTypesHash,
			"defaultField": true,
			"fieldType": "custom_dropdown",
			"translated": true,
			"optionLabelPath": "label",
			"optionValuePath": "value"
		}
	]

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get emptyListMessage() {
		return this.intl.t('fs.workload.unassigned_items.empty_list');
	}

	get freshreleaseUser() {
		return { displayName: this.currentUser.userName, id: PROJECT_TASK_ME_USER_ID };
	}

	get selectedModule() {
		return this.currentEntityType[0];
	}

	get currentModule() {
		return pluralize(this.selectedModule);
	}

	get agentOnlyAssignment() {
		return AGENT_ASSIGN_ONLY_MODULES.includes(this.selectedModule);
	}

	get searchPlaceholder() {
		let placeholder = '';
		if (this.selectedModule === ENTITY_TYPE.PROJECT_TASK) {
			placeholder = 'fs.common.search_agents_requesters'
		}
		else if (this.agentOnlyAssignment) {
			placeholder = 'fs.common.search_agents';
		}
		return placeholder;
	}

	get selectedRows() {
		return this._peekRecordsFromStore(this.selectionList);
	}

	get pageTotalCount() {
		let pageEnd = Math.min(this.page * PAGE_SIZE, this.paginationCount);
		let pageStart = (this.page * PAGE_SIZE) - PAGE_SIZE + 1;
		return pageEnd - pageStart + 1;
	}

	get isInderterminateState() {
		return this.selectionList.length && this.pageTotalCount !== this.selectionList.length;
	}

	get hasCustomBulkAssign() {
		return this.selectedModule !== ENTITY_TYPE.TICKET;
	}

	get isAllSelected() {
		return this.selectionList.length && (this.pageTotalCount === this.selectionList.length);
	}

	get sortOptions() {
		return EntityTypeSortOptions[this.currentEntityType.toString()];
	}

	get assignmentType() {
		return MANAGE_ASSIGNMENT.TYPE.UNASSIGNED;
	}

	get unassignedUserID() {
		return this.currentEntityType.includes(ENTITY_TYPE.PROJECT_TASK) ? UNASSIGNED_USER_ID.PROJECT_TASK : UNASSIGNED_USER_ID.TPCR;
	}

	get sliderFilterFormFields() {
		let formSchema = {};
		formSchema.fields = this.getFilteredStatus();
		return formSchema;
	}

	get fetchAssignmentsParams() {
		return {
			perPage: PAGE_SIZE,
			shouldSort: false,
			sortBy: this.sortBy,
			sortOrder: this.sortOrder,
			planType: this.entityPlanType,
			statusId: this.statusChoice,
			priorityId: this.priorityChoice,
			groupId: this.groupChoice,
			projectId: this.projectChoice,
			userId: this.unassignedUserID,
			store: this.workloadService,
			storeFindMethod: 'fetchAssignments',
			queryHash: this.transformQueryHash(this.selectedView.queryHash),
			assignmentType: this.assignmentType
		};
	}

	get workloadFilterFieldType() {
		let fieldTypes = getWorkloadFilterTypes(this.intl);
		fieldTypes.work_type.inputType = 'power-select-field';
		return fieldTypes;
	}

	constructor() {
		super(...arguments);
		if (this.workloadService.hasEntities) {
			this.setCurrentEntity();
			this.workloadService.clearSliderList();
			this.workloadService.clearSliderItems();
			this.workloadService.clearSliderPaginatedData();
			this.workloadService.updateSliderItemsList(this.appliedEntity);
			this.fetchCount.perform();
			this.fetchAssignments.perform();
		}
	}

	/**
	 * Fetches the entity model from store.
	 * @param {Array} list - Ids of selected entities
	 * @return {Array} Model Record of selected entities
	*/
	_peekRecordsFromStore(list) {
		let moduleName = this.selectedModule === ENTITY_TYPE.PROJECT_TASK ? 'issue' : this.selectedModule;
		return list.map(id => this.store.peekRecord(moduleName, id));
	}

	/**
	 * Gets the list of failure Ids.
	 * @param {Object} response - Assignment response with errors in case if there are failures.
	 * @return {Array} Returns the failed items from various failure cases.
	*/
	_getFailureIds(response) {
		let failedIds = [];
		response?.errors?.forEach(item => {
			failedIds = failedIds.concat(item.ids);
		})
		return failedIds;
	}

	/**
	 * Sets statusName incase if the data is not loaded.
	 * @param {Array} failedRecords - List of entity models
	*/
	setStatusName(failedRecords) {
		failedRecords.forEach(record => {
			if (!record.statusName) {
				let choices = this.selectedModule !== ENTITY_TYPE.IT_TASK ? this.moduleFields.getFormField('status', this.selectedModule).choices : getStatusOptions(this.intl);
				let statusLabel = choices.find(choice => +choice.id === record.status);
				set(record, 'statusName', statusLabel?.value ? statusLabel.value : statusLabel?.name);
			}
		})
	}

	/**
	 * Sets the current entity to the first accessible module
	*/
	setCurrentEntity() {
		if (this.workloadService.selectedEntityTypes.length) {
			this.appliedEntity = this.workloadService.selectedEntityTypesHash.length ? [this.workloadService.selectedEntityTypesHash[0].value] : [];
			this.selectedView.queryHash = this.setWorkTypeToQueryHash(this.selectedView.queryHash, [...this.appliedEntity]);
			this.savedView = this.selectedView.queryHash;
		}
		else {
			this.showFilter = false;
		}
	}

	@task(function* () {
		let pickupEndpoint = PICK_UP_MAPPING[this.selectedModule];
		let pickupPayload = { ids: this.selectionList };
		if ([ENTITY_TYPE.IT_TASK, ENTITY_TYPE.PROJECT_TASK].includes(this.selectedModule)) {
			pickupPayload['owner_id'] = this.selectedModule === ENTITY_TYPE.IT_TASK ? this.currentUser.userId : PROJECT_TASK_ME_USER_ID;
		}
		yield this.fetch
			.request(pickupEndpoint, { method: 'PUT', body: pickupPayload }, PCR_MODULES.includes(this.selectedModule))
			.then(response => {
				if (PCR_MODULES.includes(this.selectedModule)) {
					response.json().then(itilResponse => this.successPickupAction({ response: itilResponse, agent: { displayName: this.currentUser.userName }, isPickupAction: true }));
				}
				else {
					this.successPickupAction({ response, agent: { displayName: this.currentUser.userName }, isPickupAction: true })
				}
			})
			.catch(errorResponse => this.handleErrorResponse(errorResponse));
	}).restartable() pickupEntity;

	@task(function* (searchName) {
		yield timeout(DEBOUNCE_TIMEOUT);
		let reporters = yield this.fetch.request(`${BULK_ASSIGN_ENDPOINTS.reporters_suggest}${searchName}`, { method: 'GET' }, false);
		return reporters.users.map(agent => { return { ...agent, displayName: agent.name } })
	}).restartable() searchReporters;


	@task(function* (group, agent, dropdown) {
		yield timeout(DEBOUNCE_TIMEOUT);
		let bulkAssignEndpoint = BULK_ASSIGN_ENDPOINTS[this.selectedModule];
		let bulkAssignmentPayload = constructBulkAssignmentPayload({ group, agent, module: this.selectedModule, ids: this.selectionList });
		yield this.fetch
			.request(bulkAssignEndpoint, { method: 'PUT', body: bulkAssignmentPayload }, PCR_MODULES.includes(this.selectedModule))
			.then(response => {
				if (PCR_MODULES.includes(this.selectedModule)) {
					response.json().then(itilResponse => this.successPickupAction({ response: itilResponse, group, agent }));
				}
				else {
					this.successPickupAction({ response, agent })
				}
			})
			.catch(errorResponse => this.handleErrorResponse(errorResponse));
		dropdown?.actions.close();
	}).restartable() bulkAssignLegacyModules;

	@action
	doSort(sortBy, sortOrder) {
		if (this.sortBy !== sortBy || this.sortOrder !== sortOrder) {
			this.sortBy = sortBy;
			this.sortOrder = sortOrder;
			this.workloadService.clearSliderList();
			this.workloadService.clearSliderItems();
			this.workloadService.clearSliderPaginatedData();
			this.selectionList = this.selectionList.clear();
			this.workloadService.updateSliderItemsList(this.currentEntityType);
			this.fetchAssignments.perform(this.page);
		}
	}

	@action
	setPageNav(page) {
		this.page = page;
		this.fetchAssignments.perform(this.page);
		this.selectionList.clear();
	}

	@action
	bulkSelectCheckCallback(isChecked, id) {
		if (isChecked) {
			this.selectionList.pushObject(id);
		}
		else {
			this.selectionList.removeObject(id);
		}
	}


	@action
	onAfterSave() {
		this.page = 1;
		this.workloadService.clearSliderList();
		this.workloadService.clearSliderItems();
		this.workloadService.clearSliderPaginatedData();
		this.selectionList.clear();
		this.workloadService.updateSliderItemsList(this.currentEntityType);
		this.onCancelEditAssignment(true);
		this.resetPagination();
		this.args.refreshMatrixData();
	}

	@action
	toggleSelectAll(e) {
		this.selectionList = this.selectionList.clear();
		if (e.target.checked) {
			let entities = this.fetchAssignments.last.value.map(entityData => entityData.id);
			this.selectionList.pushObjects(entities);
		}
	}

	@action
	onBulkActionSuccessCallback({ response }) {
		let failedIds = this._getFailureIds(response);
		if (!failedIds.length) this.onAfterSave();
	}

	@action
	failureCasesHandler(errorResponse, failedIds) {
		this.updateModal('bulkFailedItemsInfo', errorResponse.errors);
		let failedRecords = this._peekRecordsFromStore(failedIds);
		this.selectedModule !== ENTITY_TYPE.PROJECT_TASK && this.setStatusName(failedRecords);
		this.updateModal('bulkSelectedItems', failedRecords);
		this.bulkActionsFailedTicketsModal = true;
	}

	@action
	updateModal(type, payload) {
		type === 'bulkFailedItemsInfo' ? this.bulkFailedItemsInfo = payload : this.bulkSelectedItems = payload;
	}

	@action
	successPickupAction({ response, group, agent, isPickupAction }) {
		this.flashMessages.clearMessages();
		let agentGroup = agent.displayName;
		if (group && group.name) {
			agentGroup = `${group.name}/${agent.displayName}`;
		}
		if (this._getFailureIds(response).length) {
			let messages = this.workloadService.constructBulkAssignFailureMessages({
				response,
				selectedRows: this.selectedRows,
				failureHandler: this.failureCasesHandler,
				modules: this.currentModule
			});
			this.flashMessages.danger(null, { messages, sticky: true });
		}
		else {
			let key;
			if (isPickupAction) {
				key = this.selectedRows.length === 1
					? `fs.common.${this.selectedModule}_assigned_to_you`
					: `fs.common.${this.currentModule}_assigned_to_you`;
			}
			else {
				key = this.selectedRows.length === 1 ? `fs.common.${this.selectedModule}_assigned` : `fs.common.${this.currentModule}_assigned`;
			}
			this.flashMessages.success(
				this.intl.t(key, {
					length: this.selectedRows.length,
					ticketLength: this.selectedRows.length,
					agent_group: agentGroup,
				})
			);
		}
		this.onBulkActionSuccessCallback({ response });
	}

	@action
	handleErrorResponse(errorResponse) {
		let error = errorResponse?.errors?.[0];
		let messageKey = 'fs.errors.something_went_wrong';
		if (error && error.field && error.field in BULK_ASSIGN_ERROR_MAPPING) {
			messageKey = BULK_ASSIGN_ERROR_MAPPING[error.field];
		}
		this.flashMessages.danger(this.intl.t(messageKey));
	}

}
