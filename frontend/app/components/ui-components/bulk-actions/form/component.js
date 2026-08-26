import Component from '@glimmer/component';
import { A, isArray } from '@ember/array';
import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { reads } from 'macro-decorators';
import { sendEvent } from '@ember/object/events';
import { isEmpty, isPresent } from '@ember/utils';
import { underscore } from '@ember/string';
import { inject as service } from '@ember/service';
import { validator, buildValidations } from 'ember-cp-validations';
import EmberObject, { get, set, action } from '@ember/object';
import translatePaths from 'freshservice/utils/translate-path-value';
import { OBJECT_UTILS } from 'freshservice/utils/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { filterPrivilegedAgentsFromGroups } from 'freshservice/utils/modules/ticket/common';

// constants
import {
	GROUP_ID,
	RESPONDER_ID,
	TAG_FIELD,
	BULK_ACTION_INT_FIELDS,
	BULK_ACTIONS_DEFAULT_FIELDS,
	BULK_ACTIONS_CUSTOM_FIELDS,
	BULK_FIELD_CUSTOM_CONFIG,
	BULK_ACTIONS_DEFAULT_FIELDS_ORDER,
	DEFAULT_AGENT,
	DEFAULT_GROUP,
	DEFAULT_SOURCE,
	EVENT_INSERT_CANNED_RESPONSE,
	BULK_ACTIONS_ALL_CUSTOM_FIELDS
} from 'freshservice/constants/tickets/bulk-actions';

import {MINI_PARA_MAX_CHAR, MINI_TEXT_MAX_CHAR} from 'freshservice/constants/tickets/common';

// utils
import fieldsBuilder from 'freshservice/utils/fields-builder';
import { FROALA_TOOLBAR_OPTIONS_ATTACHMENT_FORM } from 'freshservice/constants/froala-editor/attachment';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { updateAutoCompleteFieldLinkWithWorkspaceId } from 'freshservice/utils/form-field-utils/autocomplete-field-config';

const replyModelValidations = buildValidations({
	replyNote: validator('presence', true)
});

const initialValidations = {
	tags: validator('custom-array-length-validator', {
		attributeName: 'tags',
		eleMaxLength: 50
	})
};

const FROALA_ELEMENT_ID_SUFFIX = 'bulk-reply-froala-editor';

export default class UiComponentsBulkActionsForm extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service('agents-groups') agentsGroupsService;
	@service('locations') locationsService;
	@service moduleFields;
	@service currentTheme;

	@reads('args.workspaceIds') workspaceIds;

	@tracked modelData = {};
	@tracked formSchema;
	@tracked showCannedResponse = false;
	@tracked attachments = A([]);
	@tracked canShowNewLink = true;
	@tracked sharedAttachments = A([]);
	@tracked canReloadCannedResponse = true;

	@tracked showForm = false;
	
	allFields;
	formFieldNames;
	agentDefaultValues;

	selectedItems = this.args.selectedRows;
	idKey = this.args.idKey ?? 'displayId';
	module = this.args.module;
	modules = this.args.modulePlural;
	moduleCustomFields = this.args.moduleCustomFields ?? {};
	//	If this is true, "cf_" will be not removed for custom fields in request params
	skipCFRemoval = this.args.skipCFRemovalForCustomFields;
	allowBulkUpdate = this.args.allowBulkUpdate;
	hideReply = this.args.hideReply;
	moduleErrorStringPath = this.args.moduleErrorStringPath ?? 'fs.bulk_actions.error_heading';
	customFields = [];
	sectionFields = {};
	dependentKeys = {};
	defaultCheckboxStateMap = {};
	bulkFailedItemsHash = null;
	replyModel = {
		@tracked replyNote: '',
		replyEnabled: false,
		cannedResponse: null
	};
	cloudFiles = A([]);
	processedWorkspaceId = this.workspaceIds?.length === 1 ? +this.workspaceIds[0] : GLOBAL_WORKSPACE_DISPLAY_ID;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	includePrivilegedWorkspacesForAgents = false;

	get replyFieldOptions(){
		const EDITOR_SELECTOR = '.bulk-actions-modal #bulk-reply-note .bulk-reply-form';
		let fieldOptions = FROALA_TOOLBAR_OPTIONS_ATTACHMENT_FORM.fieldOptions;

		fieldOptions.events = {
			blur : function () {
				this.$doc[0].querySelector(EDITOR_SELECTOR).classList.remove('focus');
			},
			focus: function () {
				this.$doc[0].querySelector(EDITOR_SELECTOR).classList.add('focus');
			}
		};

		fieldOptions.id = this.froalaElementId;
		fieldOptions.retainCursorPosition = true;

		fieldOptions.customEventsArray = [
			{'event': EVENT_INSERT_CANNED_RESPONSE},
		];
		fieldOptions.hasCustomEvents = true;
		fieldOptions.customEventsArray.forEach(customEvent => {
			let eventCallbackName = `${customEvent['event']}Content`
			customEvent["callback"] =  (eventObj) => {
				this[eventCallbackName](eventObj);
			}
		})

		return {
			richText: true,
			...FROALA_TOOLBAR_OPTIONS_ATTACHMENT_FORM.fieldOptions,
			placeholderText: '',
			renderInPlace: true,
			height: 148,
			useDivOnEnter: true, // custom flag, used in froala-extended component
			replaceWithSpanForPaste: this.args.editorReplacePasteWithSpan ? true : false,
			skipEmptyBR: true
		};
	}

	get froalaElementId() {
		return `${this.module}-${FROALA_ELEMENT_ID_SUFFIX}`;
	}

	get privilegedWorkspaces() {
		if(this.workspaceIds?.length > 1) { // incase of multi-select workspaces
			return this.workspaceIds;
		}
		return (this.processedWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) ? this.currentUser.userData.privileged_workspaces['manage_tickets'] : this.processedWorkspaceId;
	}

	get agentKey() {
		if (this.args.agentKey) {
			return underscore(this.args.agentKey);
		}
		return RESPONDER_ID;
	}

	constructor() {
		super(...arguments);
		this.replyModel = EmberObject
			.extend(this.replyModel)
			.reopen(replyModelValidations)
			.create(getOwner(this).ownerInjection());

		this.modelData = EmberObject
			.extend(this.modelData)
			.create(getOwner(this).ownerInjection());
	}

	insertCannedResponseContent(froalaEditor) {
		if(froalaEditor?.editor) {
			const cannedResponseContent = this.currentTheme.getThemedContent(froalaEditor.args.object.cannedResponse.contentHtml);
			froalaEditor.editor.html.insert(cannedResponseContent);
			froalaEditor.args.object['replyNote'] = this.currentTheme.getLightThemeContent(froalaEditor.editor.html.get());
			froalaEditor.editor.events.focus();
		}
	}

	getIds() {
		return this.selectedItems.map(field => +field[this.idKey]);
	}

	getFieldConfig(field) {
		const esmConfig = { workspaceId: this.processedWorkspaceId, module: this.module.toLowerCase() };
		let checkboxConfig = { disableCamelize: true, fieldClasses: 'bulk-checkbox-field', ...esmConfig };
		let fieldConfig = { disableCamelize: true, fieldClasses: 'bulk-action-fields', fieldOptions: { allowClear: true }, ...esmConfig };
		let bulkFieldHash = BULK_FIELD_CUSTOM_CONFIG[field.fieldType];
		if(bulkFieldHash !== undefined) {
			Object.assign(fieldConfig, bulkFieldHash);
			if(fieldConfig.setAgentDefaultValues) {
				let activeAgents;
				const isArrayOfIdsAllowedForFilteringAgents = Array.isArray(this.workspaceIds) && (this.workspaceIds?.length > 1 || this.includePrivilegedWorkspacesForAgents);
				const workspaces = this.currentAccount.isMultiWorkspaceMode ? this.privilegedWorkspaces : PRIMARY_WORKSPACE_DISPLAY_ID;

				activeAgents = this.agentsGroupsService.getMappedAllAgentsByWorkspace(workspaces, true, false, false, null, false, isArrayOfIdsAllowedForFilteringAgents);
				activeAgents = activeAgents?.filter(agent => !agent.deleted);

				this.agentDefaultValues = this.updateCurrentUser(activeAgents);
				checkboxConfig['fieldClasses'] = 'bulk-agent-checkbox';
			}
		}
		return [checkboxConfig, fieldConfig];
	}

	updateDefaultModelData(checkFieldName, formFieldName) {
		this.modelData[checkFieldName] = false;
		this.defaultCheckboxStateMap[checkFieldName] = formFieldName;
	}

	updateCustomDependentFields(formField, config) {
		if(!config['isDependentField']) return;
		// level 2 field
		let formFieldName1 = formField.fields[0]?.name;
		// level 3 field
		let formFieldName2 = formField.fields[0]?.fields[0]?.name;
		this.dependentKeys[formField.name] = (formFieldName1 && formFieldName2) ? [formFieldName1, formFieldName2] : [formFieldName1];
	}

	getSuccessMessage() {
		let multipleItemTranslation = this.intl.t('fs.bulk_actions.item_noun.other', {
			'count': this.selectedItems.length,
			'module': this.intl.t(`fs.modules.${this.modules}`)
		});
		let singleItemTranslation = this.intl.t('fs.bulk_actions.item_noun.one', {
			'module': this.intl.t(`fs.modules.${this.module}`)
		});
		return this.intl.t('fs.bulk_actions.successful_update_new', {
			'items': this.selectedItems.length > 1 ? multipleItemTranslation : singleItemTranslation
		});
	}

	displaySuccess() {
		this.args.updateModal('bulkActionsModal', false);
		this.args.onBulkActionSuccessCallback();
		this.flashMessages.success(this.getSuccessMessage());
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	handleCustomValidationFailure(bulkFailedItemsHash) {
		return bulkFailedItemsHash;
	}
	
	displayFailure(bulkFailedItemsHash, failedCount) {
		this.args.updateModal('bulkActionsModal', false);
		this.args.onBulkActionSuccessCallback();
		bulkFailedItemsHash = this.handleCustomValidationFailure(bulkFailedItemsHash);
		if(failedCount > 1) {
			this.args.updateModal('bulkFailedItemsInfo', bulkFailedItemsHash);
			this.args.updateModal('bulkSelectedItems', this.selectedItems);
			let userMessage = this.intl.t('fs.bulk_actions.item_noun.other', {
				'count': failedCount, 'module': this.intl.t(`fs.modules.${this.modules}`)
			});
			const errorMessages = [
				{
					text: this.intl.t('fs.bulk_actions.failed_bulk_update')
				},
				{
					link: {
						text: userMessage,
						action: this.args.failedEntities,
						class: "bulk-failed-modal"
					}
				}
			];
			this.flashMessages.danger(null, { messages: errorMessages, sticky: true });
		} else {
			let item, errorHeading;
			let customErrorHeading = '';
			bulkFailedItemsHash.forEach(errorInfo => {
				item = this.selectedItems.find(entity => +entity[this.idKey] === errorInfo.ids[0]);
				if(item) {
					if('violated_department_client' === errorInfo.code) {
						customErrorHeading += `${ customErrorHeading ? ', ' : '' }${this.intl.t('fs.modules.Department')}`;
					} else if ('violated_custom_field_client' === errorInfo.code) {
						customErrorHeading += `${ customErrorHeading ? ', ' : '' }${errorInfo.fieldName || ''}`;
					} else {
						errorHeading = this.intl.t(`${this.moduleErrorStringPath}.${errorInfo.code}`);
					}
				}
			})
			if(errorHeading) {
				const errorMessages = [
					{ text: this.intl.t('fs.bulk_actions.failed_bulk_update') },
					{
						link: {
							text: `#${item.humanDisplayId}. - `,
							params: item,
							action: this.args.openDetailsPage
						}
					},
					{
						text: `${errorHeading}`,
						class: 'bulk-warning-text'
					}
				];
				this.flashMessages.danger(null, { messages: errorMessages, sticky: true });
			}
			if(customErrorHeading) {
				const errorMessages = [
					{ text: this.intl.t('fs.bulk_actions.we_couldnt_update') },
					{
						link: {
							text: `#${item.humanDisplayId}`,
							params: item,
							action: this.args.openDetailsPage
						}
					},
					{ text: this.intl.t('fs.bulk_actions.impacted_fields') },
					{ text: customErrorHeading },
				];
				this.flashMessages.danger(null, { messages: errorMessages, sticky: true });
			}
		}
	}

	getRequestParams(model) {
		let property;
		let modelKey;
		let queryHash = { custom_fields: {} };
		let dependentKeysInfo = Object.keys(this.dependentKeys);
		let hasSearch = this.currentAccount.hasFeature('department_search');

		for(property in this.defaultCheckboxStateMap) {
			if(model[property]) {
				modelKey = this.defaultCheckboxStateMap[property];
				if(BULK_ACTION_INT_FIELDS.includes(modelKey)) {
					queryHash[modelKey] = (modelKey === 'department_id' && hasSearch) ? +model[modelKey]?.id : +model[modelKey];
				} else {
					if(this.customFields.includes(modelKey)) {
						const value = model[modelKey] || '';
						const key = this.skipCFRemoval ? modelKey : modelKey.slice(3);
						queryHash['custom_fields'][key] = (isArray(value) && OBJECT_UTILS.isObject(value[0])) ? value.map(v => v.id) : value; // custom_multi_lookup field-value handling
						this.updateDependentRequestParams(dependentKeysInfo, queryHash['custom_fields'], model, modelKey, true);
					} else {
						queryHash[modelKey] = model[modelKey];
						this.updateDependentRequestParams(dependentKeysInfo, queryHash, model, modelKey, false);
					}
				}
			}
		}
		// send workspace_id in payload, as we dont render this inside form
		if(this.currentAccount.isMultiWorkspaceMode){
			queryHash['workspace_id'] = this.processedWorkspaceId || GLOBAL_WORKSPACE_DISPLAY_ID;
		}
		if(queryHash.tags) {
			queryHash.tags = queryHash.tags.map(tag => tag.value);
		}
		if(!Object.keys(queryHash.custom_fields).length) {
			delete queryHash.custom_fields;
		}
		if (this.args.excludeNullInRequest) {
			for (let prop in queryHash) {
				if (!queryHash[prop]) {
					delete queryHash[prop];
				}
			}
		}
		return queryHash;
	}

	// Handled for nested_field and default_category child fields
	updateDependentRequestParams(dependentKeysInfo, queryHash, model, modelKey, isCustom) {
		if(dependentKeysInfo.includes(modelKey)) {
			this.dependentKeys[modelKey].forEach((dependentKey) => {
				const queryHashKey = isCustom && !this.skipCFRemoval ? dependentKey.slice(3) : dependentKey;
				queryHash[queryHashKey] = isEmpty(model[dependentKey]) ? '' : model[dependentKey];
			});
		}
	}

	updateCurrentUser(fieldChoices = []) {
		if(fieldChoices.length === 0) return fieldChoices;

		let currentUserIndex = fieldChoices.findIndex(agent => +agent.id === this.currentUser.userId);
		let agent = fieldChoices[currentUserIndex];
		if(currentUserIndex > -1 && isEmpty(agent?.currentUser)) {
			agent.value = `${agent.value} (${this.intl.t('fs.common.me')})`;
			// to avoid from adding multiple me's
			agent.currentUser = true;
		}
		return fieldChoices;
	}

	setChoicesForAgent(groupId) {
		let fieldChoices;
		let responderId = get(this.modelData, this.agentKey);

		if(isEmpty(groupId) && isPresent(this.agentDefaultValues)) {
			fieldChoices = this.agentDefaultValues;
		} else {
			let groupAgents = this.agentsGroupsService.getMappedAgentsByGroup(groupId);
			if(this.includePrivilegedWorkspacesForAgents) {
				groupAgents = filterPrivilegedAgentsFromGroups(groupAgents, this.privilegedWorkspaces);
			}
			fieldChoices = this.updateCurrentUser(groupAgents);
		}

		if(isPresent(responderId) && !fieldChoices.map(agent => agent.id).includes(responderId)) {
			set(this.modelData, this.agentKey, undefined);
		}

		this.formSchema.fields.forEach((field) => {
			if (field['name'] === this.agentKey) {
				set(field, 'getChoices', fieldChoices);
			}
		});
	}

	getFormField(customFields, field, config, fieldMap, currentAccount, locationsService) {
		let formField;
		if(!customFields.includes(field.fieldType) && !this.moduleCustomFields[field.type]) {
			let fieldType = BULK_ACTIONS_DEFAULT_FIELDS[field.fieldType];
			if(field.name === 'department' && currentAccount.hasFeature('department_search')) fieldType = 'auto-complete';
			formField = fieldMap[fieldType](field, this.intl, config[1], currentAccount);
		} else {
			let fieldType = field.fieldType ? (this.args.isTextParaBulkUpdateEnabled? BULK_ACTIONS_ALL_CUSTOM_FIELDS[field.fieldType] : BULK_ACTIONS_CUSTOM_FIELDS[field.fieldType]) : this.moduleCustomFields[field.type].fieldType;
			formField = fieldMap[fieldType](field, this.intl, config[1], currentAccount, null, locationsService);
			this.customFields.push(formField.name);
		}
		formField.required = false;
		return formField;
	}

	getCheckBoxField(formField, field, config, fieldMap) {
		config[0]['name'] = formField.name.concat('_label');
		let checkboxField = fieldMap['checkbox-field'](field, this.intl, config[0]);
		checkboxField['fieldClasses'] = checkboxField['fieldClasses'].concat(' ellipsis');
		checkboxField.required = false;
		return checkboxField;
	}


	constructSectionFields(field, formField, customFields, fieldMap, bulkActionsAllowedFields) {
		let sectionParentFieldIds = [];
		let index;

		field.sections.forEach((section) =>
			section.choice_ids.forEach((choice) => {
				index = formField.getChoices.findIndex(formFieldChoice => +formFieldChoice.id == choice );
				if(index >= 0) {
					formField.getChoices[index].dependentIds = { field: section.ticket_field_ids };
					sectionParentFieldIds = [...sectionParentFieldIds, ...section.ticket_field_ids];
				}
			})
		);

		let sectionFormField, sectioncheckboxField, sectionField, config;

		formField.inputType = 'power-select-dependent-field';
		formField.fields = []; // sections fields data will be pushed here

		A(sectionParentFieldIds).uniq().forEach((fieldId) => {
			sectionField = this.store.peekRecord(`${this.module}-form-field`, fieldId);
			if(bulkActionsAllowedFields.includes(sectionField?.fieldType)) {
				config = this.getFieldConfig(sectionField);
				sectionFormField = this.getFormField(customFields, sectionField, config, fieldMap, this.currentAccount, this.locationsService);
				sectioncheckboxField = this.getCheckBoxField(sectionFormField, sectionField, config, fieldMap);

				if(sectionFormField.inputType === 'power-select-field') {
					sectionFormField.inputType = 'power-select-dependent-field';
				}

				this.updateCustomFieldConfig(sectionFormField, sectionField);

				sectionFormField.id = fieldId;
				sectioncheckboxField.id = fieldId;

				formField.fields.push(...[sectioncheckboxField, sectionFormField]);

				this.sectionFields[sectionFormField.name] = formField.name;
				this.updateDefaultModelData(sectioncheckboxField.name, sectionFormField.name);
				this.updateCustomDependentFields(sectionFormField, config[1]);
			}
		});
		return formField;
	}

	updateCustomFieldConfig(config, field) {
		if (field.fieldType === 'custom_lookup') {
			config.optionValuePath = 'id';
		} else if (field.fieldType?.includes('custom') && !field.lookupConfig) {
			config.optionLabelPath = 'label';
			config.optionValuePath = 'value';
			if(field.fieldType === 'custom_paragraph')  {
				// To show character count for mini paragraphs (for Global para fields)
				config.maxChar = config.isMiniPara ? MINI_PARA_MAX_CHAR : null
			}
		}

		if (['custom_lookup', 'custom_multi_lookup'].includes(field.fieldType)) updateAutoCompleteFieldLinkWithWorkspaceId(config, field, this.currentAccount);
	}

	getFormSchema(fields) {
		let config, checkboxField, formField;
		let customFields = Object.keys(this.args.isTextParaBulkUpdateEnabled? BULK_ACTIONS_ALL_CUSTOM_FIELDS : BULK_ACTIONS_CUSTOM_FIELDS);
		let bulkActionsAllowedFields = [...Object.keys(BULK_ACTIONS_DEFAULT_FIELDS), ...customFields];

		let formSchema = fieldsBuilder(fields, this.intl, this.currentAccount, this.currentUser, this.agentsGroupsService, this.locationsService, (fields, intl, fieldMap, currentAccount, currentUser, agentsGroups, locationsService) => {

			let customSchema = [];
			let orderedSchema = {};
			let customValidations = {};
			let orderedSchemaKey = Object.keys(BULK_ACTIONS_DEFAULT_FIELDS_ORDER);

			fields.forEach(field => {

				if(bulkActionsAllowedFields.includes(field.fieldType) || (!field.fieldType && this.moduleCustomFields[field.type])) {
					config = this.getFieldConfig(field);
					formField = this.getFormField(customFields, field, config, fieldMap, this.currentAccount, locationsService);
					checkboxField = this.getCheckBoxField(formField, field, config, fieldMap);

					this.updateCustomFieldConfig(formField, field);

					if(field.sections?.length) {
						formField = this.constructSectionFields(field, formField, customFields, fieldMap, bulkActionsAllowedFields);
					}

					if (field.name === 'source') {
						formField.getChoices = formField.getChoices.filter(choice => choice.visible);
					}

					if(field.fieldType === DEFAULT_GROUP) {
						if(this.currentAccount.isMultiWorkspaceMode){
							formField.getChoices = agentsGroups.getMappedAllGroupsByWorkspace(this.privilegedWorkspaces);
						}
						else{
							formField.getChoices = agentsGroups.getMappedAllGroups(false);
						}
					}

					if(field.fieldType === DEFAULT_AGENT) {
						checkboxField.label = intl.moduleName('agent', { capital: true });
					}

					if(field.name === 'status') {
						formField.searchEnabled = field.choices.length > 10;
					}

					if(orderedSchemaKey.includes(field.fieldType)) {
						if([DEFAULT_AGENT, DEFAULT_GROUP, DEFAULT_SOURCE].includes(field.fieldType)) {
							orderedSchema[BULK_ACTIONS_DEFAULT_FIELDS_ORDER[field.fieldType]] = [checkboxField, formField, false];
						} else {
							orderedSchema[BULK_ACTIONS_DEFAULT_FIELDS_ORDER[field.fieldType]] = [checkboxField, formField, true];
						}
					} else {
						customSchema.push(...[checkboxField, formField]);
					}

					this.updateDefaultModelData(checkboxField.name, formField.name);
					this.updateCustomDependentFields(formField, config[1]);
					if (!formField.defaultField && (formField.inputType === 'text-field' || (formField.isMiniPara && formField.inputType === 'textarea-field'))) {
						this.addValidationForTextFields(formField, customValidations);
					}
				}
			});

			const modelValidations = buildValidations({
				...initialValidations,
				...customValidations,
			});

			// Reopen modelData with merged validations
			this.modelData.reopen(modelValidations);
			return [...this.getFieldOrderSchema(orderedSchema), ...customSchema];

		});
		return formSchema;
	}

	addValidationForTextFields(formField, customValidations) {
		let fieldName = formField.name;

		customValidations[fieldName] = validator('length', {
			attributeName: fieldName,
			max: formField.inputType === 'text-field' ? MINI_TEXT_MAX_CHAR : MINI_PARA_MAX_CHAR
		});
	}

	// Field order logic
	// orderedSchema - index 0(checkbox), 1(form field), 2(boolean to reduce width or not)
	getFieldOrderSchema(orderedSchema) {
		let finalOrderedSchema = [];
		let orderedIndex = Object.keys(orderedSchema);
		let index;
		for (let key = 0; key < orderedIndex.length; key++) {
			index = orderedIndex[key];
			if(orderedSchema[index][2]) {
				orderedSchema[index][0].fieldClasses = orderedSchema[index][0].fieldClasses.concat(" reduce-width");
				if(+index === 0 || +index === 2) {
					orderedSchema[index][1].fieldClasses = orderedSchema[index][1].fieldClasses.concat(" right-align");
				} else {
					orderedSchema[index][1].fieldClasses = orderedSchema[index][1].fieldClasses.concat(" reduce-width");
				}
			}
			finalOrderedSchema.push(...[orderedSchema[index][0], orderedSchema[index][1]]);
		}
		return finalOrderedSchema;
	}

	focusElement(element) {
		run.next(() => {
			document.querySelector(element).focus();
		});
	}

	enableCheckBox(model, property, value, labelField) {
		let checkboxEnabled = true;

		if(isEmpty(value) || (typeof(value) === 'object' && value.length === 0)) {
		  checkboxEnabled = false;
		}

		// parent field not selected converting section field value to null
		if(checkboxEnabled
			&& (property in this.sectionFields)
			&& model[this.sectionFields[property]] === undefined) {
			checkboxEnabled = false;
			value = null;
		}

		if(get(model, labelField) !== checkboxEnabled) {
		  set(model, labelField, checkboxEnabled);
		}

		if(property === GROUP_ID) {
			checkboxEnabled ? this.setChoicesForAgent(value) : this.setChoicesForAgent();
		}
		return value;
	}

	@(task(function* () {
		let fields;
		if (this.args.bulkActionFields) {
			fields = A(this.args.bulkActionFields);
		} else {
			if(this.currentAccount.isMultiWorkspaceMode){
				// fetch workspace related fields
				this.processedWorkspaceId && this.moduleFields.fetchModuleFields.perform(this.module.toLowerCase(), false, this.processedWorkspaceId);
				fields = this.moduleFields[`${this.module.toLowerCase()}FormFields`];
			}
			else {
				fields = this.store.peekAll(`${this.module}-form-field`);
			}
			//Error in 4200 port : toArray() of an array is not a function(multiworkspace mode) - works fine in 3000 port (toArray method from prototype.js)
			fields = [...fields.filterBy('belongsToSection', false).toArray(), ...[translatePaths(TAG_FIELD, this.intl)]];
		}
		// To get the field id for custom fields
		this.allFields = fields;
		// gen form schema
		this.formSchema = yield this.getFormSchema(fields);
		// render form in next batch
		run.next(() => this.showForm = true);
	}).drop()) fetchFields;

	@(task(function* (model, replyModel) {
		let replyParams = this.hideReply ? {} : { reply: {} };
		if(replyModel.replyEnabled) {
			replyModel.replyNote = replyModel.replyNote?.string;
			let { validations } = yield replyModel.validate();
			if (validations.isValid) {
				set(this.replyModel, 'hasErrors', false);
				replyParams.reply['body'] = replyModel.replyNote;
				replyParams.reply['user_id'] = this.currentUser.userId;

				if(this.sharedAttachments.length) {
					replyParams.reply['shared_attachments'] = this.sharedAttachments.map((attachment) => +attachment.id);
				}

				let attachments = this.attachments.map(file => { if(file.id) {return +file.id} }).filter(Boolean);

				if (attachments.length) {
					replyParams.reply['attachments'] = attachments;
				}

				if(this.cloudFiles.length > 0) {
					replyParams.reply['cloud_file_attachments'] = this.cloudFiles.map(file => {
						const cloudFile = {};
						cloudFile['name'] = file.name;
						cloudFile['link'] = file.attachmentUrl;
						cloudFile['provider'] = file.provider;
						return cloudFile;
					});
				}

			} else {
				set(this.replyModel, 'hasErrors', true);
				this.focusElement('#bulk-reply-note .fr-element');
				return;
			}
		}

		const { validations } = yield this.modelData.validate();

		if(validations.isValid) {
				yield this.fetch.request(this.args.url, {
					method: 'PUT',
					body: Object.assign(this.getRequestParams(model), { ids: this.getIds() }, replyParams)
				}).then((response) => {
					if(response?.success === true) {
						this.displaySuccess();
					} else if(response?.success === 'partial') {
						this.displayFailure(response.errors, response.failed_count);
					}
				}).catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				});
		}
	}).drop()) save;

	@action
	loadForm() {
		this.fetchFields.perform();
	}

	@action
	onFileSelected(selectedFiles) {
		selectedFiles.map((item) => {
			this.attachments.pushObject(item);
		})
	}

	@action
	onCloudFileSelected(cloudFiles) {
		this.cloudFiles.pushObject(cloudFiles);
	}

	@action
	deleteCloudFile(targetFile) {
		this.cloudFiles.removeObject(targetFile);
	}

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
	}

	@action
	deleteSharedFile(targetFile) {
		this.sharedAttachments.removeObject(targetFile);
	}

	@action
	update(model, property, value) {

	let labelField = `${property}_label`;

		if(labelField in this.defaultCheckboxStateMap) {
			value = this.enableCheckBox(model, property, value, labelField);
		} else if((property in this.defaultCheckboxStateMap) && !value) {
			if(property === `${GROUP_ID}_label`){
			  this.setChoicesForAgent();
			}
			set(model, this.defaultCheckboxStateMap[property], undefined);
		}
		set(model, property, value);
	}

	@action
	toggleCannedResponse(value) {
		this.showCannedResponse = value;
		if(value) {
			this.focusElement('.bulk-canned-response .back');
		} else {
			this.focusElement('.reply-footer .insert-response');
		}
	}

	@action
	toggleNewLink(value) {
		this.canShowNewLink = value;
	}

	@action
	updateCannedResponse(params) {
		let cannedResponse = params.data;
		this.replyModel.cannedResponse = cannedResponse;
		cannedResponse.attachments.forEach(attachment => {
			if(!this.sharedAttachments.includes(attachment)) {
				this.sharedAttachments.pushObject(attachment);
			}
		});
		// safari browser: run call needed
		run.next(() => {
			let froalaElement = document.getElementById(this.froalaElementId);
			sendEvent(froalaElement, EVENT_INSERT_CANNED_RESPONSE);
		});
		this.toggleCannedResponse(false);
	}

	@action
	toggleCannedResponseReload() {
		this.canReloadCannedResponse = false;
	}
}
