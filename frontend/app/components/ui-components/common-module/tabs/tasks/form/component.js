import Component from '@glimmer/component';
import translatePaths from 'freshservice/utils/translate-path-value';

import { A } from '@ember/array';
import { InvalidError, errorsHashToArray } from '@ember-data/adapter/error';
import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { camelize } from '@ember/string';
import { isPresent, isEmpty } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { sendEvent } from '@ember/object/events';
import { inject as service } from '@ember/service';
import { URL_REGEX } from 'freshservice/constants/app-constants';
import { validator, buildValidations } from 'ember-cp-validations';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes -- computed used for validations/options
import { action, set, setProperties, computed } from '@ember/object';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { focusOnErrorField, handleFormSubmitFailure, getFieldNameToHintComponentMap, setupFieldSchemaMap } from 'freshservice/utils/form-field-utils/common';
import {
	ENTITY_TYPE,
	PLANNED_EFFORT_REGEX,
	PLANNING_FIELDS,
} from 'freshservice/constants/workload';
import { getNoAgentMsg, TASKS, NEW_TASK_FORM_FIELDS, getFieldNameFromProperty } from 'freshservice/constants/common/tasks';
import { getFroalaEditorContent, deepCloneNestedObject } from 'freshservice/utils/common';
import { FORMULA_EVALUATION_URL, FORMULA_EXPRESSION_META, FORMULA_EXPRESSION_DETAILS_META } from 'freshservice/constants/service-requests/common';
import { FIELD_TYPE_MAP, FORMULA_EVALSERV_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';

import {
	excludeBusinessAgents,
	isITWorkspaceType,
	sortWorkspaces,
} from 'freshservice/utils/workspace';
import { BUSINESS_AGENT_RESTRICTED_MODULES } from 'freshservice/constants/modules';
import { WORKSPACE_STATES, TEMPLATE_TYPES, GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import extendForMSP from 'freshservice/decorators/extend-for-msp';
import { BUSINESS_RULES_URL, customFieldNamePrefix, getBRSupportedModules } from 'freshservice/constants/business-rule-executor';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';
import { TASK_MODEL_VALIDATORS } from 'freshservice/models/task';

const NOTIFY_NEVER = 0;
const TEXT_FIELDS_MAX_LENGTH = 255;

// This constant should be replaced with COMMON_FIELDS_VALIDATORS. Will be taken up as a cleanup later.
const TASK_FIELD_VALIDATORS = {
	'number-field': validator('number', {
		allowBlank: true,
		allowString: true,
		gte: Number.NEGATIVE_INFINITY,
		lte: Number.POSITIVE_INFINITY
	}),
	'url-field': validator('format', {
		messageKey: 'fs.validation.invalid_url_format',
		allowBlank: true,
		type: 'url',
		regex: URL_REGEX
	}),
	'checkbox-field': validator('inclusion', {
		messageKey: 'fs.validation.required',
		allowBlank: false,
		in: [true]
	}),
	'text-field': validator('length', {
		max: TEXT_FIELDS_MAX_LENGTH
	}),
	'richtext-field': validator('presence', {
		messageKey: 'fs.validation.required',
		ignoreBlank: true,
		presence: true,
		value(model, attribute) {
			let value =  model.get(attribute);
			if (value) return getFroalaEditorContent(value.toString());
			return value;
		}
	}),
	get default() {
		return validator('presence', {
			messageKey: 'fs.validation.required',
			presence: true,
			ignoreBlank: true
		});
	}
};

const FIELD_TYPES_TO_VALIDATE = ['number-field', 'url-field', 'text-field'];

export default class EntityDetailsTasksFormComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service workspaces;
	@service currentUser;
	@service agentsGroups;
	@service flashMessages;
	@service currentAccount;
	@service dateTimeFormats;
	@service nativeIntegration;
	@service('module-fields') moduleFieldsService;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;

	validationsJson = {};
	moduleTaskFields = null;
	currentDate = new Date();
	editForm = this.args.editForm;
	formModel = this.args.modelSchema;
	isTaskSequencingEnabled = this.args.isTaskSequencingEnabled;
	finishToStartDependency = this.args.finishToStartDependency;
	hasAnyIncompleteTasks = this.args.hasAnyIncompleteTasks;
	brModuleType = `${this.args.moduleName}_task`;
	formulaEvalservUrl = FORMULA_EVALUATION_URL.replace('{workspaceId}', this.currentAccount.currentWorkspaceId);
	taskFormId = `${this.args.moduleName}-task-form-${this.formModel?.id || 'new'}`;

	@tracked AGENT_OPTIONS;
	@tracked formSchema = null;
	@tracked isGoogleCalendarInstalled = false;
	@tracked brExecutor = null;
	@tracked fieldActions = {};
	@tracked fieldIdSchemaMap;
	@tracked fieldNameToHintComponentMap;

	hasBRSupport = this.currentAccount.hasFeature('business_rules') && getBRSupportedModules(this.currentAccount).includes(this.brModuleType);

	constructor() {
		super(...arguments);
		this.moduleTaskFields = this.store.peekAll(`${this.args.moduleName}-task-field`);
		if(this.currentAccount.isMultiWorkspaceMode) {
			if(!this.editForm) {
				set(this.formModel, 'workspaceId', this.args.parentModel.workspaceId);
			}
		}
		this.loadFormDependencies();
		this.handleGoogleCalendar();

		if (this.hasBRSupport) {
			this.initBusinessRules();
		}
	}

	@extendForMSP()
	isWorkspaceEditable() {
        return true;
    }

	get submitDisabled() {
		return !this.formModel.hasDirtyAttributes || this.handleSubmit.isRunning;
	}

	get accountFormattedDate() {
		return helpdeskDateFormats[this.currentAccount.dateFormat];
	}

	get isTwentyHourFormatted() {
		return this.currentUser.timeFormat === '24h';
	}

	get dateFieldOptions() {
		return {
			dateFormat: this.accountFormattedDate,
			allowClear: true,
			step: '00:15',
			twentyFourHrFormat: this.isTwentyHourFormatted
		}
	}

	get hideDueDate() {
		// hiding due date for edit task form if ola is paused for any status choice
		return (
			this.moduleFieldsService[`${this.args.moduleName}TaskFormFieldsMeta`]?.ola_enabled
			&& !this.editForm) || (this.editForm && this.args.isOlaPaused);
	}

	get dueDateForAddTask() {
		return this.args.dueDateForAddTask;
	}

	handleGoogleCalendar() {
		this.isGoogleCalendarInstalled = this.nativeIntegration?.isAppInstalled('google_calendar');

		if (this.isGoogleCalendarInstalled && !this.editForm) {
			this.formModel.addToGoogle = true;
		}
	}

	loadFormDependencies() {
		if (this.currentAccount.isMultiWorkspaceMode) {
			const allowedWorkspaceIds = this.currentUser.userData.privileged_workspaces[`manage_${this.args.moduleName}_tasks`] || [];
			this.WORKSPACE_OPTIONS = this.workspaces.allWorkspaces.filter(ws => (ws.state !== WORKSPACE_STATES.DRAFT || allowedWorkspaceIds.includes(+ws.id)));
		}
		this.getAllOptions();
		this.populateFormSchema();
		this.setValidations();
		this.prefillModel(this.formModel, this.editForm);
	}

	populateFormSchema() {
		let fields = this.moduleTaskFields.toArray();
		let additionalFieldOptions = {};

		fields.forEach((field) => {
			if (this.hasBRSupport) {
				// Reset BR-modifiable states to defaults
				set(field, 'hidden', false);
				set(field, 'editable', true);
			}

			additionalFieldOptions = { ...(field.custom ? NEW_TASK_FORM_FIELDS[field.domType] : NEW_TASK_FORM_FIELDS[field.name])};
			if (additionalFieldOptions) {
				additionalFieldOptions.fieldOptions = { ...field.fieldOptions, ...additionalFieldOptions.fieldOptions };
				translatePaths(additionalFieldOptions, this.intl);
				setProperties(field, additionalFieldOptions);
			}

			if (this.isTaskSequencingEnabled && field.name === 'status') {
				if (this.finishToStartDependency) {
					// When Finish to Start dependency is enabled:
					// 1. For new form, the status is not editable when it is 'Blocked'. (Happens when there are still some tasks to be completed or if inserting between blocked)
					// 2. For new form, when the status is not 'Blocked', it is editable but status cannot be changed to 'Blocked'. (Happens when there are no pending incomplete tasks)
					// 3. For edit form, the status is not editable if the current status is 'Blocked'.
					// 4. For edit form, the status is editable if the current status is not 'Blocked', but it cannot be changed to 'Blocked'.
					// For the 1st and 2nd cases, the logic whether to set status is set to "Blocked" or "Open" is inside `prefillModel` method
					if ((this.editForm && (this.formModel.status !== TASKS.TASK_STATUS.BLOCKED)) ||
						(!this.editForm && !this.shouldDefaultToBlocked())) {
						// Handles 2nd and 4th cases - OPEN
						let choicesWithBlockedRemoved = field.choices.filter(choice => Number(choice.id) !== TASKS.TASK_STATUS.BLOCKED);
						set(field, 'getChoices', choicesWithBlockedRemoved);
						set(field, 'editable', true);
					} else {
						// Handles 1st and 3rd cases - BLOCKED
						set(field, 'getChoices', field.choices);
						set(field, 'editable', false);
					}
				} else {
					//	Resetting when Finish to Start dependency is switched off.
					set(field, 'getChoices', field.choices);
					set(field, 'editable', true);
				}
			}

			if(field.name === 'due_date') {
				set(field, 'hidden', this.hideDueDate);
			}

			if(field.name === 'workspace_id') {
				set(field, 'editable', this.isWorkspaceEditable());
			}

			// updating required of a field dynamically based on form fields configuration.
			set(field, 'required', field.fieldOptions.required_for_create === 'true');
			this.populateValidations(field);
			this.loadFieldOptions(field);
		});

		this.fieldIdSchemaMap = setupFieldSchemaMap(fields) || {};

		this.formSchema = {
			name: 'task-new-or-edit-form',
			formOptions: {
				class: 'ember-form',
				allowRenderLikeSIC: false,
				formId: this.taskFormId,
				fieldIdSchemaMap: this.fieldIdSchemaMap,
				getFieldNameFromProperty,
				otherEntitySources: {}
			},
			fields: fields,
		}
		this.fieldNameToHintComponentMap = getFieldNameToHintComponentMap(this.formSchema.fields) || {};
	}

	setTaskFormulaFieldOptions(field) {
		field.fieldOptions ||= {};

		const isDateField = field.domType === 'date';
		const isDateOnly = field.fieldOptions?.date_only === true || field.fieldOptions?.date_only === 'true';
		const evalservTypeMap = { ...FORMULA_EVALSERV_TYPE_MAP, 1018: 'date_time' };

		const fieldType = isDateField
			? (isDateOnly ? 'date' : 'date_time_split')
			: (FIELD_TYPE_MAP[field.type] || field.domType || 'text');
		const evalservType = isDateField
			? (isDateOnly ? 'date' : 'date_time')
			: (evalservTypeMap[field.type] || 'text');

		setProperties(field, {
			editable: false,
			fieldType,
			evalservType
		});

		const formulaFieldOptions = {
			evalservUrl: this.formulaEvalservUrl,
			expressionMeta: FORMULA_EXPRESSION_META,
			expressionDetailsMeta: FORMULA_EXPRESSION_DETAILS_META,
			evalservTypeMap: evalservTypeMap
		};

		if (isDateField) {
			formulaFieldOptions.dateFormat = this.accountFormattedDate;
			if (!isDateOnly) {
				formulaFieldOptions.twentyFourHrFormat = this.isTwentyHourFormatted;
			}
		}

		setProperties(field.fieldOptions, formulaFieldOptions);
	}

	loadFieldOptions(field) {
		const optionForFieldIdentifier = {
			'group_id': this.GROUP_OPTIONS,
			'owner_id': this.AGENT_OPTIONS
		}

		if(this.currentAccount.isMultiWorkspaceMode) {
			optionForFieldIdentifier['workspace_id'] = this.WORKSPACE_OPTIONS;
			if(field.name === 'workspace_id') {
				sortWorkspaces(optionForFieldIdentifier['workspace_id'], this.currentAccount.workspaceOrderedIds);
			}
		}

		const fieldTypeIdentifier = {
			'power-select-field': (field) => {
				if(optionForFieldIdentifier[field.name]) {
					set(field, 'getChoices', optionForFieldIdentifier[field.name]);
				}
				if(field.name === 'status') {
					field.setProperties({
						searchEnabled: field.choices.length > 10,
						fieldOptions: {
							optionsComponent: 'ui-components/dropdown/options-component/choice-options-info',
							selectedItemComponent: "ui-components/dropdown/options-component/choice-deletion-info"
						}
					})
				}
			},
			'datetime-field': (field) => {
				setProperties(field.fieldOptions, {
					'allowClear': true,
					'dateFormat': this.accountFormattedDate
				});
			},
			'date-time-split-field': (field) => {
				let obj = { ...this.dateFieldOptions, ...field.fieldOptions };
				if(field.name === 'due_date') {
					obj['allowCreateOnBlur'] = true
				}
				setProperties(field, { fieldOptions: obj });
			},
			'formula-field': (field) => {
				this.setTaskFormulaFieldOptions(field);
			},
			'default': () => { return; }
		};
		(fieldTypeIdentifier[field.inputType] || fieldTypeIdentifier['default'])(field);
	}

	reloadGroupAndAgentOptions() {
		let groupField = this.formSchema.fields.findBy('name', 'group_id');
		let agentField = this.formSchema.fields.findBy('name', 'owner_id');

		this.getAllOptions();
		this.loadFieldOptions(groupField);
		this.loadFieldOptions(agentField);
		this.recalculateAgents();
	}

	populateValidations(field) {
		let key = field.custom ? `customField.${field.name}` : camelize(field.name);

		if(field.hidden) return;

		if (field.required || field.fieldOptions.required_for_closure === 'true') {
			let validationType = field.inputType === 'checkbox-field' ? 'checkbox-field' : 'default';

			if(field.inputType === 'textarea-field' && field.fieldOptions.richText) {
				validationType = 'richtext-field'
			}

			this.validationsJson[key] = TASK_FIELD_VALIDATORS[validationType];
			if(!field.required && field.fieldOptions.required_for_closure === 'true') {
				// eslint-disable-next-line ember/require-computed-property-dependencies -- model.status from args
				this.validationsJson[key].options.disabled = computed(`model.status`, function() {
					return this.model.status != TASKS.TASK_STATUS.CLOSED;
				});
			}
		}
		this.addFieldValidations(field, key, this.validationsJson);
	}

	addFieldValidations(field, key, validationsJson) {
		let fieldType = field.inputType;
		if (FIELD_TYPES_TO_VALIDATE.includes(fieldType)) {
			let fieldValidation = TASK_FIELD_VALIDATORS[fieldType];
			if (validationsJson[key]) {
				let validationArray = [validationsJson[key]];
				validationArray.push(fieldValidation)
				validationsJson[key] = validationArray;
			} else {
				validationsJson[key] = fieldValidation;
			}
		}
	}

	setValidations() {
		let Validations = buildValidations({ ...TASK_MODEL_VALIDATORS, ...this.validationsJson });
		this.formModel && this.formModel.reopen(Validations);
	}

	// Rebuild validations from current form schema (needed after BR changes field states)
	applyValidations() {
		this.validationsJson = {};
		
		// Rebuild validations from all fields
		this.formSchema.fields.forEach(field => {
			this.populateValidations(field);
		});
		
		// Reopen model with updated validations
		this.setValidations();
	}

	addPlannedFieldsValidation() {
		let planningFields = this.moduleTaskFields.toArray().filter(field => PLANNING_FIELDS.includes(field.name));
		let validations = {};
		planningFields.forEach(field => {
			let fieldName = camelize(field.name);
			if (field.required || field.fieldOptions.required_for_closure === 'true') {
				validations[fieldName] = TASK_FIELD_VALIDATORS['default'];
				if(!field.required && field.fieldOptions.required_for_closure === 'true') {
					// eslint-disable-next-line ember/require-computed-property-dependencies -- model.status from args
					validations[fieldName].options.disabled = computed(`model.status`, function() {
						return this.model.status != TASKS.TASK_STATUS.CLOSED;
					});
				}
			}

			if (isPresent(validations[fieldName])) {
				validations[fieldName] = [validations[fieldName]];
			} else {
				validations[fieldName] = [];
			}

			let dateValuesFilled = isPresent(this.formModel.plannedStartDate) && isPresent(this.formModel.plannedEndDate);
			if ((fieldName === 'plannedStartDate' || fieldName === 'plannedEndDate') && dateValuesFilled) {
				if (fieldName === 'plannedStartDate') {
					validations['plannedStartDate'].push(validator('iso-date', {
						before: this.formModel.plannedEndDate,
						precision: 'time'
					}))
				} else if (fieldName === 'plannedEndDate') {
					validations['plannedEndDate'].push(validator('iso-date', {
						after: this.formModel.plannedStartDate,
						precision: 'time'
					}))
				}
			}

			if (fieldName === 'plannedEffort') {
				validations['plannedEffort'].push(validator('format', {
					regex: PLANNED_EFFORT_REGEX,
					messageKey: 'fs.common.invalid_effort_format',
					allowBlank: true,
				}))
				validations[fieldName] = validations[fieldName].flat();
			}

			this.validationsJson[fieldName] = validations[fieldName];
		})
		this.setValidations();
	}

	@(task (function * (model) {
		if(this.currentAccount.hasFeature('workload_management')) {
			this.addPlannedFieldsValidation();
		}

		//It trigger the event which helps us to wrap editor content
		let froalaEditorElementById = document.getElementById('details-task-form-froala-editor');
		sendEvent(froalaEditorElementById, 'wrapFont');

		// Execute business rules validation before form submission
		if (this.brExecutor) {
			let hasValidationErrors = this.brExecutor.executeValidationRules(model);
			if (hasValidationErrors) {
				return;
			}
			this.applyValidations();
		}

		let { validations } = yield model.validate();
		if(validations.isValid && model.hasDirtyAttributes) {
			// Set BR field states (includes br_validation_excludes token)
			this.brExecutor?.setFieldStates(model);

			if (this.hasBRSupport && !this.editForm && isEmpty(model.description?.toString())) {
				// When description is cleared, set to undefined so backend doesn't receive empty string
				model.description = undefined;
			}

			let changedAttributes = model.changedAttributes();
			if (this.isTaskSequencingEnabled && ((this.editForm && this.finishToStartDependency && changedAttributes?.status) || this.args.modalTaskInsertParams)) {
				// When "Finish to Start" dependency is enabled, creating/updating task may trigger changes
				// in other tasks. Therefore, a different endpoint is called which returns all tasks. This can be
				// used to update the task list.
				let updatedTask = model.serialize(this.args.moduleName);
				let url = `${pluralize(this.args.moduleName)}/${this.args.parentModel.id}/tasks/update`;

				// Include reorder params - This happens when tasks are added in between existing tasks using the "Add a task below" button
				if (!this.editForm && this.args.modalTaskInsertParams) {
					updatedTask.reorder_params = this.args.modalTaskInsertParams.reorderParams;
				}

				// Unable to utilize model.save() as this endpoint is more of a bulk update endpoint,
				// returning a list of tasks instead of a single task. model.save() is designed to handle a
				// single model instance and doesn't expect a list.
				this.fetch.request(url, {
					method: 'PUT',
					body: {
						id: model.id ? Number(model.id) : null,
						...updatedTask,
						action: this.editForm ? 'update' : 'create'
					}
				}).then((response) => {
					document.querySelector(`${this.args.modalTriggerId}`)?.focus();
					this.args.afterSave(response);
				}).catch((errorResponse) => {
					let error = errorResponse?.errors ? new InvalidError(errorsHashToArray(errorResponse.errors)) : errorResponse;
					handleFormSubmitFailure(this.flashMessages, this.intl, error, this.args.formFieldsHash);
				});
				return;
			}

			yield model.save({
				adapterOptions: {
					[`${this.args.moduleName}_id`]: this.args.parentModel.id,
					moduleName: this.args.moduleName
				}
			}).then(() => {
				document.querySelector(`${this.args.modalTriggerId}`)?.focus();
				this.args.afterSave();
			}).catch((errorResponse) => {
				handleFormSubmitFailure(this.flashMessages, this.intl, errorResponse, this.args.formFieldsHash);
			});
		} else {
			run.later(() => focusOnErrorField());
		}
	}).drop()) handleSubmit;

	prefillModel(model, editAction) {
		if(editAction) {
			this.recalculateAgents();
			return;
		}

		if(!this.hideDueDate) {
			model.dueDate = this.dueDateForAddTask;
		}

		if (this.isTaskSequencingEnabled && this.finishToStartDependency && this.shouldDefaultToBlocked()) {
			// When using Finish to Start dependency, new tasks are set to 'Blocked' if there are incomplete tasks or when inserting between blocked tasks.
			model.status = TASKS.TASK_STATUS.BLOCKED;
		} else {
			model.status = TASKS.TASK_STATUS.OPEN;
		}
		model.notifyBefore = NOTIFY_NEVER;
	}

	shouldDefaultToBlocked() {
		if (this.args.modalTaskInsertParams && this.args.modalTaskInsertParams.isBetweenBlocked) {
			// New task insertion between existing blocked tasks.
			return true;
		} else if (!this.args.modalTaskInsertParams && this.hasAnyIncompleteTasks) {
			// Creating a new task (not inserting between) when there are incomplete tasks remaining.
			return true;
		}
		return false;
	}

	getAllOptions() {
		this.getGroupOptions();
		this.getAgentOptions();
	}

	getGroupOptions() {
		if(this.currentAccount.isMultiWorkspaceMode) {
			this.GROUP_OPTIONS = this.agentsGroups.getGroupObjectsByWorkspace(this.formModel.workspaceId);
		} else {
			this.GROUP_OPTIONS = this.store.peekAll('group').toArray().sortBy('name');
		}
	}

	getAgentOptions() {
		let agents;
		if(this.currentAccount.isMultiWorkspaceMode) {
			agents = this.agentsGroups.getAgentObjectsByWorkspace(this.formModel.workspaceId);
			// agents = A(agents).sortBy('name');
		} else {
			agents = this.store.peekAll('agent').toArray().sortBy('name');
		}
		agents = A(agents);
		this.AGENT_ALL_OPTIONS = A(agents.filterBy('deleted', false));
		this.setAgentOptions();
	}

	recalculateAgents() {
		if(this.formModel.groupId) {
			const filteredAgents = this.AGENT_ALL_OPTIONS.filter(agent => agent.memberOf?.includes(this.formModel.groupId));

			if(filteredAgents.length) {
				this.setAgentOptions(filteredAgents);
			} else {
				this.AGENT_OPTIONS = [getNoAgentMsg(this.intl)];
			}
		} else {
			this.setAgentOptions();
		}
		const agentDropdown = this.formSchema.fields.find(({name}) => name === 'owner_id');
		set(agentDropdown, 'getChoices', this.AGENT_OPTIONS);

		if (this.brExecutor) {
			this.executeBusinessRules();
		}
	}

	restrictBAForTicketTask() {
		if (this.args.moduleName !== ENTITY_TYPE.TICKET) return false;
		if (this.currentAccount.isMultiWorkspaceMode) {
			return isITWorkspaceType(
					this.workspaces.getWorkspaceObjectById(this.formModel.workspaceId) ||
					{});
		}
		return this.currentAccount.primaryWorkspaceTemplateType === TEMPLATE_TYPES.it;
	}

	setAgentOptions(filteredAgents = null) {
		let agents = filteredAgents !== null ? filteredAgents : this.AGENT_ALL_OPTIONS;
		/*
		** PCR - Always restrict business agents
		** Tickets - Restrict BA only for 'IT' workspace tasks
		*/
		if (BUSINESS_AGENT_RESTRICTED_MODULES.includes(this.args.moduleName) ||
				this.restrictBAForTicketTask()) {
			this.AGENT_OPTIONS = excludeBusinessAgents(agents);
		} else {
			this.AGENT_OPTIONS = agents;
		}
	}

	checkAndClearAgent(model) {
		const group = this.store.peekRecord('group', model.groupId);
		const agentDropdown = this.formSchema.fields.find(({name}) => name === 'owner_id');

		const isAgentInGroup = group.agentIds.includes(model.ownerId);
		const isAgentInChoices = A(agentDropdown.getChoices).mapBy('id').includes(String(model.ownerId));

		if(isAgentInGroup && isAgentInChoices) {
			return;
		} else {
			model.ownerId = null;
		}
	}

	rePopulateFormSchema(statusValue) {
		let fields = this.moduleTaskFields.toArray();
		fields.forEach(field => {
			// updating required of a field dynamically based on form fields configuration.
			if(+statusValue === TASKS.TASK_STATUS.CLOSED && field.fieldOptions.required_for_closure === 'true') {
				set(field, 'required', true);
			} else if(field.fieldOptions.required_for_create === 'false') {
				set(field, 'required', false);
			}
		});
		this.formSchema = {
			name: 'task-new-or-edit-form',
			formOptions: {
				class: 'ember-form',
				allowRenderLikeSIC: false,
				formId: this.taskFormId,
				fieldIdSchemaMap: this.fieldIdSchemaMap,
				getFieldNameFromProperty,
				otherEntitySources: {}
			},
			fields: fields,
		}
	}

	@action
	onClickCalendarCheckBox(targetElm) {
		this.formModel.addToGoogle = targetElm.target.checked
	}

	@action
	closeAction() {
		document.querySelector(`${this.args.modalTriggerId}`)?.focus();
		this.args.closeAction();
	}

	@action
	formFieldUpdate(model, prop, value) {
		const oldValue = model[prop];
		set(model, prop, value);

		if (this.brExecutor && oldValue !== value) {
			this.onFieldChange(model, prop, value);
		}
	}

	@action
	onFieldChange(model, prop, value) {
		const fieldValueUpdate = {
			'workspaceId': () => {
				model[prop] = parseInt(value);
				this.onFieldChange(model, 'groupId', null);
				this.onFieldChange(model, 'ownerId', null);
				this.reloadGroupAndAgentOptions();
			},
			'groupId': () => {
				value = value ? parseInt(value) : null;
				model[prop] = value;
				if(value) {
					this.checkAndClearAgent(model);
				}
				run.next(() => this.recalculateAgents());
			},
			'ownerId': () => {
				model[prop] = value ? parseInt(value) : null;
			},
			'status': () => {
				model[prop] = value;
				this.rePopulateFormSchema(value);
			},
			'default': () => {
				model[prop] = value;
			}
		};
		(fieldValueUpdate[prop] || fieldValueUpdate['default'])();

		// Execute business rules after field change
		if (this.brExecutor) {
			this.executeBusinessRules(prop);
		}
	}

	initBusinessRules() {
		let url = BUSINESS_RULES_URL({
			moduleType: this.brModuleType,
			cfNamePrefix: customFieldNamePrefix[this.brModuleType].formSchema,
			workspaceId: this.currentAccount.isMultiWorkspaceMode ? (this.args.parentModel.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID) : PRIMARY_WORKSPACE_DISPLAY_ID,
			formType: this.editForm ? 'edit_form' : 'new_form',
			moduleId: this.editForm ? this.formModel.id : ''
		});

		return this.fetch.request(url).then((res) => {
			if (!res?.business_rules?.length) return;

			const services = {
				intl: this.intl,
				currentUserData: res?.user || {},
				flashMessages: this.flashMessages,
				moduleFields: this.moduleFieldsService,
				currentAccount: this.currentAccount,
				currentUser: this.currentUser,
				agentsGroups: this.agentsGroups,
				workspaces: this.workspaces,
				workspaceData: res?.workspace || {},
				currentEntity: deepCloneNestedObject(this.formModel.toJSON())
			};

			const moduleConfig = {
				module: this.brModuleType,
				prefix: customFieldNamePrefix[this.brModuleType],
				isBrEditForm: this.editForm,
				// Provide field lookup for task fields (task fields not registered with moduleFieldsService)
				// Used as fallback in ActionProcessor when moduleFields.getFormField returns null
				getFormField: (fieldName) => this.moduleTaskFields.findBy('name', fieldName),
				// Fetch workspace choices from original source for BR set/remove options
				fetchWorkspaces: () => (this.WORKSPACE_OPTIONS || []).map(ws => ({ id: ws.id, ...deepCloneNestedObject(ws) }))
			};

			const brConfig = { business_rules: res.business_rules, services };

			this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
			this.brExecutor.setFieldActions(this.formSchema, this.fieldActions);
			this.executeBusinessRules();
		});
	}

	executeBusinessRules(trigger) {
		this.brExecutor?.execute(this.formSchema, this.formModel, trigger);
	}

	@action
	onFocusIn() {
		this.ctrlEnterService.initialize({
			container: '.task-modal',
			submitBtnSelector: '.task-update'
		});
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.ctrlEnterService.unInitialize();
	}

}
