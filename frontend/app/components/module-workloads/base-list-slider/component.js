import fieldsBuilder from 'freshservice/utils/fields-builder';
import InfinityModel from 'ember-infinity/lib/infinity-model';
import translatePaths from 'freshservice/utils/translate-path-value';
import WorkloadFormActionComponent from '../workload-form-action/component';

import { A } from '@ember/array';
import { later } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { merge } from '@ember/polyfills';
import { tracked } from '@glimmer/tracking';
import { singularize } from 'ember-inflector';
import { compare, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { action, computed, set } from '@ember/object';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { getClosureStatusValuesByModule } from 'freshservice/constants/property';
import { FORM_CALLBACKS } from 'freshservice/constants/common/form-callbacks/list';
import { getStatusOptions, TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import { GLOBAL_WORKSPACE_DISPLAY_ID, WORKSPACE_STATES } from 'freshservice/constants/workspace/common';
import { ENTITY_TYPE, SORT_ORDER, PAGE_SIZE, MANAGE_ASSIGNMENT, COMMON_FIELD_NAMES, FILTER_FIELDS, FILTER_QUERY_HASH, DEFAULT_SORT_OPTIONS, DUE_BY_SORT, TASK_SORT_OPTIONS, getWorkloadFilterTypes, TASK_DUE_BY_SORT, PROJECT_FILTER_FIELDS, getTaskFilterFields, PROJECT_SORT_OPTIONS, WORKSPACE_PRIVILEGES, ASSINGED_SLIDER_QUERY_HASH } from 'freshservice/constants/workload';

const SEARCH_MIN_LEN = 3;

const SearchEntityPlaceholdersI18nKey = {
	task: 'fs.modules.tasks',
	change: 'fs.modules.changes',
	problem: 'fs.modules.problems',
	release: 'fs.modules.releases',
	ticket: 'fs.modules.tickets',
	project_task: 'fs.workload.entity_types.project_tasks'
};

const ExtendedInfinityModel = InfinityModel.extend({
	afterInfinityModel(response) {
		if (this._infinityModelName === ENTITY_TYPE.PROJECT_TASK) {
			return this._super(response);
		}
		else {
			this.canLoadMore = response.meta?.has_next;
		}
	}
});

// When slider and metrics combination needs to added in future, this class has to be extracted and should be included in the specific sliders.
class WorkloadFilterView {
	id = 1;
	@tracked queryHash = FILTER_QUERY_HASH;
	constructor(metricsType) {
		this.metricsType = metricsType;
	}
	setDefaultQueryHash() {
		this.queryHash = this.metricsType in ASSINGED_SLIDER_QUERY_HASH ? ASSINGED_SLIDER_QUERY_HASH[this.metricsType] : FILTER_QUERY_HASH;
	}
	changedAttributes = () => { return { queryHash: {} } }
}


export default class ModuleWorkloadsBaseListSliderComponent extends WorkloadFormActionComponent {
	searchMinLength = SEARCH_MIN_LEN;
	enabledSearch = false;
	workTypeTracker = false;
	currentWorkspace = null;
	sliderType = null;

	@service intl;
	@service router;
	@service infinity;
	@service currentUser;
	@service agentsGroups;
	@service moduleFields;
	@service flashMessages;
	@service currentAccount;
	@service('locations') locationsService;

	@tracked searchTerm = '';
	@tracked modelSchema = {};
	@tracked filteredFields = {};
	@tracked sortBy = 'created_at';
	@tracked appliedEntity = A([]);
	@tracked showFilter = true;
	@tracked reloadMetrics = true;
	@tracked resetStateFilter = false;
	@tracked isDataLoading = false;
	@tracked _currentEntityType = null;
	@tracked sortOrder = SORT_ORDER.ASC;
	@tracked savedView // Saved to track the configs after apply
	@tracked selectedView = new WorkloadFilterView(this.sliderType); // selectedView has the lastest configs before applying filters
	@tracked appliedList = this.workloadService.selectedEntityTypes;
	@tracked paginationCount = 0;
	@tracked selectionList = A([]);

	formType = 'commonList';
	moduleConfig = MODULE_CONFIG;
	FILTER_FIELDS = FILTER_FIELDS;
	formCallback = FORM_CALLBACKS[this.formType];
	selectedPriority = A([]);

	// Declared here so that it can be overidden by the components extending this class
	COMMON_FIELDS = [{
		"name": "planned",
		"label": "fs.workload.assignment.plan",
		"fieldType": "default_impact",
		"defaultField": true,
		"choices": [{ "id": "true", "value": this.intl.t("fs.workload.assignment.planned"), "translated": true }, { "id": "false", "value": this.intl.t("fs.workload.assignment.unplanned"), "translated": true }],
		"translated": true
	},
	{
		"name": "state",
		"label": "fs.common.state",
		"fieldType": "default_due_by",
		"defaultField": true,
		"choices": [{ "id": "overdue", "value": this.intl.t("fs.common.delayed"), "translated": true }, { "id": "today", "value": this.intl.t("fs.workload.assignment.manage.end_date_today"), "translated": true }],
		"translated": true
	},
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

	get currentEntityType() {
		return this._currentEntityType || [this.workloadService.selectedEntityTypes[0]];
	}

	get firstAllowedEntity() {
		let entityTypes = Object.values(TASK_TYPE_MAPPING).map(type => singularize(type));
		return this.workloadService.allowedEntities.filter((entity) => { return entityTypes.includes(entity) })[0];
	}

	set currentEntityType(entityType) {
		this._currentEntityType = entityType;
	}

	get searchPlaceholder() {
		return this.intl.t('fs.workload.assignment.search.placeholder', { entityName: this.intl.t(SearchEntityPlaceholdersI18nKey[this.currentEntityType]) });
	}

	get emptyMessage() {
		return this.searchTerm ? this.intl.t('fs.workload.assignment.search.no_result', { searchText: this.searchTerm }) : this.emptyListMessage;
	}

	get emptyListMessage() {
		return this.intl.t('fs.workload.assignment.empty_list');
	}

	get allWorkspace() {
		return ALL_WORKSPACES_OPTION;
	}

	get hasOnlyProjectTask() {
		return this.workloadService.allowedEntities.length === 1 && this.workloadService.allowedEntities.includes('project_task');
	}

	@computed('selectedView.queryHash')
	get sortOptions() {
		let options = DEFAULT_SORT_OPTIONS;
		switch (this.currentEntityType[0]) {
			case ENTITY_TYPE.TICKET:
			case ENTITY_TYPE.PROBLEM:
				options = [...DEFAULT_SORT_OPTIONS, DUE_BY_SORT];
				break;
			case ENTITY_TYPE.PROJECT_TASK:
				options = [...PROJECT_SORT_OPTIONS, DUE_BY_SORT];
				break;
			case ENTITY_TYPE.IT_TASK:
				options = [...TASK_SORT_OPTIONS, TASK_DUE_BY_SORT];
				break;
		}
		return options;
	}

	get fetchAssignmentsParams() {
		return {
			perPage: PAGE_SIZE,
			sortBy: this.sortBy,
			shouldSort: true,
			sortOrder: this.sortOrder,
			planType: this.entityPlanType,
			statusType: this.entityStatusType,
			statusId: MANAGE_ASSIGNMENT.STATUS.ALL,
			userId: this.args.userId,
			store: this.workloadService,
			queryHash: this.transformQueryHash(this.selectedView.queryHash),
			storeFindMethod: 'fetchAssignments'
		}
	}

	/**
		* The field type can be overidden in the child components
		* Manage and cell slider uses multi select for work type field
		* Unassigned item uses single select for work type field
	*/
	get workloadFilterFieldType() {
		return getWorkloadFilterTypes(this.intl);
	}

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get workspaceList() {
		let allowedWorkspaceList = A([]);
		WORKSPACE_PRIVILEGES.forEach(privilege => {
			if (this.currentUser.userData.privileged_workspaces[privilege]) {
				allowedWorkspaceList.push(...this.currentUser.userData.privileged_workspaces[privilege]);
			}
		})
		return allowedWorkspaceList.uniq();
	}

	@action
	isAllPageDataFetched(page) {
		return this.workloadService.fetchedPagesList.includes(page) || !this.workloadService.sliderItemsList.length;
	}

	@computed('appliedEntity', 'workTypeTracker')
	get filterFormSchema() {
		if (this.workloadService.hasEntities) {
			let { formFields, formFieldNames } = this.getFilterFormFields();
			this.handleWorkspaceField(A(formFields));
			this.filteredFields = formFieldNames;
			let schema = fieldsBuilder(
				formFields,
				this.intl,
				this.currentAccount,
				this.currentUser,
				this.hasOnlyProjectTask ? {} : this.agentsGroups,
				this.locationsService,
				this.formCallback.bind(null, {
					module: this.currentEntityType,
					workspaceId: null
				})
			);
			schema = translatePaths(schema, this.intl);
			let workloadFilterTypes = this.workloadFilterFieldType;
			schema.fields = schema.fields.filter(field => {
				if (field.name in workloadFilterTypes) {
					field = merge(field, workloadFilterTypes[field.name])
				}
				return field;
			})
			return schema;
		}
		else {
			return { fields: [] }
		}

	}

	get canShowFilter() {
		return this.showFilter && this.workloadService.hasEntities;
	}

	get isPageLevelFilterApplied() {
		let entityFilters = this.router.currentRoute.queryParams.entity_filters;
		return entityFilters && entityFilters.split(',').length !== this.workloadService.getAllowedEntityTypes().length;
	}

	constructor() {
		super(...arguments);
		this.sliderType = this.args.sliderType;
		this.workloadService.clearSliderPaginatedData();
		this.selectedView.setDefaultQueryHash();
		this.setCurrentEntity();
		this.fetchEntityFormFields();
	}

	/**
	 * Sets the current entity to the first accessible module
	*/
	setCurrentEntity() {
		if (this.workloadService.getAllowedEntityTypes().length) {
			this.currentEntityType = [];
			this.selectedView.queryHash = this.setWorkTypeToQueryHash(this.selectedView.queryHash, this.currentEntityType);
			this.savedView = this.selectedView.queryHash;
		}
		else {
			this.showFilter = false;
		}

	}

	/**
	 * Constructs formfields and formfieldNames which has to be passed in the filter query form
	 * returns {formFields, formFieldNames}
	*/
	getFilterFormFields() {
		let formFields;
		let formFieldNames;

		if (this.appliedEntity.includes('task')) {
			let entityType = this.workloadService.allowedEntities.filter((entity) => { return ['change', 'problem', 'release', 'ticket'].includes(entity) })[0];
			let customFormFields = this.moduleFields[`${entityType}FormFields`];
			if (isPresent(customFormFields)) {
				formFields = [...getTaskFilterFields(getStatusOptions, this.intl), ...this.COMMON_FIELDS];
				if (this.currentAccount.isMultiWorkspaceMode) {
					formFields = [this.moduleFields.getFormField('workspace_id', entityType), ...formFields];
				}
			}
			else {
				formFields = [...getTaskFilterFields(getStatusOptions, this.intl), ...this.COMMON_FIELDS];
			}
			formFieldNames = COMMON_FIELD_NAMES;
		}
		else if (this.appliedEntity.includes('project_task')) {
			formFields = [...PROJECT_FILTER_FIELDS, ...this.COMMON_FIELDS];
			formFieldNames = COMMON_FIELD_NAMES;
		}
		else {
			let entityType = this.appliedEntity[0] || this.firstAllowedEntity;
			formFields = this.moduleFields[`${entityType}FormFields`];
			formFieldNames = this.moduleFields[`${entityType}FormFieldNames`];

			let filterFields = entityType in this.FILTER_FIELDS ? this.FILTER_FIELDS[entityType] : this.FILTER_FIELDS['default'];
			formFields = formFields ? formFields : [];
			formFieldNames = formFieldNames ? formFieldNames : [];
			formFields = formFields.filter(field => filterFields.includes(field.name));
			formFieldNames = formFieldNames.filter(field => filterFields.includes(field.fieldName));
			formFields = [...formFields, ...this.COMMON_FIELDS];
			formFieldNames = [...formFieldNames, ...COMMON_FIELD_NAMES];
		}
		return { formFields, formFieldNames };
	}

	/**
	 * Updates the status list as per form, Cell Slider will have closed statuses while Manage and Unassigned slider should not inlcude closed status
	 * @param {boolean} [removeClosureFields=true] -> based on this flag closure statuses will be removed
	*/
	getFilteredStatus(removeClosureFields = true) {
		return this.filterFormSchema.fields.filter(field => {
			if (field.name.includes('status') && field.getChoices) {
				let ignoreStatues = (getClosureStatusValuesByModule(this.appliedEntity) && removeClosureFields) ? Object.values(getClosureStatusValuesByModule(this.appliedEntity)) : [];

				if (this.appliedEntity.includes('task') && removeClosureFields) {
					ignoreStatues.push(3);
				}
				field.getChoices = field.getChoices.filter(choice => !ignoreStatues.includes(+choice.id))
			}
			return field
		})
	}

	/**
	 * Takes in the existing query hash and replaces with the work type that is passed
	 * @param {[]} queryHash
	 * @param {} workType
	 * @return {[]} queryHash
	*/
	setWorkTypeToQueryHash(queryHash, workType) {
		return queryHash.map(config => {
			if (config.condition === 'work_type') {
				config.value = workType;
			}
			return config;
		})
	}

	/**
	 * Finds the field from the array of query hash
	 * @param {[]} queryHash => Query hash array
	 * @param {String} fieldName => Any field from the module field list (work_type, priority, ...)
	 * @return {Object} Object matching the fieldName
	 */
	findFromQueryHash(queryHash, fieldName) {
		return queryHash.find(field => field.condition === fieldName)
	}

	/**
	 * Persists the priorty options when multiple modules are selected in TCPR
	 * @param {Boolean} hasTasks => Is true when either Project Task or IT Task is present
	 */
	persistTCPRPriority(hasTasks) {
		let isExist = false;
		// Priority should be persisted only two task modules are not selected
		if (!hasTasks) {
			this.selectedView.queryHash = this.selectedView.queryHash.map(query => {
				// If priority query hash exists already, update the value
				if (query.condition === 'priority') {
					isExist = true;
					query.value = this.selectedPriority;
				}
				return query;
			})
			// In case if priority query hash is not available, pushing the option with the selected choice
			if (!isExist) {
				this.selectedView.queryHash.push({ condition: 'priority', value: this.selectedPriority, operator: 'is_in', type: 'default' });
			}
		}
	}

	/**
	 * Fetches form based on the entity type and workspace selected
	*/
	async fetchEntityFormFields() {
		let workspace = this.currentAccount.isMultiWorkspaceMode ? (this.currentWorkspace || GLOBAL_WORKSPACE_DISPLAY_ID) : null;

		if (this.appliedEntity.length > 0 && !this.appliedEntity.includes('project_task')) {
			this.agentsGroups.selectedWorkspaceId = workspace === GLOBAL_WORKSPACE_DISPLAY_ID ? this.workspaceList : workspace;
			let entityType = this.appliedEntity.includes('task') ? this.firstAllowedEntity : this.appliedEntity[0];
			await this.moduleFields.fetchModuleFields.perform(entityType, null, workspace);
			set(this, 'workTypeTracker', !this.workTypeTracker);
		}
		if (!this.appliedEntity.length && this.firstAllowedEntity) {
			await this.moduleFields.fetchModuleFields.perform(this.firstAllowedEntity, null, workspace);
			set(this, 'workTypeTracker', !this.workTypeTracker);
		}
	}

	/**
	 * Converts array values to string for modules other than tickets
	 * @param {[]} queryHash
	 * @return {[]} transformed query hash
	 */
	transformQueryHash(queryHash) {
		let params = [];
		queryHash.forEach(config => {
			let updatedConfig = Object.assign({}, config);
			if (updatedConfig.condition !== 'planned' && updatedConfig.condition !== 'state' && updatedConfig.operator === 'is_in' && !this.currentEntityType.includes(ENTITY_TYPE.TICKET) && !this.currentEntityType.includes(ENTITY_TYPE.PROJECT_TASK)) {
				updatedConfig.value = updatedConfig.value.toString();
			}
			updatedConfig.type = 'default';
			if(this.currentAccount.hasTempFeature('msp_ws_multi_select') && this.currentEntityType.includes(ENTITY_TYPE.TICKET) && updatedConfig.condition === 'workspace_id') {
				updatedConfig.operator = 'is_in';
				updatedConfig.value = [{ id : updatedConfig.value }];
			}
			params.push(updatedConfig)
		});
		return params;
	}

	// task to fetch assignments
	@task(function* (page) {
		let currentPageData;
		try {
			if (!this.sortOptions.includes(this.sortBy)) {
				this.resetSort();
			}
			let paginationParams = page ? { ...this.fetchAssignmentsParams, page } : this.fetchAssignmentsParams;

			// Tracking the fetched pages so that when the user clicks the pagination prev button, we wont make the call again, instead we load from the stored data. API call will be made only if the page does not exist.
			if (this.isAllPageDataFetched(page)) {
				currentPageData = this.workloadService.sliderTotalData.slice(((page - 1) * PAGE_SIZE), (((page - 1) * PAGE_SIZE) + PAGE_SIZE));
			}
			else {
				currentPageData = yield this.infinity.model(this.currentEntityType, paginationParams, ExtendedInfinityModel);
			}
			return currentPageData;
		} catch {
			let errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		}
	}).restartable() fetchAssignments;

	@task(function* () {
		this.paginationCount = 0;
		let paginationParams = { ...this.fetchAssignmentsParams, ...{ only: 'count' } };
		let countData = yield this.workloadService.fetchCountInfo(paginationParams);
		countData.forEach(({ response }) => {
			this.paginationCount += 'body' in response ? response.body.meta.total : response.count;
		});
	}).restartable() fetchCount;

	@action
	onInfinityLoadAssginments(model) {
		this.infinity.infinityLoad(model);
	}

	@action
	onChangeEntityType(entityType) {
		if (this.currentEntityType !== entityType) {
			this.currentEntityType = entityType;
			this.fetchAssignments.perform();
		}
	}

	@action
	doSort(sortBy, sortOrder) {
		if (this.sortBy !== sortBy || this.sortOrder !== sortOrder) {
			this.sortBy = sortBy;
			this.sortOrder = sortOrder;
			this.workloadService.clearSliderList();
			this.workloadService.clearSliderItems();
			this.workloadService.updateSliderItemsList(this.appliedList.length ? this.appliedList : this.workloadService.selectedEntityTypes
			);
			this.fetchAssignments.perform();
		}
	}

	@action
	clearSearch() {
		this.fetchAssignments.perform();
	}

	@action
	resetSort() {
		this.sortBy = 'created_at';
		this.sortOrder = SORT_ORDER.ASC;
	}

	@action
	async updateCallback(model) {
		this.selectedView.queryHash = model;
		this.resetStateFilter = true;
		let workType = this.findFromQueryHash(model, 'work_type');
		let priority = this.findFromQueryHash(model, 'priority');
		this.selectedPriority = priority ? priority.value : this.selectedPriority;
		workType = workType ? [workType.value].flat() : [];
		if (compare(workType, this.appliedEntity)) {
			this.appliedEntity = workType;
			this.selectedView.queryHash = FILTER_QUERY_HASH;
			this.selectedView.queryHash = this.setWorkTypeToQueryHash(this.selectedView.queryHash, workType);
			let hasTasks = [ENTITY_TYPE.PROJECT_TASK, ENTITY_TYPE.IT_TASK].some(module => this.appliedEntity.includes(module));
			// Call persist priority method on every work type update to check and persist priority
			this.persistTCPRPriority(hasTasks);
			await this.fetchEntityFormFields();
		}
		if (this.findFromQueryHash(model, 'workspace_id') && (this.currentWorkspace !== +this.findFromQueryHash(model, 'workspace_id').value)) {
			this.currentWorkspace = parseInt(this.findFromQueryHash(model, 'workspace_id').value);
			await this.fetchEntityFormFields();
		}
	}

	@action
	reloadForm() {
		this.isDataLoading = true;
		let formResetBtn = document.querySelector('#view-query-form-reset');
		formResetBtn && formResetBtn.click();
		later(this, () => {
			this.isDataLoading = false;
			this.selectedView.queryHash = this.setWorkTypeToQueryHash(this.selectedView.queryHash, this.appliedEntity);
		}, 500);
	}

	// To sort and rename workspace choices
	@action
	handleWorkspaceField(fields) {
		if (this.isMultiWorkspaceMode) {
			let workspaceField = fields.findBy('name', 'workspace_id'),
				allowedWorkspaceIds = this.workspaceList,
				workspaceChoices = workspaceField && workspaceField.choices.filter((obj) => {
					return (allowedWorkspaceIds.includes(obj.id) && obj.state !== WORKSPACE_STATES.ARCHIVED) || (obj.id === GLOBAL_WORKSPACE_DISPLAY_ID);
				}), choiceIndex = workspaceChoices?.findIndex(obj => obj.id === GLOBAL_WORKSPACE_DISPLAY_ID);

			// move global workspace choice to first position
			if (workspaceChoices && choiceIndex !== -1) {
				let allWorkspaceChoice = { ...this.allWorkspace };
				workspaceChoices[choiceIndex].name = allWorkspaceChoice.name.includes('fs.common.all_workspaces') ? this.intl.t(allWorkspaceChoice.name) : allWorkspaceChoice.name; // rename global workspace
				workspaceChoices[choiceIndex].workspace_logo = this.allWorkspace.workspaceLogo;
				[workspaceChoices[choiceIndex], workspaceChoices[0]] = [workspaceChoices[0], workspaceChoices[choiceIndex]];
				set(workspaceField, 'choices', workspaceChoices);
			}
		}
	}

	@action
	applyQueries(queryHash) {
		this.resetStateFilter = false;
		this.selectedPriority.clear();
		let hasWorkType = false;
		queryHash = queryHash.map(config => {
			if (config.condition === 'work_type') {
				hasWorkType = true;
				this.currentEntityType = config.value;
			}
			config.type = 'default';
			return config;
		});
		this.selectionList = this.selectionList.clear();
		this.workloadService.clearSliderList();
		this.workloadService.clearSliderItems();
		this.workloadService.clearSliderPaginatedData();
		this.appliedList = hasWorkType ? this.currentEntityType : this.workloadService.selectedEntityTypes;
		this.workloadService.updateSliderItemsList(this.currentEntityType);
		this.savedView = queryHash;
		this.resetPagination();
	}

	@action
	resetPagination() {
		this.page = 1;

		this.reloadMetrics = !this.reloadMetrics;
		this.fetchCount.perform();
		this.fetchAssignments.perform(this.page)
	}

	@action
	toggleFilter() {
		this.showFilter = !this.showFilter;
		if (this.showFilter) {
			this.appliedEntity = this.currentEntityType;
			this.resetStateFilter = false;
			this.savedView = this.setWorkTypeToQueryHash(this.savedView, this.currentEntityType);
			this.selectedView.queryHash = this.savedView;
		}
	}

	@action
	resetFilter() {
		this.savedView = this.setWorkTypeToQueryHash(this.savedView, this.currentEntityType);
		this.resetStateFilter = false;
		this.selectedPriority.clear();
		this.selectedView.queryHash = this.savedView;
		this.appliedEntity = this.currentEntityType;
	}

}
