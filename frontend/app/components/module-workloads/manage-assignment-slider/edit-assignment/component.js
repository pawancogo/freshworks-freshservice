import Component from '@glimmer/component';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';

import { A } from '@ember/array';
import { later } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set, computed } from '@ember/object';
import { timeZone } from 'freshservice/constants/date-time';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { API_TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { TCPR_MODULES } from 'freshservice/constants/workload-admin-settings';
import { parseFieldsRecursive } from 'freshservice/utils/form-field-utils/common';
import { BUSINESS_AGENT_RESTRICTED_MODULES } from 'freshservice/constants/modules';
import { TICKET_DETAILS_FIELDS_MAP } from 'freshservice/constants/tickets/ticket-property';
import { getClosureStatusValuesByModule } from 'freshservice/constants/property';
import { recalculateAgentsByGroup, fetchGroups } from 'freshservice/constants/common/form-callbacks/common';
import { NEW_ENTITY_FORM_CALLBACK } from 'freshservice/constants/common/form-callbacks/new-entity';
import { TICKET_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/ticket';
import { BUSINESS_RULES_URL, customFieldNamePrefix, getBRSupportedModules } from 'freshservice/constants/business-rule-executor';
import { AGENT_KEY_MAPPING, GROUP_AGENT_MAPPING, WORKLOAD_FIELDS, ENTITY_TYPE } from 'freshservice/constants/workload';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { MAJOR_INCIDENT } from 'freshservice/constants/tickets/details';
import defineCustomModel from 'freshservice/utils/define-custom-model';
import entityCustomField from 'freshservice/models/fragments/entity-task/custom-field';


export default class ModuleWorkloadsManageAssignmentSliderEditAssignmentComponent extends Component {

	@service intl;
	@service store;
	@service fetch;
	@service moment;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service workspaces;
	@service('locations') locationsService;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	@service('workload') workloadService;

	@tracked modelSchema = {};
	@tracked brFormFields = [];
	@tracked groupOptions = [];
	@tracked agentOptions = [];
	@tracked modelLoad = true;
	@tracked timezone = '';
	@tracked rulesResponse;
	@tracked requiredFieldsOnClose = A([]);

	brExecutor;
	fieldActions = {};
	allAgents = [];
	groupAgentMapping = { ...GROUP_AGENT_MAPPING.default, ...(GROUP_AGENT_MAPPING[this.args.assignment.entityName] || {}) };

	get agentKey() {
		return AGENT_KEY_MAPPING[this.args.assignment.entityName];
	}
	get groupId() {
		return this.modelSchema ? this.modelSchema['groupId'] : null;
	}

	get isPCRTModule() {
		return !([ENTITY_TYPE.IT_TASK, ENTITY_TYPE.PROJECT_TASK].includes(this.args.assignment.entityName))
	}

	get hasTaskBREnabled() {
		return this.args.assignment.entityName === ENTITY_TYPE.IT_TASK &&
			getBRSupportedModules(this.currentAccount).includes(this.brModuleType);
	}

	get isBRSupportedEntity() {
		return this.currentAccount.hasFeature('business_rules') && (
			this.args.assignment.entityName === 'change' ||
			this.args.assignment.entityName === 'ticket' ||
			(this.args.assignment.entityName === ENTITY_TYPE.IT_TASK && this.hasTaskBREnabled)
		);
	}

	get brModuleType() {
		if (this.args.assignment.entityName === ENTITY_TYPE.IT_TASK && API_TASK_TYPE_MAPPING[this.modelSchema.taskableType]) {
			return `${API_TASK_TYPE_MAPPING[this.modelSchema.taskableType]}_task`;
		}
		return this.args.assignment.entityName;
	}

	get fieldsList() {
		return 'fields' in this.formSchema ? this.formSchema.fields : this.formSchema;
	}

	get closureStatus() {
		return getClosureStatusValuesByModule(this.args.assignment.entityName);
	}

	@computed('fieldsList')
	get formSchema() {
		let fields = this.moduleFieldsService[`${this.args.assignment.entityName}FormFields`];

		if (fields) {

			if (this.args.assignment.entityName === 'change' || this.args.assignment.entityName === 'ticket') {
				let options = {
					module: MODULE_CONFIG.module,
					defaultFieldMap: { ...WORKLOAD_FIELDS, ...TICKET_DETAILS_FIELDS_MAP },
					fieldConfig: TICKET_DETAILS_FIELD_CONFIG,
					hasEditPermission: true,
					shouldUsePosition: true,
					isAlert: false,
					workspaceId: this.args.assignment.workspaceId
				}

				let schema = fieldsBuilder(
					fields,
					this.intl,
					this.currentAccount,
					this.currentUser,
					this.agentsGroupsService,
					this.locationsService,
					NEW_ENTITY_FORM_CALLBACK.bind(null, options)
				);
				return schema;
			}
			else {
				return fields;
			}
		}
		if (this.args.assignment.entityName === ENTITY_TYPE.PROJECT_TASK) {
			return this.modelSchema.get('form.fields');
		}
		if (this.args.assignment.entityName === ENTITY_TYPE.IT_TASK && this.hasTaskBREnabled) {
			let taskableType = API_TASK_TYPE_MAPPING[this.modelSchema.taskableType];
			if (taskableType) {
				let fields = this.store.peekAll(`${taskableType}-task-field`).toArray();
				this.populateTaskFieldChoices(fields);
				return { fields: fields };
			}
		}
		return { fields: [] };
	}

	//!TODO move to reusable code
	get zoneOffset() {
		let agentId = this.modelSchema?.get(this.agentKey);
		if (agentId && agentId !== -1) {
			let isTask = this.args.assignment.entityName === 'project_task';
			let record = this.store.peekRecord(isTask ? 'user' : 'agent', agentId);
			return this.getTimezoneDetails(record['timeZone']);
		}
		return '';
	}

	get isLoading() {
		return this.fetchEntityModel.isRunning || this.initBusinessRules.isRunning || this.applyBusinessRulesToForm.isRunning;
	}

	get workspaceId() {
		return this.currentAccount.isMultiWorkspaceMode ? (this.args.assignment.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID) : null;
	}

	/**
	 * updates agent options based on the selected groups
	 * @param {string} updated value for groups
	 * @return {}
	*/
	setAgentOptions(value) {
		// incase group value been empty
		value = value && value !== '-1' ? parseInt(value) : null;

		let filterByWorkspaceId = this.args.assignment.workspaceId || !this.currentAccount.isMultiWorkspaceMode && PRIMARY_WORKSPACE_DISPLAY_ID;
		const restrictBusinessAgents = this.workspaces.getWorkspacePropertyById(this.args.assignment.workspaceId, 'isBizAgentsRestricted')
				|| BUSINESS_AGENT_RESTRICTED_MODULES.includes(this.args.assignment.entityName);

		this.agentOptions = recalculateAgentsByGroup(
			{ agentsGroups: this.agentsGroupsService, intl: this.intl, restrictBusinessAgents, module: this.args.assignment.entityName },
			value, 'value', true, filterByWorkspaceId
		);
	}

	populateTaskFieldChoices(fields) {
		const groupOptions = fetchGroups({ agentsGroups: this.agentsGroupsService }, this.args.assignment.workspaceId);
		const agentOptions = this.agentOptions;

		fields.forEach((field) => {
			if (field.name === 'group_id') {
				set(field, 'getChoices', groupOptions);
			} else if (field.name === 'owner_id') {
				set(field, 'getChoices', agentOptions);
			}
		});
	}

	/**
	 * adds required on closure fields to the requiredFieldsOnClose
	*/
	_addRequiredFieldsOnClosure() {
		const getClosureAndSuggestedFields = (field) => {
			if (this.isPCRTModule) {
				if (!field.required && field.requiredForClosure) {
					this.requiredFieldsOnClose.push(field.name);
				}
			}
		}
		parseFieldsRecursive(this.fieldsList, getClosureAndSuggestedFields);
	}

	/**
	 * Checks and sets the fields required iteratively
	*/
	_setClosureFields() {
		const setClosureReqdValueCallback = (field) => {
			if (field.requiredForClosure) {
				set(field, 'required', field.requiredForClosure);
			}
		};
		parseFieldsRecursive(this.fieldsList, setClosureReqdValueCallback);
	}

	executeBusinessRules(trigger) {
		this.brExecutor?.execute(this.formSchema, this.modelSchema, trigger);
	}

	constructor() {
		super(...arguments);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.modelSchema.rollbackAttributes();
		this.formFieldsRollback();
	}

	@task(function* () {
		if (this.args.assignment.entityName === 'task') {
			let currentTask = this.store.peekAll('task').filterBy('humanDisplayId', this.args.assignment.humanDisplayId)[0];
			if (!currentTask) {
				currentTask = this.args.assignment;
			}
			let moduleName = API_TASK_TYPE_MAPPING[currentTask.taskableType];

			yield defineCustomModel({
				fieldsModelName: `${moduleName}-task-field`,
				customModel: entityCustomField,
				queryParams: { include_deleted_choices: true }
			}, this.store);

			this.modelSchema = yield this.store.findRecord(this.args.assignment.entityName, this.args.assignment.id, {
				include: 'taskable',
				adapterOptions: {
					[`${moduleName}_id`]: currentTask.taskableDisplayId,
					moduleName
				}
			});
			this.setAgentOptions();
			if (this.hasTaskBREnabled) {
				this.initBusinessRules.perform();
			} else {
				//	remove this in `itsm_task_business_rule` cleanup.
				this.modelLoad = false;
			}
		}
		else if (this.args.assignment.entityName === 'project_task') {

			try {
				this.modelSchema = yield this.store.findRecord('issue', this.args.assignment.id, {
					reload: true,
					adapterOptions: {
						'project_id': this.args.assignment.humanDisplayId.split('-')[0],
					}
				});
			}
			catch {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
			this.modelSchema.get('project');
			this.modelLoad = false;
		}
		else {
			this.modelSchema = yield this.store.findRecord(this.args.assignment.entityName, this.args.assignment.displayId, { reload: true });
			this.setAgentOptions();
			this.initBusinessRules.perform();
		}
		this.args.updateModelSchema(this.modelSchema);
		this._addRequiredFieldsOnClosure();
	}).restartable() fetchEntityModel;

	@task(function* () {
		if (this.isBRSupportedEntity) {
			const prefix = customFieldNamePrefix[this.brModuleType];
			const brUrlParams = {
				moduleType: this.brModuleType,
				cfNamePrefix: (prefix ? prefix.formSchema : ''),
				formType: 'edit_form',
				workspaceId: this.currentAccount.isMultiWorkspaceMode ? this.workspaceId : null
			};
			if (this.args.assignment.entityName === ENTITY_TYPE.IT_TASK && this.hasTaskBREnabled) {
				brUrlParams.moduleId = this.modelSchema.id;
				brUrlParams.workspaceId = brUrlParams.workspaceId || PRIMARY_WORKSPACE_DISPLAY_ID;
			}
			const url = BUSINESS_RULES_URL(brUrlParams);
			if (!this.rulesResponse) {
				this.rulesResponse = yield this.fetch.request(url);
			}
			const services = {
				intl: this.intl,
				currentUserData: this.rulesResponse?.user || {},
				flashMessages: this.flashMessages,
				moduleFields: this.moduleFieldsService,
				currentAccount: this.currentAccount,
				currentUser: this.currentUser,
				currentEntity: deepCloneNestedObject(this.modelSchema),
				agentsGroups: this.agentsGroupsService,
				locationsService: this.locationsService
			},
				moduleConfig = {
					module: this.brModuleType,
					prefix
				},
				brConfig = { business_rules: this.rulesResponse.business_rules, services };

			// Provide field lookup for task fields (task fields not registered with moduleFieldsService)
			if (this.args.assignment.entityName === ENTITY_TYPE.IT_TASK && this.hasTaskBREnabled) {
				moduleConfig.getFormField = (fieldName) => {
					let taskableType = API_TASK_TYPE_MAPPING[this.modelSchema.taskableType];
					return this.store.peekAll(`${taskableType}-task-field`).findBy('name', fieldName);
				};
				moduleConfig.groupChoiceValuePath = 'value';
				moduleConfig.ownerChoiceValuePath = 'value';
			}
			this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
			this.modelSchema.business_rules = { data: this.rulesResponse.business_rules, services };
			this.modelSchema.brFieldStates = this.brExecutor.nonFormSchemaFields;
			this.modelSchema.brExecutor = this.brExecutor;
			this.modelSchema.brExecutor.formSchema = this.formSchema;
			this.brExecutor.setFieldActions(this.formSchema, this.fieldActions);
			later(this, () => {
				this.executeBusinessRules();
				this.brFormFields = this.brExecutor.formFields;
				this.modelLoad = false;
			}, 500);
		}
		else {
			this.modelLoad = false;
		}
	}).restartable() initBusinessRules;

	@task(function* () {
		if (this.isPCRTModule) {
			yield this.moduleFieldsService.fetchModuleFields.perform(this.args.assignment.entityName, null, this.workspaceId);
		} else if (ENTITY_TYPE.IT_TASK === this.args.assignment.entityName) {
			let entityType = this.workloadService.allowedEntities.filter((entity) => { return TCPR_MODULES.includes(entity) })[0];
			yield this.moduleFieldsService.fetchModuleFields.perform(entityType, null, this.workspaceId);
		}
		this.initBusinessRules.perform();
	}).restartable() applyBusinessRulesToForm;

	@action
	onBack() {
		this.modelSchema.rollbackAttributes();
		this.args.cancelEditAssignment();
	}

	@action
	onUpdate(model, property, value) {
		if (property === 'groupId' || property === 'group.id') {
			if (model.get(property) !== value) {
				this.resetAgentOption();
			}
			this.setAgentOptions(value);
		}
		if (property && value !== model.get(property)) {
			if (property === 'description') {
				value = !value.string ? value.string : value;
			}
			if (property === this.agentKey || property === 'groupId' || property === 'group.id') {
				value = value === '-1' ? null : value;
			}
			if (this.isBRSupportedEntity) {
				this.initBusinessRules.perform();
			}
			value = !value ? null : value;
			model.set(property, value);
			this.handleFormClosureRules(property, value);
			this.args.updateModelSchema(model);
		}
	}

	@action
	loadModel() {
		this.fetchEntityModel.perform();
		this.applyBusinessRulesToForm.perform();
	}

	@action
	handleFormClosureRules(property, value) {
		if (this.isPCRTModule && property === 'status') {
			if (Object.values(this.closureStatus).includes(parseInt(value))) {
				this._setClosureFields();
			}
			else {
				const resetFieldReqdValueCallback = (field) => {
					const canReset =
						this.requiredFieldsOnClose.includes(field.name) && field.required;
					canReset && set(field, 'required', false);
				};
				parseFieldsRecursive(
					this.fieldsList,
					resetFieldReqdValueCallback
				);
			}
		}
	}

	@action
	getTimezoneDetails(currentAgentTimezone) {
		return timeZone.find(zone => zone.value === currentAgentTimezone)?.name;
	}

	@action
	resetAgentOption() {
		let agentKey = this.modelSchema.get(this.agentKey) ? this.agentKey : 'agent';
		if (this.args.assignment.entityName === 'ticket') {
			agentKey = 'responderId';
		}
		if (this.modelSchema.get(this.agentKey)) {
			this.modelSchema.set(agentKey, null);
		}
	}

	@action
	isDisabled(field) {
		if(field.name === 'ticket_type' && this.modelSchema.type === MAJOR_INCIDENT) {
			return true;
		}
		let disabledState = false;
		let fieldName = field['name'] in this.groupAgentMapping ? this.groupAgentMapping[field.name] : field.name;
		let businessRuleSetField = this.brFormFields?.find(brField => brField.name === fieldName);
		if (fieldName == 'workspace_id' || (businessRuleSetField && !businessRuleSetField.editable)) {
			disabledState = true;
		}
		return disabledState || !this.args.assignment?.isEditable;
	}
	@action
	applyBusinessRules(fieldList, field, type) {
		let state = false;
		let modelField = field['name'];
		let formField;
		let fieldName = modelField in this.groupAgentMapping ? this.groupAgentMapping[field.name] : field.name;
		let businessRuleSetField = this.brFormFields?.find(brField => brField.name === fieldName);

		// Execute form fields rules when no business rules
		if (!this.brFormFields?.length) {
			formField = this.formSchema?.filter?.(formSchemaField => formSchemaField.name === modelField)[0]
			if (['agentId', 'ownerId', 'responderId', 'agent.id'].includes(field['name'])) {
				let agentField = this.formSchema?.find?.(formSchemaField => formSchemaField.name === 'agent')
				return state = agentField?.[type];
			}
			else if (['groupId', 'group.id', 'group_id'].includes(field['name'])) {
				let groupField = this.formSchema?.find?.(formSchemaField => formSchemaField.name === 'group')
				return state = groupField?.[type];
			}
			if (formField) {
				state = formField[type] ? formField[type] : false;
			}
		}

		if (businessRuleSetField) {
			state = businessRuleSetField[type] ? businessRuleSetField[type] : false;
		}
		if (!fieldList.includes(field.name) && !(modelField in this.groupAgentMapping)) {
			state = true;
		}
		return state;
	}

	@action
	formFieldsRollback() {
			const rollbackFields = (field) => {
				if('rollbackAttributes' in field){
					field.rollbackAttributes();
				}
			}
			parseFieldsRecursive(this.fieldsList, rollbackFields);
	}

}
