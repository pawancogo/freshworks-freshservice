import Component from '@glimmer/component';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import populateValidations from 'freshservice/utils/populate-validations';
import constructBusinessRuleErrorMessage from 'freshservice/utils/handle-business-rule-errors';

import { later } from '@ember/runloop';
import { isEmpty } from '@ember/utils';
import { task } from 'ember-concurrency';
import { camelize } from '@ember/string';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { buildValidations, validator } from 'ember-cp-validations';
import { API_TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { COMMON_FIELDS_VALIDATORS } from 'freshservice/constants/common/validator';
import { TICKET_DETAILS_FIELDS_MAP } from 'freshservice/constants/tickets/ticket-property';
import { processSectionFieldsValidation } from 'freshservice/utils/form-field-utils/section-fields';
import { NEW_ENTITY_FORM_CALLBACK } from 'freshservice/constants/common/form-callbacks/new-entity';
import { TICKET_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/ticket';
import { processNestedFieldValidations } from 'freshservice/utils/form-field-utils/nested-field-validations';
import { ENTITY_TYPE, PLANNED_EFFORT_REGEX, AGENT_MAPPING, ISSUE_FORM_MAPPING, entityLabelTranslation, WORKLOAD_FIELDS } from 'freshservice/constants/workload';


export default class ModuleWorkloadsWorkloadFormActionComponent extends Component {
	errorMapping = {
		group: 'mandatory_group_field',
		agent: 'mandatory_agent_field',
		agent_id: 'invalid_agent',
		group_id: 'invalid_group',
		agent_group: 'invalid_agent_group'
	};

	@service intl;
	@service fetch;
	@service store;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service locationsService;
	@service('workload') workloadService;
	@service('module-fields') moduleFieldsService;
	@service('agents-groups') agentsGroupsService;

	@tracked highlightCard;
	@tracked currentModelSchema;
	@tracked entityForms = {
		'ticket': '',
		'problem': '',
		'change': '',
		'release': ''
	}
	@tracked assignmentToBeEdited = null;
	@tracked validationFailures;

	//Unreliable code. To be revamped : https://freshworks.freshrelease.com/ws/FS/tasks/FS-128146
	get moduleFieldsServiceIsRunning() {
		return this.moduleFieldsService.isRunning;
	}

	get formFields() {
		let fields = this.moduleFieldsService[`${this.assignmentToBeEdited.entityName}FormFields`];

		if (fields) {
			if (this.assignmentToBeEdited.entityName !== ENTITY_TYPE.PROJECT_TASK) {
				let options = {
					module: MODULE_CONFIG.module,
					defaultFieldMap: { ...WORKLOAD_FIELDS, ...TICKET_DETAILS_FIELDS_MAP },
					fieldConfig: TICKET_DETAILS_FIELD_CONFIG,
					hasEditPermission: true,
					shouldUsePosition: true,
					isAlert: false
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
				return schema.fields;
			}
			else {
				return fields;
			}
		}
		if (this.assignmentToBeEdited.entityName === ENTITY_TYPE.PROJECT_TASK) {
			return this.currentModelSchema.get('form.fields');
		}
		return [];
	}

	// validate edit form fields
	@task(function* () {
		let validationsJSON;
		validationsJSON = populateValidations(this.currentModelSchema.brExecutor ? this.currentModelSchema.brExecutor.formFields : this.formFields, {
			camelize: true,
			customValidator: COMMON_FIELDS_VALIDATORS,
			disableCamelizeForCustomFields: true
		});
		let validationsJson = validationsJSON;
		if (this.assignmentToBeEdited.entityName === ENTITY_TYPE.TICKET) {
			let sectionValidations = processSectionFieldsValidation(
				validationsJSON,
				this.currentModelSchema,
				this.moduleFieldsService[`${this.assignmentToBeEdited.entityName}FormFields`]
			);
			validationsJson = sectionValidations.validationsJson;
		}

		validationsJSON = validationsJson;
		validationsJSON = processNestedFieldValidations(validationsJSON, this.currentModelSchema, this.currentModelSchema.brExecutor ? this.currentModelSchema.brExecutor.formFields : this.formFields, {
			camelize: true,
			disableCamelizeForCustomFields: true
		});
		this.appendAdditionalValidations(validationsJSON);
		this.handleAgentGroupRelationshipValidation(validationsJSON)
		this.mapIssueValidations(validationsJSON);
		if (this.assignmentToBeEdited.entityName === ENTITY_TYPE['PROJECT_TASK']) {
			this.handleCustomFieldsValidation(validationsJSON);
		}
		if (this.assignmentToBeEdited.entityName === ENTITY_TYPE.CHANGE) {
			set(this.currentModelSchema, 'responderId', this.currentModelSchema.agentId);
		}
		this.currentModelSchema.reopen(buildValidations(validationsJSON));
		let { validations } = yield this.currentModelSchema.validate();
		this.validationFailures = validations.errors;
		if (validations.isValid) {
			this.saveCTModel();
		}
		else {
			this.flashMessages.danger(
				this.intl.t('fs.workload.assignment.mandatory_field_missing', {
					entity: `${entityLabelTranslation(this.assignmentToBeEdited.entityName, this.intl)}`
				}));
		}
	}).restartable() validateModel;

	@task(function* (payload) {
		try {
			yield this.fetch.request(`workload/event-callback`, { method: 'POST', body: payload }, false);
			this.onAfterSave();
			this.flashMessages.success(this.intl.t('fs.applications.list.update_success'));
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable() syncIssue;

	@action
	loadEditForm(assignment) {
		this.assignmentToBeEdited = assignment;
	}

	@action
	formLoader(entityType) {
		return this.moduleFieldsService.fetchModuleFields.perform(entityType);
	}

	@action
	loadEntityForm(entityType) {
		if (entityType in this.entityForms && isEmpty(this.entityForms[entityType])) {
			this.entityForms[entityType] = this.formLoader(entityType);
		}
	}

	@action
	appendAdditionalValidations(validationJSON) {
		if ('agent' in validationJSON) {
			(validationJSON[AGENT_MAPPING[this.assignmentToBeEdited.entityName]['agentId']] = [{ ...validationJSON['agent'], attribute: AGENT_MAPPING[this.assignmentToBeEdited.entityName]['agentId'] }]);
			delete validationJSON.agent;
		}
		if ('group' in validationJSON) {
			validationJSON[AGENT_MAPPING[this.assignmentToBeEdited.entityName]['groupId']] = [{ ...validationJSON['group'], attribute: AGENT_MAPPING[this.assignmentToBeEdited.entityName]['groupId'] }]
			delete validationJSON.group;
		}
		if ('plannedEffort' in validationJSON) {
			validationJSON['plannedEffort'] = this.handleEffortTypes(validationJSON['plannedEffort']);
		}
		else {
			validationJSON['plannedEffort'] = [validator('format', {
				regex: PLANNED_EFFORT_REGEX,
				messageKey: 'fs.common.invalid_effort_format',
				allowBlank: true,
			})]
		}
	}
	@action
	handleAgentGroupRelationshipValidation(validationJSON) {
		if (this.assignmentToBeEdited.entityName === ENTITY_TYPE.RELEASE || this.assignmentToBeEdited.entityName === ENTITY_TYPE.PROBLEM) {
			if ('responderId' in validationJSON) {
				(validationJSON[AGENT_MAPPING[this.assignmentToBeEdited.entityName]['agentId']] = [{ ...validationJSON['responderId'], attribute: AGENT_MAPPING[this.assignmentToBeEdited.entityName]['agentId'] }]);
				delete validationJSON.responderId;
			}

		}
		if (this.assignmentToBeEdited.entityName === ENTITY_TYPE.RELEASE) {
			if ('groupId' in validationJSON) {
				validationJSON[AGENT_MAPPING[this.assignmentToBeEdited.entityName]['groupId']] = [{ ...validationJSON['groupId'], attribute: AGENT_MAPPING[this.assignmentToBeEdited.entityName]['groupId'] }]
				delete validationJSON.groupId;
			}
		}
	}

	@action
	mapIssueValidations(validationsJSON) {
		if (this.assignmentToBeEdited.entityName === ENTITY_TYPE['PROJECT_TASK']) {
			/* eslint-disable no-unused-vars */
			for (let validation in validationsJSON) {
				if (validation in ISSUE_FORM_MAPPING) {
					validationsJSON[ISSUE_FORM_MAPPING[validation]] = validationsJSON[validation];
					delete validationsJSON[validation];
				}
			}
		}
	}

	@action
	handleCustomFieldsValidation(validationsJSON) {
		/* eslint-disable no-unused-vars */
		for (let field in this.currentModelSchema['customField']) {
			if (camelize(field) in validationsJSON) {
				validationsJSON[`${'customField'}.${field}`] = validationsJSON[camelize(field)];
				delete validationsJSON[camelize(field)];
			}
			else if (camelize(`cf_${field}`) in validationsJSON) {
				validationsJSON[`${'customField'}.${field}`] = validationsJSON[camelize(`cf_${field}`)];
				delete validationsJSON[camelize(`cf_${field}`)];
			}
		}
	}

	@action
	updateModelSchema(modelSchema) {
		this.currentModelSchema = modelSchema;
	}

	/**
	 * convert the error field
	 * @param {string} fieldName field name which has to displayed to user
	 * @return {}
	*/
	@action
	convertLabel(label) {
		if (label.includes('fs.')) {
			return this.intl.t(label);
		}
		return label;
	}

	/**
	 * handles planned effort validations
	 * @param {[] || {}} plannedEffort - array or object
	 * @return {}
	*/
	@action
	handleEffortTypes(plannedEffort) {
		const regexValidator = validator('format', {
			regex: PLANNED_EFFORT_REGEX,
			messageKey: 'fs.common.invalid_effort_format',
			allowBlank: true,
		})
		return [plannedEffort, regexValidator].flat();
	}

	/**
	 * captures the error response and shows appropriate error message
	 * @param {object} errorResponse The error response while saving the model
	 * @return {}
	*/
	@action
	handleErrorMessages(errorResponse, formFields) {
		let error = errorResponse?.errors?.[0]?.detail;
		let errorMsg;
		this.flashMessages.clearMessages();
		if (error?.code === 'violated_business_rules') {
			let messageKey = constructBusinessRuleErrorMessage(errorResponse.errors[0].detail, this.intl);
			this.flashMessages.danger(messageKey);
			return;
		}
		else if (error.message) {
			let field = formFields?.find(field => field.name === error.field);
			if (!field && error.field === 'group_id' || error.field === 'responder_id') {
				let errorField = error.field === 'group_id' ? 'group' : 'agent';
				field = formFields?.find(field => field.name === errorField);
			} else if(error.field === 'status' && error.code === 'invalid_value') {
				errorMsg = this.intl.t('fs.errors.deleted_status')
			}
			if(!errorMsg) {
				errorMsg = field ? `${this.convertLabel(field.label)} - ` : '';
				errorMsg += `${error.message}`;
			}
			this.flashMessages.danger(errorMsg);
		}
		else {
			if (errorResponse?.errors?.[0]?.status === HTTP_STATUS_CODES.Forbidden.toString()) {
				this.flashMessages.danger(this.intl.t('fs.tickets.errors.invalid_privilege'));
			} else {
				let messageKey = null;
				messageKey = this.errorMapping[error?.field] ? `fs.tickets.errors.${this.errorMapping[error?.field]}` : 'fs.errors.something_went_wrong';
				this.flashMessages.danger(this.intl.t(messageKey));
			}
		}
	}

	@action
	onCancelEditAssignment(didSave) {
		this.highlightCard = didSave ? '' : this.assignmentToBeEdited.humanDisplayId;
		this.validationFailures = null;
		this.assignmentToBeEdited = null;
	}

	@action
	handleSubmit() {
		if (this.assignmentToBeEdited.entityName === 'task') {
			if (this.workloadService.isWorkloadEnabled) {
				this.currentModelSchema['syncWlm'] = new Boolean(true);
			}
			if (this.currentModelSchema.brExecutor) {
				later(this, () => {
					this.validateModel.perform();
				}, 500);
				return;
			}
			this.saveTaskModel();
		}
		else {
			let wlmKey = this.assignmentToBeEdited.entityName === ENTITY_TYPE.PROJECT_TASK ? 'skipResourceCalendarSync' : 'syncWlm';
			if (this.workloadService.isWorkloadEnabled) {
				this.currentModelSchema[wlmKey] = new Boolean(this.assignmentToBeEdited.entityName !== ENTITY_TYPE.PROJECT_TASK);
			}
			// Added this to prevent submission without mandatory check when planned effort is typed and submitted directly without outside click
			later(this, () => {
				this.validateModel.perform();
			}, 500);
		}
	}

	@action
	saveTaskModel() {
		let moduleName = API_TASK_TYPE_MAPPING[this.currentModelSchema.taskableType];
		this.currentModelSchema.save({
			adapterOptions: {
				[`${moduleName}_id`]: this.currentModelSchema.taskableDisplayId,
				moduleName
			}
		}).then(() => {
			this.flashMessages.success(this.intl.t('fs.applications.list.update_success'));
			this.onAfterSave();
		}, (err) => {
			this.handleErrorMessages(err);
		});
	}

	@action
	saveCTModel() {
		if (this.assignmentToBeEdited.entityName === 'task') {
			this.saveTaskModel();
			return;
		}
		if (this.currentModelSchema.get('agent') === false) {
			this.currentModelSchema.set('agent', null);
		}
		this.currentModelSchema.save().then((response) => {
			if (this.assignmentToBeEdited.entityName === ENTITY_TYPE.PROJECT_TASK && this.workloadService.isWorkloadEnabled) {
				this.syncIssue.perform(this.workloadService.constructEventCallbackPayload(response));
			} else {
				this.onAfterSave();
				this.flashMessages.success(this.intl.t('fs.applications.list.update_success'));
			}
		}, () => {
			// Moving towards the generic message that has to be shown in workload module
			this.flashMessages.danger(
				this.intl.t('fs.workload.assignment.mandatory_field_missing', {
					entity: `${entityLabelTranslation(this.assignmentToBeEdited.entityName, this.intl)}`
				}));
		});
	}

	/**
	 * action to be overriden in the extended component
	 */
	@action
	onAfterSave() { }
}
