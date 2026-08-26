import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { run } from '@ember/runloop';

import { jsonStringify, safeJsonParse } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import { DEFAULT_FIELDS, TASKABLE_TYPE, TASK_CUSTOM_FIELDS_MAP } from 'freshservice/constants/module-view';
import { FORM_CALLBACKS } from 'freshservice/constants/common/form-callbacks/list';
import { TASKABLE_CONFIGS, TASKS } from 'freshservice/constants/common/tasks';
import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import defineCustomModel from 'freshservice/utils/define-custom-model';
import entityCustomField from 'freshservice/models/fragments/entity-task/custom-field';
import { sortWorkspaces } from "freshservice/utils/workspace";
import { pluralize } from 'ember-inflector';

export default class TaskGlobalSearchFilterComponent extends Component {
	@service flashMessages;
	@service store;
	@service intl;
	@service currentAccount;
	@service currentUser;
	@service workspaces;
	@service fetch;

	@service('tasks') tasksService;
	@service('agents-groups') agentsGroupsService;
	@service('locations') locationsService;

	@tracked selectedView;
	@reads('agentsGroupsService.isRunning') isAgentsGroupsFetchPending;

	@tracked formSchema;
	@tracked filteredFields;
	@tracked triggerFormSchemaRefresh = false;
	@tracked taskTypeObj;
	currentWorkspaceId;
	currentParentWorkspaceId;

	taskType = translatePaths({ ...TASKABLE_TYPE }, this.intl);
	moduleConfig = MODULE_CONFIG;
	module = this.moduleConfig.module;
	modulePlural = this.moduleConfig.modulePlural;
	formCallback = FORM_CALLBACKS[this.modulePlural];
	defaultFields = translatePaths([...DEFAULT_FIELDS[this.module]], this.intl);
	globalWorkspace = translatePaths({ ...ALL_WORKSPACES_OPTION }, this.intl);
	cachedTaskableStatus = {};
	workspaceChoices = [];
	allParentTypeId = TASKABLE_TYPE.choices[0].id;
	isMultiWorkspaceMode =this.currentAccount.isMultiWorkspaceMode;
	@tracked loadedFormSchema = false;

	constructor() {
		super(...arguments);
		this.fetchSelectedView.perform();
		this.fetchTaskableModuleTypes();
		this.setWorkspaceIdsAndChoices();
	}

	@task(function* () {
		try {
			this.tasksService.isViewLoading = true;
			const view = yield this.store.findRecord(MODULE_CONFIG.moduleViewModel, MODULE_CONFIG.defaultView, { reload: true });
			
			if (view) {
				// Determine queryHash: use appliedQueryHash if provided, otherwise use default (only taskable_type)
				const appliedQueryHash = this.args.appliedQueryHash;
				const queryHash = appliedQueryHash?.length > 0
					? appliedQueryHash
					: this.getDefaultQueryHash(view.queryHash);
				
				// Update view state with determined queryHash
				this.updateViewState(view, queryHash);
				
				this.fetchAllTaskableFields.perform();
			}
			
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		} finally {
			this.tasksService.isViewLoading = false;
		}
	})
	fetchSelectedView;


	/**
	 * Get accessible TPCR module names, excluding "all parent type"
	 * Used to avoid fetching inaccessible modules task fields API (e.g., /problem_task_fields)
	 */
	get accessibleModules() {
		return this.taskType.choices.filter(choice => choice.id != this.allParentTypeId).map(choice =>  TASKABLE_CONFIGS[choice.id].name)
	}

	/**
	 * Prefetch TPCR task fields in background to avoid showing loader on pagination
	 * Skips current module to avoid duplicate API call in getFormSchema
	 */
	@task(function*() {
		if (this.taskTypeObj) {
			const currentModuleName = TASKABLE_CONFIGS[this.taskTypeObj.value]?.name;
			const promises = this.moduleConfig.taskableFields
				.filter(moduleName => moduleName !== currentModuleName && this.accessibleModules.includes(moduleName))
				.map(moduleName => this.defineTaskCustomModel(moduleName));
			
			yield Promise.all(promises);
		}
	}) fetchAllTaskableFields;


	get selectedViewQueryHash() {
		return this.selectedView?.queryHash || [];
	}

	get shouldShowFormContent() {
		return !this.tasksService.isViewLoading && this.selectedView && !this.isAgentsGroupsFetchPending;
	}

	get statusChoices() {
		const currentModule = TASKABLE_CONFIGS[this.taskTypeObj?.value]?.name;
		return this.moduleConfig.moduleSpecificTaskStatusChoice[currentModule];
	}

	defineTaskCustomModel(moduleName) {
		const fields = this.store.peekAll(`${moduleName}-task-field`);
		
		if (fields.length) {
			this.moduleConfig.moduleSpecificTaskStatusChoice[moduleName] = fields.findBy('name', 'status')?.choices;
			return Promise.resolve();
		}
		
		return new Promise((resolve) => {
			defineCustomModel({
				fieldsModelName: `${moduleName}-task-field`,
				customModel: entityCustomField,
				callBack: (params, fetchedFields) => {
					this.moduleConfig.moduleSpecificTaskStatusChoice[params] = fetchedFields.findBy('name', 'status')?.choices;
					resolve();
				},
				params: moduleName,
				queryParams: { include_deleted_choices: true }
			}, this.store);
		});
	}



	get taskTypeData() {
		return { taskable_type: this.taskTypeObj?.value };
	}

	get isTaskTypeTPCR() {
		return this.taskTypeObj.value in TASKABLE_CONFIGS;
	}


	getFieldFromTaskFields(taskFields, condition, method = 'find') {
		return taskFields[method](taskField => (taskField.condition === condition || taskField.name === condition));
	}

	/**
	 * Get default queryHash (only taskable_type filter)
	 * @param {Array} queryHash - The queryHash to filter
	 * @returns {Array} Filtered queryHash containing only taskable_type
	 */
	getDefaultQueryHash(queryHash = []) {
		return (queryHash || []).filter(query => query.condition === 'taskable_type');
	}

	/**
	 * Update view state with queryHash
	 * @param {Object} view - The view model
	 * @param {Array} queryHash - The queryHash to apply
	 */
	updateViewState(view, queryHash) {
		set(view, 'queryHash', queryHash);
		this.selectedView = view;
		this.taskTypeObj = this.getFieldFromTaskFields(queryHash, 'taskable_type');
		this.currentWorkspaceId = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'workspace_id')?.value[0];
		this.currentParentWorkspaceId = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'parent_workspace_id')?.value[0];
	}

	async fetchCustomFields(taskTypeName) {
		const fields =  this.store.peekAll(`${taskTypeName}-task-field`);
		const isAccessibleModule = this.accessibleModules.includes(taskTypeName);
		if(!fields.length && isAccessibleModule) {
			await this.defineTaskCustomModel(taskTypeName);
			return this.store.peekAll(`${taskTypeName}-task-field`);
		} else if(isAccessibleModule){
			this.moduleConfig.moduleSpecificTaskStatusChoice[taskTypeName] = fields.findBy('name', 'status').choices
		}
		return fields;
	}

	async fetchTaskableStatus(taskTypeName) {
		if (!this.cachedTaskableStatus[taskTypeName]) {
			this.cachedTaskableStatus[taskTypeName] = await this.fetch.request(`${pluralize(taskTypeName)}/fetch_drop_down_values?assign=status`);
		}
		return this.cachedTaskableStatus[taskTypeName];
	}

	getSchemaFromFieldsBuilder(formFields, taskTypeName) {
		const callbackConfig = {
			module: this.modulePlural,
			isTPCRTaskType: this.isTaskTypeTPCR,
			isProjectTask: false,
			type: taskTypeName,
			isMultiWorkspaceMode: this.isMultiWorkspaceMode
		};
		
		const schema = fieldsBuilder(
			formFields,
			this.intl,
			this.currentAccount,
			this.currentUser,
			this.agentsGroupsService,
			this.locationsService,
			this.formCallback.bind(null, callbackConfig)
		);
		
		return translatePaths(schema, this.intl);
	}

	@(task(function* () {
		// Deep clone required to avoid showing custom fields when switching from TPCR to all parent type
		const formFields = safeJsonParse(jsonStringify(this.defaultFields));
		const taskTypeName = TASKABLE_CONFIGS[this.taskTypeObj.value]?.name;
		
		this.handleWorkspaceField();

		if (this.isTaskTypeTPCR) {
			const parentStatusField = this.getFieldFromTaskFields(formFields, 'parent_status_id');
			const [fields, parentStatusChoices] = yield Promise.all([
				this.fetchCustomFields(taskTypeName),
				this.fetchTaskableStatus(taskTypeName)
			]);
			
			const staticStatusField = formFields.find(field => field.name === 'status');
			const dynamicStatusField = fields.findBy('name', 'status');
			
			if (staticStatusField && dynamicStatusField) {
				staticStatusField.choices = dynamicStatusField.choices;
			}
			
			if (parentStatusField) {
				parentStatusField.choices = parentStatusChoices;
			}

			// Filter and add custom task type fields
			const customFields = fields.filter(field => !field.default && field.type in TASK_CUSTOM_FIELDS_MAP);
			formFields.push(...customFields.toArray());
		}

		this.filteredFields = A(formFields);
		this.formSchema = this.getSchemaFromFieldsBuilder(formFields, taskTypeName);
		this.loadedFormSchema = true;
		this.triggerFormSchemaRefresh = !this.triggerFormSchemaRefresh;
	}).restartable())
	getFormSchema;

	/**
	 * Filters available taskable type choices based on user permissions and feature access.
	 * Removes project tasks and ITIL module types (Problem, Change, Release) if user lacks access.
	 */
	fetchTaskableModuleTypes() {
		// ITIL module task type IDs: Change (6), Problem (7), Release (8)
		const PCR_PARENT_TYPE = ['6', '7', '8'];
		// Project task type ID - always excluded from filter options
		const PROJECT_TASK_TYPE = '101';
		
		this.taskType.choices = this.taskType.choices.filter((moduleType) => {
			// Always exclude project tasks from filter options
			if (moduleType.id === PROJECT_TASK_TYPE) {
				return false;
			}
			
			// Filter out PCR parent types if user doesn't have ITIL modules access or is business agent
			const isPCRParentType = PCR_PARENT_TYPE.includes(moduleType.id);
			const hasITILAccess = this.currentAccount.hasFeature('itil_modules') && !this.currentUser.isBusinessAgent;
			
			return !(isPCRParentType && !hasITILAccess);
		});
	}

	setWorkspaceIdsAndChoices() {
		if (!this.isMultiWorkspaceMode) return;
		
		const workspaceOrderedIds = this.currentAccount.workspaceOrderedIds;
		
		this.workspaceChoices = this.workspaces.activeWorkspaces.map((workspace) => {
			return {
				id: +workspace.id,
				name: workspace.name,
				workspace_logo: workspace.workspaceLogo || workspace.workspace_logo,
				preferences: workspace.preferences
			};
		});

		sortWorkspaces(this.workspaceChoices, workspaceOrderedIds);

		// Move global workspace to first position and rename it
		const globalWorkspace = this.workspaceChoices.find(ws => ws.id === GLOBAL_WORKSPACE_DISPLAY_ID);
		if (globalWorkspace) {
			globalWorkspace.name = this.globalWorkspace.name;
			globalWorkspace.workspace_logo = this.globalWorkspace.workspaceLogo;
		}

		// Update workspace field choices
		const workspaceField = this.getFieldFromTaskFields(this.defaultFields, 'workspace_id');
		const parentWorkspaceField = this.getFieldFromTaskFields(this.defaultFields, 'parent_workspace_id');
		
		set(workspaceField, 'choices', this.workspaceChoices);
		set(parentWorkspaceField, 'choices', this.workspaceChoices);
	}

	handleWorkspaceField() {
		if (!this.isMultiWorkspaceMode) return;
		
		this.agentsGroupsService.selectedWorkspaceId = 
			+this.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID ? null : +this.currentWorkspaceId;

		if (this.isTaskTypeTPCR) {
			this.agentsGroupsService.selectedParentWorkspaceId = 
				+this.currentParentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID ? null : +this.currentParentWorkspaceId;
		}
	}


	@action
	onFieldChange(model, property, value) {
		const isWorkspaceField = property === 'workspace_id' || property === 'parent_workspace_id';
		
		if (!this.isMultiWorkspaceMode || !isWorkspaceField) return;
		
		set(model, property, [value]);
		
		if (property === 'workspace_id') {
			this.currentWorkspaceId = value;
		} else if (property === 'parent_workspace_id') {
			this.currentParentWorkspaceId = value;
		}
		
		this.getFormSchema.perform();
	}

	@action
	async onTaskableUpdate(parentTypeModel) {
		set(this.taskTypeObj, 'value', [parentTypeModel.taskable_type]);

		// Reset workspace fields to "All Workspace" on task type change
		if (this.isMultiWorkspaceMode) {
			this.currentWorkspaceId = this.currentParentWorkspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;
			const workspaceField = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'workspace_id');
			const parentWorkspaceField = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'parent_workspace_id');
			
			if (workspaceField) workspaceField.value = [String(this.currentWorkspaceId)];
			if (parentWorkspaceField) parentWorkspaceField.value = [String(this.currentWorkspaceId)];
		}

		// Filter status choices to prevent label mismatches between TPCR status choice IDs
		const statusField = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'status');
		if (statusField) {
			const isAllParentType = this.allParentTypeId === parentTypeModel.taskable_type;
			const statusChoices = isAllParentType ? TASKS.TASK_STATUS : TASKS.TPCR_TASK_STATUS;
			statusField.value = statusField.value.filter(choice => Object.values(statusChoices).includes(+choice));
		}

		this.loadedFormSchema = false;
		await this.getFormSchema.perform();
		run.next(() => {
			this.handleApplyFilterBtnDisabled(false);
		});
	}

	@task(function* () {
		// Wrapper to avoid loading status cell component when changing taskable type
		this.loadedFormSchema = false;
		yield this.getFormSchema.perform();
		run.next(() => {
			this.handleApplyFilterBtnDisabled(false);
		});
	}) loadFormSchema;

	/**
	 * Handle reset when discard button is clicked in view-query-form
	 * This is called via discardCallback prop
	 * Note: We don't clear appliedQueryHash here - it should only be cleared when "Apply Filters" is clicked
	 * This allows users to close the modal without applying, and the original filters will be preserved
	 */
	@action
	onDiscardFilters() {
		this.selectedView.rollbackAttributes();
		// Get default queryHash (only taskable_type) from current view and update state
		const defaultQueryHash = this.getDefaultQueryHash(this.selectedView.queryHash);
		this.updateViewState(this.selectedView, defaultQueryHash);
		this.loadFormSchema.perform();
		this.handleApplyFilterBtnDisabled(false);
	}

	handleApplyFilterBtnDisabled(disabled) {
		const applyFilterBtn = document.querySelector('.module-view-query-form-submit');
		if (applyFilterBtn) {
			applyFilterBtn.classList.toggle('disabled', disabled);
		}
	}

	@action
	viewQueryFormCallback(queryHash) {
		// Ensure taskable_type is included in queryHash
		const taskTypeIndex = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'taskable_type', 'findIndex');
		if (taskTypeIndex === -1) {
			queryHash = [{ ...this.taskTypeObj }, ...queryHash];
		}

		// Check if only default filters (taskable_type) are applied
		const hasOnlyDefaultFilters = queryHash.length === 1 && 
			(queryHash[0]?.condition === 'taskable_type' && queryHash[0]?.value[0] == this.allParentTypeId);

		// Store applied filters for prefilling on next open
		// If only default filters, clear appliedQueryHash (null), otherwise store the queryHash
		if (this.args.setAppliedQueryHash) {
			this.args.setAppliedQueryHash({
				queryHash: hasOnlyDefaultFilters ? null : queryHash,
				filteredFields: this.filteredFields
			});
		}
		
		this.args.closeModal();
	}
}
