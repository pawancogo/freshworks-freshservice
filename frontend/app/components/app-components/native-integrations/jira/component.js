import Component from '@glimmer/component';
import { attr } from '@ember-data/model';
import { action, set, get } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { singularize, pluralize } from 'ember-inflector';
import { buildValidations, validator } from 'ember-cp-validations';

import populateValidations from 'freshservice/utils/populate-validations';
import translatePaths from 'freshservice/utils/translate-path-value';
import { EMBER_MODULE_URLS } from 'freshservice/utils/common';
import TimeUtil from 'freshservice/utils/time-util';

import {
	appOptions, fieldsData, JIRA_FORM_SCHEMA, URL_END_POINTS,
	DATA_TYPE, TIME_TRACKING_FIELD, LOCAL_ISSUE_DATA, NON_MANDATORY_FIELDS, SUPPORTED_SCHEMA_TYPES
} from 'freshservice/constants/mkp-integrations/jira';

const APP_NAME = 'jira';
const TEXT_FIELD_MAX_CHAR_LENGTH = 255;
const TEXT_AREA_FIELD_MAX_CHAR_LENGTH = 32767;
const PROJECT = 'project';
const ISSUE_TYPE = 'issuetype';
const MODULE_ID = {
	'tickets': 1,
	'problems': 2,
	'changes': 3,
	'releases': 4
};
const INTEGRATABLE_TYPES = {
	'tickets': 'issue-tracking-ticket',
	'problems': 'issue-tracking-problem',
	'changes': 'issue-tracking-change',
	'releases': 'issue-tracking-release'
};
const PUBLIC_URL = false;

export default class NativeIntegrations extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service moment;
	@service cookies;
	@service flashMessages;
	@service currentAccount;
	@service('native-integration') integrationProxy;

	@tracked moduleLocation = null;
	@tracked linkJiraIssueModal = false;
	@tracked formFieldValues = {};
	@tracked jiraFormErrors = {};
	@tracked isCreateNewIssue = true;
	@tracked customFields = null;
	@tracked jiraFormModel = {};
	@tracked jiraIssueObject = null;
	@tracked jiraIssueMissingInJira = false;
	@tracked createdOnDate = null;
	@tracked jiraSchema = null;
	@tracked fieldObj = {};
	@tracked isUserObjectMigrated = false;
	@tracked jiraModel = this.store.createRecord('integrations/jira', {});

	options = {
		'app_name': appOptions.app_name,
		'use_server_password': true,
		'auth_type': appOptions.auth_type
	};
	customSchemaCache = {};
	widgetData = null;
	domainName = "";
	fieldActions = {
		customSearch : {
			search: this.onSearchAssignee
		}
	};
	module = pluralize(this.args.module);
	moduleSingular = singularize(this.module);
	modalTriggerId = '.jira-no-issue-linked .link-jira-button'; // 'Link Issue' btn

	get model() {
		return this.args.model;
	}

	get moduleId() {
		return MODULE_ID[this.module];
	}

	get integratableType() {
		return INTEGRATABLE_TYPES[this.module];
	}

	// Jira requires module entity's actual id from db, instead of just display_id (id)
	get integratableId() {
		const entityId = `${this.moduleSingular}Id`; 					// Ex: problemId
		return this.moduleSingular === 'ticket' ? this.model?.stats?.ticket_id : this.model?.[entityId];
	}

	get issueCreationPayload() {
		return {
			local_integratable_id: this.integratableId,
			local_integratable_type: this.integratableType,
			localIssue_data: this.localIssueData
		};
	}

	get modulePath() {
		return EMBER_MODULE_URLS[this.module];
	}

	constructor() {
		super(...arguments);

		this.getJiraIssue();
		this.moduleLocation = this.args.moduleLocation; // To be used for PCR modules.
		this.jiraSchema = JIRA_FORM_SCHEMA;

		// LOCAL_ISSUE_DATA = `#{humanDisplayId} (https://{domain}/{modulePath}/{id}) - {subject}`;
		this.localIssueData = this.intl.formatMessage(LOCAL_ISSUE_DATA, {
			id: this.model.id,
			humanDisplayId: this.model.humanDisplayId,
			domain: this.currentAccount.full_domain,
			modulePath: this.modulePath,
			subject: this.model.subject
		});
	}

	toggleSidebar() {
		this.linkJiraIssueModal = !this.linkJiraIssueModal;
	}

	async makeProxyRequest(payload, options){
		try {
			let response = await this.integrationProxy.proxyRequest(options, payload);
			return response;
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	async getJiraIssue(){
		let resources;
		try {
			resources = await this.integrationProxy.getIntegratedResourcesData(
				APP_NAME, this.moduleId, this.model.id
			);

			set(this, 'widgetData', resources.widget_data);
			let configs = resources.widget_data?.app_info?.configs;
			set(this, 'domainName', configs?.domain);
			set(this, 'onPrem', configs?.on_prem)

			let intResource = resources.widget_data?.app_info?.integrated_resources;

			if(intResource == undefined || intResource[0] == undefined || intResource.length === 0){
				return;
			}

			let jsonData = await this.getIssueData(intResource[0]["remote_integratable_id"]);

			//When issue is deleted from JIRA but still linked in Freshservice, JIRA returns an error message which we are showing in the widget.
			if (jsonData?.errorMessages?.length > 0) {
				set(this, 'jiraIssueMissingInJira', true);
				set(this, 'jiraIssueObject', { key: intResource[0].remote_integratable_id });
				return;
			}
			set(this, 'jiraIssueMissingInJira', false);
			set(this, 'jiraIssueObject', jsonData);

			let createdOn = TimeUtil.formatDate(this.jiraIssueObject.fields.created,"MMMM DD yyyy", this.moment);
			set(this, 'createdOnDate', createdOn);

		} catch(e) {
			return;
		}
	}

	@action
	async linkJiraIssue(){
		try {
			this.toggleSidebar();

			let projectResponse = await this.fetchJiraProjectIssues.perform();
			set(this.formFieldValues, 'projects', projectResponse.res_projects);

			// The following scenario happens when the user doesn't have access to projects. Upgrade from classic JIRA.
			if ( projectResponse.res_projects.length <= 0 ){
				this.flashMessages.danger(this.intl.t('fs.integrations.jira.no_projects_found'));
				return;
			}

			let projectId = this.cookies.read('jira_project_id');

			if(projectId) {
				let projectObj = projectResponse.res_projects.find(project => project.id === projectId);
				set(this.jiraModel, 'project', projectObj);
			} else {
				set(this.jiraModel, 'project', projectResponse.res_projects[0]);

				if(projectResponse.res_projects[0]) {
					this.cookies.write('jira_project_id', projectResponse.res_projects[0].id, { path: '/' });
				}
			}

			await this.populateIssues(this.jiraModel.project?.key, true); //Only on initialization
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	async populateIssues(key, readCookiesOnInit){
		try {
			let fetchProjectsList = Object.assign({}, URL_END_POINTS.fetchProjectsList);

			fetchProjectsList.required_keys = { project_key: key };

			let issueResponse = await this.makeProxyRequest(fetchProjectsList, this.options);
			if(issueResponse === undefined){
				return;
			}

			let responseText = JSON.parse(issueResponse.text);
			let issueTypes = responseText.issueTypes;

			// We are propagating the error from JIRA.
			if (issueTypes === undefined){
				if(responseText.errorMessages){
					this.flashMessages.danger(responseText.errorMessages);
				}
				return;
			}
			set(this.formFieldValues, 'issueTypes', this.removeSubTask(issueTypes));

			let issueId = this.cookies.read('jira_type_id');
			if(issueId && readCookiesOnInit) {
				let issueObj = this.formFieldValues.issueTypes.find(issue => issue.id == issueId)
				set(this.jiraModel, 'issuetype', issueObj);
			} else {
				set(this.jiraModel, 'issuetype', this.formFieldValues.issueTypes[0]);

				if (this.formFieldValues.issueTypes[0]) {
					this.cookies.write('jira_type_id', this.formFieldValues.issueTypes[0].id, { path: '/' });
				}
			}

			await this.fetchIssueMeta.perform();
		}
		catch(err){
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	// Removing type Sub-task to maintain parity between classic integration.
	removeSubTask(issueTypesArray){
		return issueTypesArray.filter((issue) => !issue.subtask);
	}

	@action
	async getIssueData(issue){
		let fetchIssueEndPoint =  Object.assign({}, URL_END_POINTS.fetchIssue);
		fetchIssueEndPoint.required_keys = { issue_id: issue}
		let issueResponse = await this.makeProxyRequest(fetchIssueEndPoint, this.options);
		if(issueResponse === undefined){
			return;
		}
		return JSON.parse(issueResponse.text);
	}

	@(task(function* () {
		try {
			this.formFieldValues.fields = {}
			let options = this.options;
			options['encode_url'] = false;
			let fetchFieldsOfIssue = this.onPrem ? Object.assign({}, URL_END_POINTS.fetchOnPremFieldsOfIssue) : Object.assign({}, URL_END_POINTS.fetchCloudFieldsOfIssue);
			fetchFieldsOfIssue.required_keys = {project_id: this.jiraModel.project.id, issue_type_id: this.jiraModel.issuetype.id};

			let issueResponse = yield this.makeProxyRequest(fetchFieldsOfIssue, options);
			if(issueResponse === undefined){
				return;
			}
			let issueTypeFields = this.onPrem ? JSON.parse(issueResponse.text)?.projects[0]?.issuetypes[0] : JSON.parse(issueResponse.text);
			set(this.formFieldValues, 'fields', issueTypeFields.fields);

			this.customFields = {};
			this.fieldObj = {};
			this.jiraModelClone = this.store.createRecord('integrations/jira', {});
			this.cloneJiraModel();

			this.customFields = this.constructCustomFormFields(issueTypeFields.fields);
			set(this.jiraSchema, 'fields', this.customFields);
			this.jiraModel.reopen(this.fieldObj);
			this.setValidations();

			this.setModelDefaults();
		}
		catch(err){
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable()) fetchIssueMeta;

	//Build and Set Model -- Start
	cloneJiraModel(){
		this.jiraModelClone.project = this.jiraModel.project;
		this.jiraModelClone.issuetype = this.jiraModel.issuetype;
		this.jiraModel = this.jiraModelClone;
	}

	defineFields(field) {
		let dataType = DATA_TYPE[field.inputType] ? DATA_TYPE[field.inputType] : 'string';
		this.fieldObj[field.name] = attr(dataType);
	}

		// TODO: Move this push logic to populate validations,
	// and send the form specific validations as third argument for populate validations
	checkAndPushAdditionalValidationsForField(validationsJSON, fieldName, additionalValidations) {
		validationsJSON[fieldName] = validationsJSON[fieldName] || [];
		validationsJSON[fieldName] = Array.isArray(validationsJSON[fieldName]) ? validationsJSON[fieldName] : [validationsJSON[fieldName]];
		validationsJSON[fieldName].push(...(Array.isArray(additionalValidations) ? additionalValidations : [additionalValidations]));	
	}

	setValidations(){
		let validationsJson = populateValidations(this.jiraSchema.fields);		
		const fieldsArray = this.jiraSchema.fields;
		const MAX_LENGTH_FOR_DEFAULT_FIELDS = {
			summary: TEXT_FIELD_MAX_CHAR_LENGTH,
			description: TEXT_AREA_FIELD_MAX_CHAR_LENGTH,
			environment: TEXT_AREA_FIELD_MAX_CHAR_LENGTH
		};
		fieldsArray.forEach(field => {
			if (field.inputType === "text-field") {
				let maxCharLength = null;
				if (field.customInputType) {
					maxCharLength = field.customInputType.endsWith('textfield') ? TEXT_FIELD_MAX_CHAR_LENGTH 
						: (field.customInputType.endsWith('textarea') ? TEXT_AREA_FIELD_MAX_CHAR_LENGTH : null);
				} else {
					maxCharLength = MAX_LENGTH_FOR_DEFAULT_FIELDS[field.name]
				}

				if (maxCharLength) {
					// Adding validation rule for maximum length for buildValidations
					const maxLengthValidation = validator('length', {
						attributeName: field.name,
						max: maxCharLength
					})
					
					// Adding maxLengthValidation to validationsJson for the current field
					this.checkAndPushAdditionalValidationsForField(validationsJson, field.name, maxLengthValidation);
				}
		 }
		});
		let Validations = buildValidations(validationsJson);
		this.jiraModel.reopen(Validations);
	}
	
	setModelDefaults() {
		this.jiraSchema.fields.forEach((fieldSchema) => {
			if (fieldSchema.name === 'summary') {
				set(this.jiraModel, 'summary', this.model.subject );
				return;
			}
			if(fieldSchema.name == 'timetracking') {
				set(this.jiraModel, 'timetracking', {});
			}
			if(fieldSchema.inputType == 'power-select-field'){
				if(fieldSchema.getChoices.length < 0){
					return;
				}
				let defaultOption = fieldSchema.getChoices[0];
				let defaultId = fieldSchema.optionValuePath;
				let valueId = (defaultId != null) ? get(defaultOption, defaultId) : defaultOption; // Option types are handled as object in dynamic form. Hence this condition
				set(this.jiraModel, fieldSchema.name, valueId);
			}
		})
	}
	//Build and Set Model -- End

	@(task(function* () {
		let options = { method: URL_END_POINTS.fetchProjectIssues.method };

		try {
			let projectResponse = yield this.fetch.request(URL_END_POINTS.fetchProjectIssues.rest_url, options, PUBLIC_URL);
			return projectResponse;
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchJiraProjectIssues;

	@action
	isNewIssue(value) {
		this.isCreateNewIssue = value;
	}

	@action
	setJiraIssueObject(value){
		this.jiraIssueObject = value;
		if (!value) {
			this.jiraIssueMissingInJira = false;
		}
		document.querySelector(this.modalTriggerId)?.focus(); // set focus to LinkIssue btn, in this callback from unlink & delete actions
	}

	@action
	//This is a callback from auto-complete.
	async onSearchAssignee(searchText) {
		let getAssignableUsers = Object.assign({}, URL_END_POINTS.getAssignableUsers);
		let queryString = this.onPrem ? 'username' : 'query';
		getAssignableUsers.required_keys = {project_key: this.jiraModel.project.key, query_string: queryString, search_text: searchText};

		let issueResponse = await this.makeProxyRequest(getAssignableUsers, this.options);
		if(issueResponse === undefined || issueResponse.text === undefined){
			return [];
		}

		let responseJson = JSON.parse(issueResponse.text);
		// The following lines of code are used for a special use case where the user is not migrated to the new format in JIRA.
		// Jira sends/expects a different format. Hence, this hack is used.
		if (responseJson.length <= 0){
			return responseJson;
		}

		this.isUserObjectMigrated = (responseJson[0].accountId == null) ?  false : true;

		if (!this.isUserObjectMigrated) {
			this.modifyUserValues(responseJson);
		}

		return responseJson;
	}

	modifyUserValues(responseJson){
		for (var i = 0; i < responseJson.length; i++) {
			responseJson[i]['accountId'] = responseJson[i].name;
		}
	}

	@action
	async onUpdateField(type, valueObject) {
		set(this.jiraModel, `${type}`, valueObject);

		if(type === PROJECT){
			this.cookies.write('jira_project_id', valueObject.id, { path: '/' });
			await this.populateIssues(valueObject?.key, false);
		}
		else if( type === ISSUE_TYPE){
			this.cookies.write('jira_type_id', valueObject.id, { path: '/' });
			await this.fetchIssueMeta.perform();
		}
	}

	@action
	onDynamicFormUpdate(model, property, value){
		set(model, property, value);
	}

	@(task(function* () {
		if (this.isCreateNewIssue){
			yield this.validateAndTransformModel();
		}
		else {
			if(this.jiraFormModel.linkIssue){
				this.jiraFormModel.linkIssue = this.jiraFormModel.linkIssue.replace(/\s/g,'')
			}

			if(!this.jiraFormModel.linkIssue || this.jiraFormModel.linkIssue.length === 0){
				set(this.jiraFormErrors, 'linkIssue', {
					error: true,
					message: this.intl.t('fs.validation.required')
				});
				return;
			}

			yield this.existingJiraIssue();
			this.toggleSidebar();
		}
	}).drop()) submitJiraIssue;

	async existingJiraIssue(){
		let bodyJson = {
			remote_key: this.jiraFormModel.linkIssue,
			...this.issueCreationPayload
		};

		let options = {
			method: URL_END_POINTS.linkExistingIssue.method,
			body: bodyJson
		};

		try {
			let linkResponse = await this.fetch.request(URL_END_POINTS.linkExistingIssue.rest_url, options, PUBLIC_URL);

			if(linkResponse['exception']){
				this.flashMessages.danger(linkResponse["message"]);
			}
			else {
				await this.getJiraIssue();
			}
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}

	}

	async validateAndTransformModel(){
		let { validations } = await this.jiraModel.validate();

		if (!validations.isValid){
			return false;
		}
		await this.createIssue();
	}

	async createIssue(){
		let fields =  this.processPreSubmit();
		let bodyJson = { fields, ...this.issueCreationPayload };
		let options = {
			method: URL_END_POINTS.createSourceUrl.method,
			body: bodyJson
		};

		try {
			let createResponse = await this.fetch.request(URL_END_POINTS.createSourceUrl.rest_url, options, PUBLIC_URL);

			if (createResponse["exception"]) {
				this.flashMessages.danger(createResponse["message"]);
			}
			else {
				await this.getJiraIssue();
				this.toggleSidebar();
			}
			return createResponse;
		} catch(err) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	processPreSubmit() {
		let fields = {};
		fields.project = { 'id': this.jiraModel.project?.id };
		fields.issuetype = { 'id': this.jiraModel.issuetype?.id };
		let ignoreTransformationFields = ['project', 'issuetype'];
		let schemaGroupingFields = ['date', 'array', 'timetracking', 'datetime', 'user'];

		Object.keys(this.customSchemaCache).forEach(key => {
			if(key == undefined || ignoreTransformationFields.includes(key)  ){
				return;
			}
			if(typeof this.jiraModel[key] === 'object' && !schemaGroupingFields.includes(this.customSchemaCache[key]?.type)){
				let val = {"id": get(this.jiraModel, key).id}
				fields[key] = this.customSchemaCache[key]?.type === "array" ? [val] : val;
			}
			else if(this.jiraModel[key] !== undefined){
				let val = get(this.jiraModel, key);
				fields[key] = this.processSchemaType(key, val);
			}
		});

		// SR doesn't have description, summary and description, summary might be mandatory field in JIRA. Hence, this fix.
		fields['description'] = fields['description'] || this.model.descriptionText; // Ensure model has description for PCR modules.
		fields['summary'] = fields['summary'] || (this.model.subject ? this.model.subject : fields['description']);
		return fields;
	}

	processUserFields(value) {
		let userKeyField = this.isUserObjectMigrated ? 'id' : 'name';
		return { [userKeyField] : value.accountId };
	}

	processSchemaType(key, value){
		try {
			let modifiedValue;

			switch (this.customSchemaCache[key]?.type) {
				case 'number':
					modifiedValue =  parseInt(value);
					break;
				case 'array':
					if(this.customSchemaCache[key]?.items === 'string'){
						modifiedValue =  value.split(',');
					}
					else{
						let result = (typeof value === 'object') ? value.id : value;
						modifiedValue = [{"id": result}]
					}
					break;
				case 'date':
					modifiedValue = TimeUtil.getDateOnly(value, this.moment);
					break;
				case 'datetime':
					modifiedValue = this.moment.moment(value).locale('en').format();
					break;
				case 'user':
					modifiedValue = this.processUserFields(value);
					break;
				default:
					modifiedValue = value;
			}

			return modifiedValue;
		}
		catch(e){
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			return value; // fallback
		}
	}

	capitalizeFirstLetter(string) {
		return string && string[0].toUpperCase() + string.slice(1);
	}

	@action
	constructCustomFormFields(customFields) {
		this.customFieldsSchema = [];
		this.customSchemaCache = {};


		if (this.onPrem) {
			Object.keys(customFields).forEach(key => {
				let customField = customFields[key];
				this.constructFieldSchema({ customFieldObj: customField, keyName: key });
			})
		} else {
			customFields.forEach((customField) => {
				this.constructFieldSchema({ customFieldObj: customField });
			});
		}
		return this.customFieldsSchema;
	}
	constructFieldSchema({ customFieldObj, keyName = '' }) {
		customFieldObj.key = customFieldObj?.key || keyName;
		if(customFieldObj.required === false && !NON_MANDATORY_FIELDS.includes(customFieldObj.key)){
			return;
		}

			let schema;
			if (SUPPORTED_SCHEMA_TYPES.includes(customFieldObj.schema.type)) {
				let fieldSchema = {
					inputType: fieldsData.componentType[customFieldObj.schema.type],
					name: customFieldObj.key,
					placeholder: customFieldObj.name,
					label: customFieldObj.name,
					renderInPlace: true,
					editable: true,
					required: true,
					disableCamelize: true,
					customInputType: customFieldObj.schema.custom
				}
				let capitalizeType = this.capitalizeFirstLetter(customFieldObj.schema.type);
				let constructMethod = `construct${capitalizeType}Field`;
				schema = this[constructMethod](customFieldObj, fieldSchema);
				this.defineFields(schema);
			}

			this.customSchemaCache[customFieldObj.key] = customFieldObj.schema;
			if(schema !== undefined){
				(['reporter', 'assignee'].includes(customFieldObj.key))
					? this.customFieldsSchema.unshift(schema)
					: this.customFieldsSchema.push(schema);
			}
		}

	// Field Construction - Starts
	@action
	constructStringField(customField, fieldSchema) {
		if (this.isCustomFieldPresent(customField)) {
			return this.constructArrayStringAllowedValues(customField, fieldSchema);
		}
		return fieldSchema;
	}

	@action
	constructNumberField(customField, fieldSchema) {
		if (this.isCustomFieldPresent(customField)) {
		  return this.constructArrayStringAllowedValues(customField);
		}
		return fieldSchema;
	}

	constructArrayStringAllowedValues(customField, fieldSchema) {
		fieldSchema.getChoices = customField.allowedValues;
		/*Handled 'component' or 'version' items to ensure 'optionLabelPath' uses 'name' 
        for correct labeling of dropdown options */
		fieldSchema.optionLabelPath = (customField.schema.system === customField.key || (customField.schema.items === 'component' || customField.schema.items === 'version'))
			? fieldsData.optionLabelPath.name
			: fieldsData.optionLabelPath.value;
		fieldSchema.optionValuePath = fieldsData.optionValuePath.id;

		return {...fieldSchema, ...fieldsData.arrayStringAllowedOptions}; // merging both schemas;
	}

	constructArrayObjectAllowedValues(customField, fieldSchema) {
		let updateSchema =  {
			inputType: fieldsData.componentType.selectField,
			getChoices: customField.allowedValues,
			optionLabelPath: customField.schema.items === 'component' || customField.schema.items === 'version'
				? fieldsData.optionLabelPath.name
				: fieldsData.optionLabelPath.value,
			optionValuePath: fieldsData.optionValuePath.id
		};

		return {...fieldSchema, ...updateSchema}; // merging both schemas;
	}

	@action
	constructArrayField(customField, fieldSchema) {
		if (customField.schema.items === 'string' || customField.schema.items === 'version') {
			if (this.isCustomFieldPresent(customField)) {
				return this.constructArrayStringAllowedValues(customField, fieldSchema);
			}
			fieldSchema.placeholder = fieldsData.placeholders.arrayStringPlaceholder;
		} else if (customField.allowedValues !== undefined && customField.allowedValues.length > 0) {
			return this.constructArrayObjectAllowedValues(customField, fieldSchema);
		}
		return fieldSchema;
	}

	@action
	constructPriorityField(customField, fieldSchema) {
		let updateSchema = {
			getChoices: customField.allowedValues,
			optionLabelPath: fieldsData.optionLabelPath.name,
		};
		return {...fieldSchema, ...updateSchema}; // merging both schemas;
	}

	@action
	constructDateField(customField, fieldSchema) {
		let updateSchema = {
			inputType: fieldsData.componentType.date,
			fieldOptions: {
				...fieldsData.fieldOptions.date,
				dateFormat: this.currentAccount.accountDateFormat
			}
		};
		return {...fieldSchema, ...updateSchema}; // merging both schemas
	}

	@action
	constructDatetimeField(customField, fieldSchema) {
		let updateSchema = {
			inputType: fieldsData.componentType.datetime,
			showTime: true,
			fieldOptions: {
				...fieldsData.fieldOptions.datetime,
				dateFormat: this.currentAccount.accountDateFormat,
				allowCreateOnBlur: true
			}
		};
		return {...fieldSchema, ...updateSchema}; // merging both schemas
	}

	@action
	constructTimetrackingField() {
		return translatePaths(TIME_TRACKING_FIELD, this.intl);
	}

	@action
	constructOptionField(customField, fieldSchema) {
		if (this.isCustomFieldPresent(customField)) {
			let updateSchema = fieldsData.defaultSelectOptions;
			fieldSchema.getChoices = customField.allowedValues;
			fieldSchema =  {...fieldSchema, ...updateSchema}; // merging both schemas
		}
		return fieldSchema;
	}

	@action
	constructUserField(customField, fieldSchema) {
		let updateSchema = {
			searchEnabled: true,
			inputType: "auto-complete",
			link: 'freshservice.com',
			editable: true,
			visible: true,
			type: "customSearch",
			required: customField.required,
			renderInPlace: true,
			optionLabelPath: "displayName",
			fieldOptions: {
				minSearchCharLength: 2,
			}
		};
		return {...fieldSchema, ...updateSchema};
	}

	@action
	constructAccountField(customField, fieldSchema) {
		return fieldSchema;
	}
	// Field Construction - Ends

	isCustomFieldPresent(customField){
		if (customField.allowedValues !== undefined && customField.allowedValues.length > 0){
			return true;
		}
		return false;
	}
}
