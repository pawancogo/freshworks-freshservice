import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { isPresent, isEmpty } from "@ember/utils";
import { A } from '@ember/array';
import { htmlSafe } from '@ember/template';
import { action, set, computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { run } from '@ember/runloop';
import { pluralize } from 'ember-inflector';

import { tableHeadersBuilder } from 'freshservice/utils/ember-table-utils';
import { jsonStringify, safeJsonParse, hookDynamicBannerBasedCalc } from 'freshservice/utils/common';
import FieldUtils from 'freshservice/utils/field-utils';
import translatePaths from 'freshservice/utils/translate-path-value';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import AllyUtils from 'freshservice/utils/ally-utils';
import { getCustomDateFields, getProcessedWorkspaceId, isWorkspaceMultiSelect, withWorkspaceId } from 'freshservice/utils/module-view';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';
import { InvalidError, errorsHashToArray } from '@ember-data/adapter/error';

import { DEFAULT_FIELDS, TASKABLE_TYPE, STATUS_CHOICES, TASK_CUSTOM_FIELDS_MAP, EDITABLE_TASK_CUSTOM_FIELDS_MAP, TASK_PARENT_PROPERTIES, FILTER_VIEW_TYPE } from 'freshservice/constants/module-view';
import { FORM_CALLBACKS } from 'freshservice/constants/common/form-callbacks/list';
import { TASKABLE_CONFIGS, TASK_ACTIONS, RESTORE_TIMEOUT, DELETE_DEBOUNCE, TASKS } from 'freshservice/constants/common/tasks';
import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';
import TABLE_CONFIG from 'freshservice/constants/tasks/table-config';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import defineCustomModel from 'freshservice/utils/define-custom-model';
import entityCustomField from 'freshservice/models/fragments/entity-task/custom-field';
import { sortWorkspaces, getWorkspaceIdsFromSelectedView } from "freshservice/utils/workspace";
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { deepCloneNestedObject } from 'freshservice/utils/common';

export default class ModuleTasksListComponent extends Component {
	@service flashMessages;
	@service store;
	@service intl;
	@service currentAccount;
	@service currentUser;
	@service workspaces;
	@service moment;
	@service fetch;
	@service router;

	@service('tasks') tasksService;
	@service('agents-groups') agentsGroupsService;
	@service('locations') locationsService;

	@reads('args.modelView') selectedView;
	@reads('agentsGroupsService.isRunning') isAgentsGroupsFetchPending;

	@tracked count = 0;
	@tracked model = null;
	@tracked headers = [];
	@tracked highlightedRow;
	@tracked hasNext = false;
	@tracked showSidebar = this.tasksService.viewQueryFormPref ?? true;
	@tracked formSchema;
	@tracked filteredFields = [];
	@tracked triggerFormSchemaRefresh = false;
	@tracked filtersListLoaded = false;
	@tracked taskTypeObj = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'taskable_type');
	@tracked bulkActionFailedTasksModal = false;
	@tracked bulkFailedItems;
	@tracked bulkSelectedItems;
	@tracked bulkActionsModal = false;

	@tracked canPerformBulkActions;
	@tracked currentWorkspaceId;
	@tracked currentParentWorkspaceId;
	@tracked loadedFormSchema = false;
	@tracked openTaskDetailsModal;
	@tracked modalTask;
	@tracked modalTaskIndex;
	@tracked moduleName;
	@tracked modalAction;
	@tracked parentModel;
	@tracked deletedTask = {};
	@tracked formFields = [];
	@tracked bulkActionFields = [];
	@tracked hidePagination;
	@tracked bulkActionType;

	taskType = translatePaths({ ...TASKABLE_TYPE }, this.intl);
	moduleConfig = { ...MODULE_CONFIG };
	module = this.moduleConfig.module;
	moduleCustomFields = EDITABLE_TASK_CUSTOM_FIELDS_MAP;
	perPage = TABLE_CONFIG.PER_PAGE;
	modulePlural = this.moduleConfig.modulePlural;
	bulkActionConfig = this.moduleConfig.bulkActions;
	agentKey = this.moduleConfig.agentKey;
	formCallback = FORM_CALLBACKS[this.modulePlural];
	defaultFields = translatePaths(deepCloneNestedObject(DEFAULT_FIELDS[this.module]), this.intl);
	isWorkspaceMultiSelectEnabled = isWorkspaceMultiSelect(this.currentAccount, this.module);
	saveSkippedViews = [];
	cachedTaskableStatus = {};
	workspaceChoices = [];
	PROJECT_TASK_TYPE = '101';
	ALL_PARENT_TYPE = '0';
	projectStatusChoices = { 'project':  STATUS_CHOICES };

	@extendForMSP(EXTENSION_TYPE.PARENT)
	includePrivilegedWorkspacesForAgents = false;

	constructor() {
		super(...arguments);
		if(!this.canShowParentWorkspace) {
			/**
			 * In MSP mode, we are removing the Parent Workspace Id from the task because we dont have
			 * a scenario where we will be having different workspace id and parent workspace id. So we
			 * are removing it in MSP mode
			 * */
			this.defaultFields = this.defaultFields.filter(field => field.name !== 'parent_workspace_id');
		}
		this.currentWorkspaceId = this.getCurrentWorkspaceId({forParent: false});
		this.currentParentWorkspaceId = this.getCurrentWorkspaceId({forParent: true});
		this.fetchTaskableModuleTypes();
		this.setWorkspaceIdsAndChoices();
		this.moduleConfig.moduleSpecificTaskStatusChoice = this.projectStatusChoices;
		this.fetchTaskAndFields.perform();
	}

	get urlQueryParams() {
		return this.router.currentRoute?.queryParams;
	}

	get isTasksGlobalSearchEnabled() {
		return this.currentAccount.hasTempFeature('itsm_task_search');
	}

	get formFieldsHash() {
        return this.filteredFields.reduce((result, field) => {
            result[field.name] = field;
            return result
        }, {});
    }

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get taskHint() {
		return this.taskType.hint;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get canShowParentWorkspace() {
		return true;
	}

	get workspaceIdsInFilter() {
		if(this.isMultiWorkspaceMode && this.isWorkspaceMultiSelectEnabled) {
			return getWorkspaceIdsFromSelectedView(this.selectedView, FILTER_VIEW_TYPE.BASIC_FILTER);
		}
		return this.currentWorkspaceId && !Array.isArray(this.currentWorkspaceId) ? [this.currentWorkspaceId] : this.currentWorkspaceId;
	}

	/**
	 * avoid fetching unaccessible modules task fields api(eg. /problem_task_fields)
	 * filter - to avoid checking "all parent type" and "project task"
	 * map - returning accessible tpcr module name
	 */
	get accessibleModules() {
		return this.taskType.choices.filter(choice => choice.id != this.ALL_PARENT_TYPE && choice.id != this.PROJECT_TASK_TYPE).map(choice =>  TASKABLE_CONFIGS[choice.id].name)
	}

	@task(function*() {
		const { parent_id: parentId, task_id: taskId, task_type: taskType } = this.urlQueryParams || {};

		//we have to open task modal based on query params
		if(this.isTasksGlobalSearchEnabled && parentId && taskId && taskType) {
			yield this.initTask.perform();
			//fetching all taskable fields
			yield this.fetchAllTaskableFields.perform();

			this.hidePagination = true;
			//open task modal
			this.openTaskModal({
				id: taskId,
				taskableDisplayId: parentId,
				taskType: taskType
			});
		} else {
			this.initTask.perform();
			this.fetchAllTaskableFields.perform();
		}
	}) fetchTaskAndFields;

	//calling tpcr task-fields, in order to show task detail hassle free and to avoid showing loader on pagination to render task fields
	//it's not blocking the page rendering but background it fetches
	@task(function*() {
		if(this.taskTypeObj) {
			let promiseAllTaskCustomModel = [];
			for(let moduleName of this.moduleConfig.taskableFields) {
				if((this.isTasksGlobalSearchEnabled || TASKABLE_CONFIGS[this.taskTypeObj.value]?.name != moduleName) && this.accessibleModules.includes(moduleName)) {
					promiseAllTaskCustomModel.push(this.defineTaskCustomModel(moduleName));
				}
			}
			yield Promise.all(promiseAllTaskCustomModel);
		}
	}) fetchAllTaskableFields;

	@computed('fetchAllTaskableFields.lastPerformed.isFinished', 'loadFormSchema.lastPerformed.isFinished')
	get isComponentDataLoading() {
		//it is used to stop loading of status cell when all TPCR, project task(added as statically) fields are loaded
		return !(this.fetchAllTaskableFields.lastPerformed.isFinished && this.loadFormSchema.lastPerformed?.isFinished);
	}

	get selectedViewQueryHash() {
		return this.selectedView?.queryHash || [];
	}

	@computed('taskTypeObj.value')
	get statusChoices() {
		let currentModule = TASKABLE_CONFIGS[this.taskTypeObj.value]?.name;
		return this.moduleConfig.moduleSpecificTaskStatusChoice[currentModule];
	}

	defineTaskCustomModel(moduleName) {
		return new Promise((resolve) => {
			let fields = this.store.peekAll(`${moduleName}-task-field`);
			if(fields.length) {
				this.moduleConfig.moduleSpecificTaskStatusChoice[moduleName] = fields.findBy('name', 'status').choices
				resolve();
			} else {
				//need to create separte fragment for each custom task-fields, but due to time constraint, need to do cleanup
				defineCustomModel({
					fieldsModelName: `${moduleName}-task-field`,
					customModel: entityCustomField,
					callBack: (params, fields) => {
						this.moduleConfig.moduleSpecificTaskStatusChoice[params] = fields.findBy('name', 'status').choices;
						resolve();
					},
					params: moduleName,
					queryParams: { include_deleted_choices : true }
				}, this.store)
			}
		})
    }

	// Initial loading check
	get isInitDataLoading() {
		return this.initTask.isRunning;
	}

	// Loader check for every change in data
	get isDataLoading() {
		return this.fetchModelContent.isRunning || this.fetchHeaders.isRunning;
	}

	get filteredFieldsLoading() {
		return this.getFormSchema.isRunning;
	}

	@action
	showBulkActionModal() {
		this.bulkActionsModal = true;
		let statusField = this.getFieldFromTaskFields(this.filteredFields, 'status');
		statusField.choices = statusField.choices.filter(choice => choice.choice_options.deleted === 'false')
		this.bulkActionFields =  this.filteredFields.filter((f) => !TASK_PARENT_PROPERTIES.includes(f.name));
	}

	@action
	updateFromModalCallback(...params) {
		//	Callback used in BulkActions form to update `bulkFailedItemsInfo`, `bulkSelectedItems` in this component scope
		set(this, params[0], params[1]);
	}

	@computed('headers', 'initTask.isRunning', 'canPerformBulkActions')
	get columns() {
		if (isEmpty(this.headers)) {
			return {};
		}

		let filteredHeaders = this.headers.filter(h => h.name !== "display_id"); // since display_id gets combined with title column

		let headers = tableHeadersBuilder({
			headers: filteredHeaders,
			tableConfig: TABLE_CONFIG,
			checkboxColumn: this.canPerformBulkActions && { ...TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN },
			fixedColsDragHandleColumn: TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
			service: this.tasksService
		});

		headers.forEach(header => {
			const sortableColumns = this.canPerformBulkActions ? TABLE_CONFIG.SORTABLE_COLUMNS : TABLE_CONFIG.SORTABLE_COLUMNS_PROJECTS;
			if (sortableColumns.includes(header.name)) {
				header.isSortable = true;
				header.sortKey = header.name;
			}
		});

		return headers;
	}

	get meta() {
		return this.count > 0 ? { count: this.count } : {};
	}

	get modulePluralTranslated() {
		return this.intl.t(`fs.modules.${this.modulePlural}`);
	}

	get enableDragDropFreezeColumns() {
		return !TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN.hidden;
	}

	get showTableDefaultState() {
		return !this.isInitDataLoading && !this.isDataLoading && isEmpty(this.model);
	}

	get page() {
		return +this.pageParams?.page || 1;
	}

	get pageParams() {
		return this.tasksService?.pageParamsPref || {};
	}

	get sortBy() {
		return this.pageParams.order_by || this.selectedView?.orderBy;
	}

	get dir() {
		return this.pageParams.order_type || this.selectedView?.orderType;
	}

	get queryHashForFilterIndex() {
		if (isEmpty(this.tasksService.viewQueryHash)) return null;
		return jsonStringify(this.tasksService.viewQueryHash);
	}

	get queryParams() {
		let params = {
			page: this.page,
			order_by: this.sortBy,
			order_type: this.dir,
			query_hash: this.queryHashForFilterIndex,
			[this.moduleConfig.apiViewIdKey]: this.selectedView?.id || this.moduleConfig.defaultView
		};
		return params;
	}

	get commonQueryParams() {
		return {
			adapterOptions: { fromTaskDashboard: true },
			query_hash: FieldUtils.processQueryHashForAPI(this.queryHashForFilterIndex, this.moment, getCustomDateFields(this.filteredFields), true, this.module)
		};
	}

	get allWorkspace() {
		translatePaths(ALL_WORKSPACES_OPTION, this.intl);
		return ALL_WORKSPACES_OPTION;
	}

	get canAgentFilterByWorkspace() {
		return (this.agentsGroupsService.selectedWorkspaceId?.length > 0 || this.agentsGroupsService.selectedParentWorkspaceId?.length > 0);
	}

	//to show selected task parent type field choices
	@computed('taskTypeObj.value')
	get taskTypeData() {
		return { 'taskable_type': this.taskTypeObj.value }
	}

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get isTaskTypeTPCR() {
		return this.taskTypeObj.value in TASKABLE_CONFIGS && !this.isProjectTask;
	}

	get isProjectTask() {
		return this.taskTypeObj.value[0] === this.PROJECT_TASK_TYPE;
	}

	get failedItemsModalTitle() {
		return this.intl.t(	`fs.tasks.bulk_actions.error_messages.${this.bulkActionType === "delete"
        ? "tasks_bulk_delete_header"
        : "generic_error"}`);
	}
	@action
	rowClickCallback(task, event) {
		this.hidePagination = false;
		//	Allow click only on title column click
		if (event.target.classList.contains('title-wrapper')) {
			this.openTaskModal(task);
		}
	}

	@action
    deleteTask() {
        const task = this.deletedTask.task;
        let taskId = task.id;
        const taskHumanDisplayId = task.humanDisplayId;
		//	TODO: need to check if memberAction can be used here
        let url = `${pluralize(this.moduleName)}/${this.parentModel.id}/tasks/${taskId}`;
        this.fetch.request(url, {
            method: 'DELETE'
        }).then(async () => {
            task.deleted = true;
			//	TODO: need to check if this is required
            await timeout(DELETE_DEBOUNCE);
            this.flashMessages.success(this.intl.t('fs.common.modules.tasks.task_delete_success_msg',{displayID: taskHumanDisplayId}));
            this.deletedTask = {};
			this.fetchModelContent.perform();
        }).catch((errorResponse) => {
            const error = errorResponse?.errors ? new InvalidError(errorsHashToArray(errorResponse.errors)) : errorResponse;
            handleFormSubmitFailure(this.flashMessages, this.intl, error, this.formFieldsHash);
        });
    }

	@action
	updateModalTaskIndex(index) {
		this.modalTaskIndex = this.modalTaskIndex + index;

		let task = this.model[this.modalTaskIndex];
		this.parentModel = { id: task.taskableDisplayId };
		this.moduleName = MODULE_CONFIG.taskableType[task.taskableType];
	}

	openTaskModal(task) {
		this.modalTask = task;
		this.modalTaskIndex = this.model.indexOf(task);
		this.moduleName = MODULE_CONFIG.taskableType[task.taskableType] || task.taskType;
		this.parentModel = { id: task.taskableDisplayId };
		this.modalAction = TASK_ACTIONS.SHOW;
		this.openTaskDetailsModal = true;
	}

	@action
    onTaskModalClosed() {
        this.openTaskDetailsModal = false;
        this.modalTask = null;
    }

	getFieldFromTaskFields(taskFields, condition, method = 'find') {
		return taskFields[method](taskField => (taskField.condition === condition || taskField.name === condition));
	}

	getCurrentWorkspaceId({forParent = false}, workspaceIds) {
		const currentWorkspace = this.getFieldFromTaskFields(this.selectedViewQueryHash, forParent ? 'parent_workspace_id' : 'workspace_id');
		if(workspaceIds?.length >= 0) {
			return workspaceIds.length === 1 ? workspaceIds[0] : GLOBAL_WORKSPACE_DISPLAY_ID;
		}
		else if(currentWorkspace?.value) {
			return getProcessedWorkspaceId(currentWorkspace.value, this.currentAccount, MODULE_CONFIG.module);
		}
	}

	async fetchCustomFields(taskTypeName) {
		let fields =  this.store.peekAll(`${taskTypeName}-task-field`);
		if(!fields.length && this.accessibleModules.includes(taskTypeName)) {
			await this.defineTaskCustomModel(taskTypeName);
			return this.store.peekAll(`${taskTypeName}-task-field`);
		} else if(this.accessibleModules.includes(taskTypeName)){
			this.moduleConfig.moduleSpecificTaskStatusChoice[taskTypeName] = fields.findBy('name', 'status').choices
		}
		return fields;
	}

	async fetchTaskableStatus(taskTypeName) {
		//to do single api to fetch all the taskable status
		if(!this.cachedTaskableStatus[taskTypeName]) {
			this.cachedTaskableStatus[taskTypeName] = await this.fetch.request(`${pluralize(taskTypeName)}/fetch_drop_down_values?assign=status`);
		}
		return this.cachedTaskableStatus[taskTypeName];
	}

	getSchemaFromFieldsBuilder(formFields, isProjectTask, taskTypeName) {
		let schema = fieldsBuilder(
			formFields,
			this.intl,
			this.currentAccount,
			this.currentUser,
			this.agentsGroupsService,
			this.locationsService,
			this.formCallback.bind(null, {
				module: this.module,
				isTPCRTaskType: this.isTaskTypeTPCR,
				isProjectTask: isProjectTask,
				type: taskTypeName,
				isMultiWorkspaceMode: this.isMultiWorkspaceMode,
				shouldIncludeAgentsByPrivilegedWorkspaces: this.canAgentFilterByWorkspace
			})
		);
		return translatePaths(schema, this.intl);
	}

	@(task(function* (changedWorkspace) {
		//deep clone is required when we change the task type from tpcr to all parent type to avoid showing custom fields
		let formFields = safeJsonParse(jsonStringify(this.defaultFields));
		let taskTypeName = TASKABLE_CONFIGS[this.taskTypeObj.value]?.name;
		this.handleWorkspaceField(changedWorkspace); //fetch agents and groups based on workspace id in esm

		if (this.isTaskTypeTPCR) {
			let parentStatusField = this.getFieldFromTaskFields(formFields, 'parent_status_id');

			let [fields, parentStatusChoices] = yield Promise.all([
				this.fetchCustomFields(taskTypeName),
				this.fetchTaskableStatus(taskTypeName)
			]);
			let staticStatusField = formFields.find(field => field.name === 'status');
			let dynamicStatusField = fields.findBy('name', 'status');
			staticStatusField.choices = dynamicStatusField.choices;

			parentStatusField.choices = parentStatusChoices;

			//filtering tasktype custom field
			fields = fields.filter(field => !field.default && field.type in TASK_CUSTOM_FIELDS_MAP)
			formFields.push(...fields.toArray());
		}

		this.filteredFields = A(formFields);
		this.formSchema = this.getSchemaFromFieldsBuilder(formFields, this.isProjectTask, taskTypeName);

		this.loadedFormSchema = true;
		this.triggerFormSchemaRefresh = !this.triggerFormSchemaRefresh;
	}).restartable())
	getFormSchema;

	// to load only accessible taskable type
	fetchTaskableModuleTypes() {
		let PCR_PARENT_TYPE = ['6', '7', '8'];
		this.taskType.choices = this.taskType.choices.filter((moduleType) => {
			return !((PCR_PARENT_TYPE.includes(moduleType.id) && (!this.currentAccount.hasFeature('itil_modules') || this.currentUser.isBusinessAgent))
							|| (moduleType.id === this.PROJECT_TASK_TYPE && !this.currentAccount.hasFeature('fr_project')));
		});
	}

	// To sort and rename workspace choices
	setWorkspaceIdsAndChoices() {
		if(this.isMultiWorkspaceMode) {
			let choiceIndex = -1;
			let workspaceOrderedIds = this.currentAccount.workspaceOrderedIds;
			this.workspaceChoices = this.workspaces.activeWorkspaces.map((workspace, index) => {
				if (workspace.id == GLOBAL_WORKSPACE_DISPLAY_ID) {
					choiceIndex = index;
				}
				return {
					'id': +workspace.id,
					'name': workspace.name,
					'workspace_logo': workspace.workspaceLogo ||  workspace.workspace_logo,
					'preferences': workspace.preferences
				}
			});

			// move global workspace choice to first position
			this.workspaceChoices[choiceIndex].name = this.allWorkspace.name; // rename global workspace
			this.workspaceChoices[choiceIndex].workspace_logo = this.allWorkspace.workspaceLogo;
			[this.workspaceChoices[choiceIndex], this.workspaceChoices[0]] = [this.workspaceChoices[0], this.workspaceChoices[choiceIndex]];

			if(isWorkspaceMultiSelect(this.currentAccount, MODULE_CONFIG.module)) {
				//Removing All workspaces option in worksapce multiselect as we dont need to list the All workspaces in the options
				this.workspaceChoices = this.workspaceChoices.filter(workspace => workspace.id !== GLOBAL_WORKSPACE_DISPLAY_ID);
				workspaceOrderedIds = workspaceOrderedIds?.filter(id => id !== GLOBAL_WORKSPACE_DISPLAY_ID)
			}

      sortWorkspaces(this.workspaceChoices, workspaceOrderedIds);

			let workspaceField = this.getFieldFromTaskFields(this.defaultFields, 'workspace_id');
			set(workspaceField, 'choices', this.workspaceChoices);

			if(this.canShowParentWorkspace) {
				let parentWorkspaceField = this.getFieldFromTaskFields(this.defaultFields, 'parent_workspace_id');
				set(parentWorkspaceField, 'choices', this.workspaceChoices);
			}
		}
	}

	/**
	 * Updates the selected workspace id for the agents groups service
	 * @returns {void}
	 */
	handleSelectedWorkspaceUpdate(workspaceIds, key) {
		if(Array.isArray(workspaceIds)) { // all workspaces is selected
			if(workspaceIds.length === 0) { // if no workspace is selected, set the current user's workspace ids Specific to MSP
				this.agentsGroupsService[key] = this.includePrivilegedWorkspacesForAgents ? this.currentUser.workspaceIds : null;
			} else {
				this.agentsGroupsService[key] = workspaceIds.map(withWorkspaceId(id => +id));
			}
		}
	}

	handleWorkspaceField(changedWorkspace = {}) {
		if (this.isMultiWorkspaceMode) {
			if(changedWorkspace.workspace_id || changedWorkspace.parent_workspace_id) {
				const key = changedWorkspace.workspace_id ? 'workspace_id' : 'parent_workspace_id';
				this.handleSelectedWorkspaceUpdate(changedWorkspace[key], key === 'workspace_id' ? 'selectedWorkspaceId' : 'selectedParentWorkspaceId');
			}
			else {
				const workspaceIds = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'workspace_id')?.value?.map(withWorkspaceId(id => +id));
				if(workspaceIds?.length > 0) {
					this.agentsGroupsService.selectedWorkspaceId = workspaceIds[0] === GLOBAL_WORKSPACE_DISPLAY_ID ? (this.includePrivilegedWorkspacesForAgents ? this.currentUser.workspaceIds : null) : workspaceIds;
				}
				if(this.isTaskTypeTPCR) {
					const parentWorkspaceIds = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'parent_workspace_id')?.value?.map(withWorkspaceId(id => +id));
					if(parentWorkspaceIds?.length > 0) {
						this.agentsGroupsService.selectedParentWorkspaceId = parentWorkspaceIds[0] === GLOBAL_WORKSPACE_DISPLAY_ID ? (this.includePrivilegedWorkspacesForAgents ? this.currentUser.workspaceIds : null) : parentWorkspaceIds;
					}
				}
			}
		}
	}

	updateHeaders(headers) {
		this.headers = headers;

		this.tasksService.tableHeaders = headers.toArray().map(header => {
			header = header.toJSON();
			header.id = header.name;
			return header;
		});
	}


	afterInit(headers) {
		if (isPresent(headers)) {
			this.updateHeaders(headers);
		}
	}

	// transitionToRoute in controller with 'selectedView' with query params
	updateIndexPage(params = {}, view = null) {
		this.args.updateIndexPage(params, view || this.selectedView);
	}

	setCanPerformBulkActions() {
		this.canPerformBulkActions = !TABLE_CONFIG.BULK_RESTRICT_PARENT_TYPES.includes(this.taskTypeObj?.value[0]);
	}

	flashErrorMessage(errorMsg, opts) {
		this.flashMessages.danger(errorMsg, opts);
	}

	@action
	onViewChange() {
		//on view change, query hash also changes, we are updating taskTypeObj to avoid unwanted schema to load
		let taskParent = this.getFieldFromTaskFields(this.selectedViewQueryHash, "taskable_type")
		set(this.taskTypeObj, 'value', taskParent.value);
		this.loadedFormSchema = false;
		this.getFormSchema.perform();
		this.fetchModelContent.perform();
	}

	@action
	onFieldChange(model, property, value) {
		const isWsMultiSelect = isWorkspaceMultiSelect(this.currentAccount, MODULE_CONFIG.module);
		if (this.isMultiWorkspaceMode && (property === 'workspace_id' || property === 'parent_workspace_id')) {
			set(model, property, isWsMultiSelect ? value : [value]);
			let changedWorkspace;
			if (property === 'workspace_id') {
				changedWorkspace = { workspace_id : value };
				this.currentWorkspaceId = isWsMultiSelect ? this.getCurrentWorkspaceId({forParent: false}, value.map(ws => +(ws?.id || ws))) : value;
			} else if(property === 'parent_workspace_id'){
				changedWorkspace = { parent_workspace_id : value };
				this.currentParentWorkspaceId = isWsMultiSelect ? this.getCurrentWorkspaceId({forParent: true}, value.map(ws => +(ws?.id || ws))) : value;
			}
			this.getFormSchema.perform(changedWorkspace);
		}
	}

	@action
	async onTaskableUpdate(parentTypeModel) {
		set(this.taskTypeObj, 'value', [parentTypeModel.taskable_type]);

		/**
		 * On parent type change, we need to show "All Workspace" and respective agents and groups need to show
		 * To show that we need to set it manually here
		 */
		 if(this.isMultiWorkspaceMode) {
			const isWsMultiSelect = isWorkspaceMultiSelect(this.currentAccount, MODULE_CONFIG.module);
			this.currentWorkspaceId = this.currentParentWorkspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;
			let workspaceField = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'workspace_id');
			workspaceField.value = isWsMultiSelect ? [] : [String(this.currentWorkspaceId)];
			if(this.canShowParentWorkspace) {
				let parentWorkspaceField = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'parent_workspace_id');
				parentWorkspaceField.value = isWsMultiSelect ? [] : [String(this.currentWorkspaceId)];
			}
		}

		/**
		 * when taskable type changes, status choices retains the label of matches id, there could be possible of different label between tpcr status choice ids
		 * to prevent that behaviour, returning the default status values only
		 * TASKS.TASK_STATUS contains default status values
		 */
		let statusField = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'status');
		if(statusField) {
			let status_choices = [this.PROJECT_TASK_TYPE, this.ALL_PARENT_TYPE].includes(parentTypeModel.taskable_type) ? TASKS.TASK_STATUS : TASKS.TPCR_TASK_STATUS
			statusField.value = statusField.value.filter(choice => Object.values(status_choices).includes(+choice));
		}

		this.loadedFormSchema = false;
		await this.getFormSchema.perform();

		//making apply filter active on parent type change
		run.next(() => {
			let applyFilterBtn = document.querySelector('.module-view-query-form-submit');
			applyFilterBtn.classList.remove('disabled');
		});
	}

	@task(function* () {
		//using this wrapper to avoid loading status cell component when we change the taskable type
		this.loadedFormSchema = false;
		yield this.getFormSchema.perform();
	}) loadFormSchema;

	@task(function* () {
		if (isPresent(this.tasksService.tableHeaders)) {
			this.store.pushPayload('taskTableHeader', {
				task_table_headers: this.tasksService.tableHeaders
			});
			this.headers = this.store.peekAll('task-table-header');
			this.afterInit(this.headers);
		} else {
			yield this.fetchHeaders.perform();
		}

		yield this.fetchModelContent.perform();
	})
	initTask;

	@(task(function* () {
		this.store.unloadAll('task-table-header');

		yield this.store.findAll('task-table-header')
			.then(headers => {
				this.afterInit(headers);
			})
			.catch(() => {
				this.flashErrorMessage(this.intl.t("fs.tickets.failure.table_headers_fetch"));
			});
	}).restartable())
	fetchHeaders;

	// Get task list
	@(task(function* () {

		let model = yield this.store.query(this.module, {
			...this.queryParams,
			...this.commonQueryParams
		});
		this.model = model.toArray();

		// Meta data
		this.highlightedRow = this.model?.[0];
		this.hasNext = model?.meta?.has_next;

		if(this.isTasksGlobalSearchEnabled) {
			this.count = model?.meta?.count;
			//Re-route to page-1 for any invalid page like in case of any page before it present after some deletion, that page doesn't have any tasks
			if (!this.hasNext && this.model.length === 0 && this.page !== 1) {
				const actualPageCount = Math.floor(this.count / this.perPage);
				this.setPageNav({ page: actualPageCount || 1 });
			}
		} else {
			// Get count
			this.handleCount.perform(model);
		}

		this.setCanPerformBulkActions();

	}).restartable())
	fetchModelContent;

	@action
	openBulkFailedTasksModal() {
		this.bulkActionFailedTasksModal = true;
	}

	/**
	 * @method onBulkActionSuccessCallback - callback function for all bulk actions
	 * @param {Object} response - reponse from server
	 * @param {Array of Objects} selectedRows - selected rows
	 * @param {String} actionName - action name
	 * @param {String} assignee - assignee in case of bulk assign
	 */
	@action
	async onBulkActionSuccessCallback(response, selectedRows, actionName, assignee) {
		let failedTaskIds,
			messagesList,
			singleErrorDisplayId,
			successMessage,
			failureMessage;

		this.flashMessages.clearMessages();

		if (response?.errors) {

			failedTaskIds = response.errors.reduce((ids, item) => ids.concat(item.ids), []);

			if (failedTaskIds.length === 1) {

				singleErrorDisplayId = selectedRows.findBy('id', failedTaskIds[0].toString()).humanDisplayId;

				failureMessage = this.intl.t(`${this.bulkActionConfig.failureMessageSingular[actionName]}.${response.errors[0].code}`);

				this.flashErrorMessage(htmlSafe(`${failureMessage} - <b>${singleErrorDisplayId}</b>`), {
					sticky: true
				});

			} else {

				this.bulkFailedItemsInfo = response.errors;
				this.bulkSelectedItems = selectedRows;

				failureMessage = this.intl.t(this.bulkActionConfig.failureMessagePlural[actionName]);

				messagesList = [
					{
						link: {
							text: `${failedTaskIds.length} ${this.modulePluralTranslated}`,
							action: this.openBulkFailedTasksModal
						}
					},
					{
						text: failureMessage
					}
				]
				this.flashErrorMessage(null, { messages: messagesList, sticky: true });
			}
		} else {
			successMessage = this.intl.t(this.bulkActionConfig.successMessage[actionName], {
				taskLength: selectedRows.length,
				agent_group: assignee
			})

			this.flashMessages.success(htmlSafe(successMessage));
		}

		await this.fetchModelContent.perform();
	}

	@action
	onBulkAssignSuccessCallback(response, agent, group, isPickupAction, selectedRows) {
		let assignee = group
			? `${group.name}/${agent.displayName}`
			: agent.displayName;

		this.onBulkActionSuccessCallback(response, selectedRows, 'assign', assignee);
	}

	@action
	closeFailedItemsModal() {
		this.bulkActionType = null;
	}

	//	Check whether has_next and then fetch count
	@(task(function* (model) {
		if (this.hasNext) {
			this.count = yield this.fetchModelCount.perform(this.selectedView?.id) || this.count;
		} else {
			if (model.length > 0) {
				this.count = (model?.meta?.offset || 0) + model.length;
			} else {
				const actualPageCount = Math.floor(this.count / this.perPage);
				this.count = 0;
				if (this.page !== 1) { // re-route to page-1 if invalid page
					this.setPageNav({ page: actualPageCount || 1 });
				}
			}
		}
	}).restartable())
	handleCount;

	// Fetch the count (`only=count`)
	@(task(function* (view) {
		let params = {
			only: 'count',
			[MODULE_CONFIG.apiViewIdKey]: view,
			...this.commonQueryParams
		};

		return yield this.store
			.query(this.module, params)
			.then((res) => {
				return res.meta.count;
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				return null;
			});

	}).restartable())
	fetchModelCount;

	@action
	onHeaderColumnsResize(resizedColumn) {
		this.tasksService.tableColumnWidthPref[resizedColumn.name] = resizedColumn.width;
	}

	@action
	openTaskDetailsView() {
		//	TODO: View Task Details
	}

	@action
	keyboardShortcutHandler(rows, rowAction) {
		switch (rowAction?.action) {
			// Add pagination shortcuts here
			case 'highlight':
				this.highlightedRow = rows;
				break;

			default:
				this.selectedRows = rows; // plural
		}
	}

	@action
	setPageNav({ page }) {
		this.tasksService.pageParamsPref = { ...this.tasksService?.pageParamsPref || {}, page };
		this.updateIndexPage({ ...this.queryParams, page });
	}

	@action
	async columnCustomizerCallback({ headers: updatedHeaders, updateModel }) {
		this.updateHeaders(updatedHeaders);

		if (updateModel) {
			await this.fetchModelContent.perform();
		}
	}

	@action
	viewQueryFormCallback(queryHash) {
		//needs to handle this when we apply filters multiple time without save
		let taskTypeIndex = this.getFieldFromTaskFields(this.selectedViewQueryHash, 'taskable_type', 'findIndex');
		if (taskTypeIndex === -1) {
			//adding parent type to the query params
			queryHash = [{ ...this.taskTypeObj }, ...queryHash];
		}

		// update queryHash in localStorage/sessionStorage
		this.tasksService.viewQueryHash = jsonStringify(queryHash);

		// When view is applied, Always reset page to 1 on query change
		this.updateIndexPage({ ...this.queryParams, page: 1 });
		this.tasksService.pageParamsPref = { ...this.tasksService?.pageParamsPref || {}, page: 1 };
	}

	@action
	sortPaginate({ page, dir, sortBy }) {

		this.tasksService.pageParamsPref = { ...this.tasksService?.pageParamsPref || {}, order_by: sortBy, order_type: dir };

		this.updateIndexPage({
			...this.queryParams,
			page,
			order_by: sortBy,
			order_type: dir,
		});
	}

	@action
	filtersListCallback() {
		this.filtersListLoaded = true;
	}

	resetParamsFromStorage() {
		this.tasksService.clearViewQueryHash();
		this.tasksService.clearPageParams();
		this.tasksService.clearSelectedView();
	}

	@action
	async listPageCallback(type, view = null) {
		this.args.resetViewQueryParams();
		this.resetParamsFromStorage();
		let modelView = view;

		if (type === 'new') {
			// when a view is created, update sessionstorage with created view id
			this.tasksService.viewSelected = view.id;
		} else if (type === 'delete') {
			modelView = { id: MODULE_CONFIG.defaultView };
		} else if (type === 'update' || type === 'cancel') {
			this.tasksService.viewSelected = this.selectedView.id;
			modelView = this.selectedView;
		} else if (type === 'redirect') {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			const unKnownRecord = this.store.peekRecord(MODULE_CONFIG.moduleViewModel, view.id);
			if (unKnownRecord) this.store.unloadRecord(unKnownRecord);
			AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.default_view_loading'));
			modelView = { id: MODULE_CONFIG.defaultView };
		}

		this.updateIndexPage({}, modelView);
	}

	@action
	async onStatusChange(task, status, dropdown) {
		dropdown.actions?.close();
		task.status = status;
		task.save({
			adapterOptions: {
				[`${this.moduleName}_id`]: this.parentModel.id,
				moduleName: this.moduleName
			}
		}).then(() => {
			this.flashMessages.success(this.intl.t('fs.common.modules.tasks.task_status_update'), { timeout: RESTORE_TIMEOUT });
		}).catch((errorResponse) => {
			task.rollbackAttributes();
			handleFormSubmitFailure(this.flashMessages, this.intl, errorResponse, this.formFieldsHash);
		});
	}

	@action
	onFilterToggleInsert() {
		const filterToggleEl = document.querySelector('#view-query-form-trigger');
		hookDynamicBannerBasedCalc(filterToggleEl);
	}

	@action
	toggleSidebar() {
		this.showSidebar = !this.showSidebar;
		this.tasksService.viewQueryFormPref = this.showSidebar;

		// reset drag handlers when there is a toggle
		window.dispatchEvent(new Event('table-adjust'));
	}
}
