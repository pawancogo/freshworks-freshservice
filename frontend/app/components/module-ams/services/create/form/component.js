import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { camelize } from '@ember/string';
import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { A } from '@ember/array';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
import { validator, buildValidations } from 'ember-cp-validations';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import populateValidations from 'freshservice/utils/populate-validations';
import { helpdeskTimeFormats } from 'freshservice/constants/date-time';
import { isStatusPageComponentAssociated } from 'freshservice/utils/modules/ams/status-page-service-components';
import { isCustomLookupField } from 'freshservice/constants/assets/asset-filter-view';

import { SERVICE_CREATE_FORM,
				SERVICE_CUSTOM_TITLE_FIELD,
				SERVICE_CUSTOM_FIELD_TYPE_MAP,
				ASSET_DEFAULT_FIELDS_MAP,
				SERVICE_CREATE_FIELDS_MAP,
				SERVICE_IMPACT_DEFAULT_VALUE,
				SERVICE_HEALTH_DEFAULT_VALUE,
				REQUESTER_SEARCH_URL
			} from 'freshservice/constants/services/create-form';
export default class ModuleAmsServicesCreateFormComponent extends Component {

	currentLocale;
	createForm = null;
	customFieldPrefix = 'typeFields.';
	serviceCreateFieldsMap = SERVICE_CREATE_FIELDS_MAP;
	privilegedWs = [];
	serviceWorkspaceId;

	@service store;
	@service router;
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service('agents-groups') agentsGroupsService;
	@service('locations') locationsService;
	@service('services') servicesService;
	@service flashMessages;
	@service fetch;

	@tracked generalFormFields = null;
	@tracked customFormFields = null;
	@tracked formSchema = null;
	@tracked modelSchema = null;
	@tracked attachments = A([]);
	@tracked cloudFiles = A([]);
	@tracked isAttachmentDeleted = false;
	@tracked hasServiceComponentsForSelectedWS = false;

	@(task(function* () {
		if (!this.args.isEditMode) {
			this.modelSchema = this.store.createRecord('service');
		} else {
			this.modelSchema = this.args.model;
		}
		this.serviceWorkspaceId = this.modelSchema.workspaceId;
		// Setting selected value for Department
		if(this.modelSchema.departmentId) {
			this.modelSchema.departmentId = {id: this.modelSchema.departmentId, value: this.modelSchema.departmentName}
		}

		// Setting selected value for User
		if(this.modelSchema.userId) {
			this.modelSchema.userId = {id: this.modelSchema.userId, value: this.modelSchema.userName}
		}

		this.cloudFiles = A([...this.modelSchema.cloudFiles.toArray()]);
		this.attachments = A([...this.modelSchema.attachments.toArray()]);

		if (this.agentsGroupsService.isRunning) {
			yield this.agentsGroupsService.taskInstance.then(() => true);
		}
		yield this.locationsService._fetchLocationsTask.perform();
		yield this.loadServiceFields.perform();
	}).restartable()) initTask;

	@(task(function* () {

		const serviceTypeModel =  yield this.servicesService.getServiceAsset.perform();
		const serviceTypes = yield this.servicesService.getServiceTypes.perform();
		if(!this.modelSchema.assetTypeId) {
			this.modelSchema.assetTypeId = serviceTypeModel.id;
		}
		const fieldsHeadersAll = yield this.servicesService.getServiceTypeFields.perform(this.modelSchema.assetTypeId);
		this.pushAssetFormFieldsToStore(fieldsHeadersAll);
		this.modelSchema.impact = this.modelSchema.impact || SERVICE_IMPACT_DEFAULT_VALUE;
		const healthFieldName = `health_${serviceTypeModel.id}`;
		if(!this.modelSchema.typeFields[healthFieldName]) this.modelSchema.typeFields[healthFieldName] = SERVICE_HEALTH_DEFAULT_VALUE;
		// Getting the first two headers 1.General and 2.Assignment. These two headers having default fields for Services.
		let fieldsHeaders = fieldsHeadersAll.slice(0, 2);
		const allowedFields = [];
		fieldsHeaders.forEach((header, index) => {
			if(index > 1) return;
			header.fields.forEach((field) => {
				const fieldNameCamelize = camelize(field.name)
				if (this.serviceCreateFieldsMap[fieldNameCamelize]
						|| (ASSET_DEFAULT_FIELDS_MAP[fieldNameCamelize] && field.required)) {
					const clonedField = deepCloneNestedObject(field);
					clonedField.name = fieldNameCamelize;
					allowedFields.push(clonedField);
				}
			})
		});

		let currentWorkspaceId = null;
		if(this.currentAccount.isMultiWorkspaceMode) {
			const workSpaceField = {
				name: 'workspaceId'
			}
			allowedFields.push(workSpaceField);
			currentWorkspaceId = this.modelSchema.workspaceId || this.privilegedWs.map(({ id }) => +id);
		} else {
			delete this.serviceCreateFieldsMap.workspaceId;
		}

		let health = fieldsHeadersAll.objectAt(2)?.get('fields')?.find((field) => field.name === healthFieldName);
		if(health) {
			health.name = this.customFieldPrefix.concat(health.name);
			allowedFields.push(health);
		}

		const healthNamePrefix = this.customFieldPrefix.concat(healthFieldName);
		//Replace health as 'typeField.health_${serviceModalId}' in createFormSchema(array)
		let healthField = this.createFormSchema.fields.find((field) => field.name === 'health');
		if (healthField)	{
			healthField.name = healthNamePrefix
		}

		//Replace health as 'typeField.health_${serviceModalId}' in SERVICE_CREATE_FIELDS_MAP(object)
		const newFieldMap = {};
		let key = null;
		for(key in this.serviceCreateFieldsMap) {
			if(key === 'health') {
				newFieldMap[healthNamePrefix] = this.serviceCreateFieldsMap[key];
			} else {
				newFieldMap[key] = this.serviceCreateFieldsMap[key];
			}
		}
		this.serviceCreateFieldsMap = newFieldMap;

		const generalFieldResult = fieldsBuilder(allowedFields, this.intl, this.currentAccount, this.currentUser, this.agentsGroupsService, this.locationsService,
			(fields, intl, fieldMap, currentAccount) => {
				const healthField = healthNamePrefix;
				const allowedFieldKeys = Object.keys(this.serviceCreateFieldsMap);
				// To maintain the order of fields we created empty array and used array reduce.
				const fieldsBuild = fields.reduce((result, field) => {
					const fieldConst = this.createFormSchema.fields.find((defaultField) => defaultField.name === field.name)
					switch (field.name) {
						case 'workspaceId':
							field.choices = this.privilegedWs.map(({ id, name, workspaceLogo, preferences }) => ({ id, value: name, name, workspaceLogo, preferences }));
							break;
						case 'assetTypeId':
							field.choices = serviceTypes.filter(({visible}) => visible).map(({ id, name }) => ({ id, value: name }));
							break;
						case 'impact':
							field.choices = field.choices.map(({ label, value }) => ({ id: value, value: label }));
							break;
						case healthField:
							field.choices = field.choices.map((value) => ({ id: value[1], value: value[0] }));
							break;
						case 'groupId':
							field.choices = this.getGroupsChoices(currentWorkspaceId)
							break;
						case 'agentId':
							field.choices = this.getAgentsChoices(this.modelSchema.groupId, currentWorkspaceId);
							break;
						case 'locationId':
							field.lookupConfig = {data_source: 1};
							break;
						case 'userId':
							field.fieldType = 'default_requester';
							break;
						case 'departmentId':
							field.fieldType = 'default_department';
							break;
						case 'assignedOn':
							fieldConst.fieldOptions = {
								...fieldConst.fieldOptions,
								dateFormat: this.currentAccount.accountDateFormat,
								twentyFourHrFormat: helpdeskTimeFormats[this.currentUser.timeFormat]
							}
							break;
					}

					const fieldType = this.serviceCreateFieldsMap[field.name] || ASSET_DEFAULT_FIELDS_MAP[field.name];
					const fieldBuild = fieldMap[fieldType](field, intl, fieldConst, currentAccount, fields, this.locationsService);
					let index = allowedFieldKeys.indexOf(field.name);
					index = index === -1 ? result.length : index;
					result[index] = { ...fieldBuild, ...fieldConst };
					return result;
				}, Array(allowedFieldKeys.length));
				return fieldsBuild;
			});

		this.generalFormFields = generalFieldResult.fields;
		yield this.loadTypeFields.perform(fieldsHeadersAll);
		return this.generalFormFields;
	}).restartable()) loadServiceFields;

	pushAssetFormFieldsToStore(fieldsHeaders) {
		this.store.pushPayload({
			'asset-form-fields': fieldsHeaders.toArray().flatMap(el => el.fields).map(el => {
				return { ...el, id: el.id || el.name };
			})
		});
	}

	unEscapeNestedChoices(choices = []) {
		choices.forEach((choice) => {
			// Unescape the value of the current choice
			if (choice.id) {
				choice.id = unEscapeSpecialChars(choice.id);
			}

			// If nested_options exist, apply the same logic recursively
			if (choice.nested_options && Array.isArray(choice.nested_options)) {
				this.unEscapeNestedChoices(choice.nested_options);
			}
		});
		return choices;
	}

	@(task(function* (fieldsHeaders) {
		const serviceTypeModel =  yield this.servicesService.getServiceAsset.perform();
		const currentAssetTypeId = this.modelSchema.assetTypeId;
		if (!fieldsHeaders) {
			fieldsHeaders = yield this.servicesService.getServiceTypeFields.perform(currentAssetTypeId);
			this.pushAssetFormFieldsToStore(fieldsHeaders);
		}
		// Removing default fields and getting custom type fields
		fieldsHeaders = fieldsHeaders.toArray().splice(2);
		const customFieldsResult = fieldsHeaders.reduce((acc, header) => {
			let headerFields = deepCloneNestedObject(header.fields);
			// We need not show health status inside service type fields as we are showing outside service type fields.
			if(headerFields?.[0]?.asset_type_id === +serviceTypeModel.id) {
				headerFields = headerFields?.filter((field) => {
						return field.name != `typeFields.health_${serviceTypeModel.id}` && field.name != `health_${serviceTypeModel.id}`;
				});
			}

			//If fields are empty no need to show the type fields section.
			if(!headerFields?.length) return acc;

			const titleField = SERVICE_CUSTOM_TITLE_FIELD(header.fieldHeader);
			const fieldsResult = fieldsBuilder([titleField, ...headerFields], this.intl, this.currentAccount, this.currentUser, this.agentsGroupsService, this.locationsService,
				(fields, intl, fieldMap) => {
					return fields.map((field) => {
						if (!field.name.startsWith(this.customFieldPrefix)) {
							field.name = `${this.customFieldPrefix}${field.name}`;
						}
						if (field.field_type === 'dropdown') {
							field.choices = field.choices?.map((choice) => ({ ...choice, id: choice.label }));
							field.fieldOptions = {
								escapeOptionText: true
							};
						} else if (field.field_type === 'nested_field') {
							field.nestedFields = field.levels?.map((level) => {
								if (!level.name.startsWith(this.customFieldPrefix)) {
									level.name = `${this.customFieldPrefix}${level.name}`;
								}
								level.label = unEscapeSpecialChars(level.label);
								return level;
							});
							field.choices = this.unEscapeNestedChoices(field.choices);
							field.optionLabelPath = 'id';
						} else if(field.field_type === 'number') {
							field.allowNull = !field.required;
						}

						field.disableCamelize = true;
						field.custom = true;
						if (field.label) {
							field.label = unEscapeSpecialChars(field.label);
						}

						const isCustomLookupFieldCheck = isCustomLookupField(field);
						const fieldType = isCustomLookupFieldCheck ? 'auto_complete' : field.field_type;
						let config = field;
						if(isCustomLookupFieldCheck) {
							Object.assign(config, {
								optionTargetPath: 'results',
								optionLabelPath: 'value',
								skipLocationCheck: true,
								fieldOptions: {}
							})
						}

						const fieldBuilderType = SERVICE_CUSTOM_FIELD_TYPE_MAP[fieldType];
						if(!field.lookupConfig && field.lookup_config) {
							field.lookupConfig = field.lookup_config;
						}
						const fieldConf = fieldMap[fieldBuilderType](field, intl, config, this.currentAccount);
						if(fieldBuilderType === 'date-time-field') {
							fieldConf.fieldOptions = {
								...fieldConf.fieldOptions,
								dateFormat: this.currentAccount.accountDateFormat,
								twentyFourHrFormat: helpdeskTimeFormats[this.currentUser.timeFormat]
							}
						}
						fieldConf.dataType = field.data_type;
						return fieldConf;
					});
				});
			acc.push(...fieldsResult.fields);
			return acc;
		}, []);
		this.customFormFields = customFieldsResult;

		this.formSchema = { ...this.createFormSchema, ...{ fields: [...this.generalFormFields, ...customFieldsResult] } };
	}).restartable()) loadTypeFields;

	@(task(function* () {
		const serviceTypeModel =  yield this.servicesService.getServiceAsset.perform();
		const prefixHealthField = this.customFieldPrefix.concat(`health_${serviceTypeModel.id}`);
		this.modelSchema.typeFields = { ...this.modelSchema.typeFields };
		yield this.applyValidations();
		const { validations } = yield this.modelSchema.validate();

		const typeFields = this.modelSchema.typeFields;
		this.modelSchema.typeFields = {};

		this.customFormFields.push(this.generalFormFields.find(field => field.name === prefixHealthField));

		this.customFormFields.forEach((field) => {
			const fieldName = field.name.replace(this.customFieldPrefix, '');
			let value = typeFields[fieldName];

			if (field.inputType === 'number-field') {
				if(typeof value === 'string') {
					value = value ? +value : null;
				}
				set(this.modelSchema.typeFields, fieldName, value)
			}
			// Here static-rich-text-field is for Service sub type title.
			else if (field.inputType != 'static-rich-text-field') {
				set(this.modelSchema.typeFields, fieldName, value);
				if (field.inputType === 'power-select-dependent-field') {
					let currField = field.fields[0];
					for (let level = 0; level < 2 && currField; level++) {
						const nestedFieldName = currField?.name.replace(this.customFieldPrefix, '');
						const nestedFieldValue = typeFields[nestedFieldName];
						set(this.modelSchema.typeFields, nestedFieldName, nestedFieldValue);
						currField = currField.fields[0];
					}
				}
			}
		});

		if (this.modelSchema.hasDirtyAttributes && validations.isValid) {
			this.filterAttachments();
			this.modelSchema.hasErrors = false;
			yield this.modelSchema.save()
				.then(this.onSaveSuccess.bind(this))
				.catch(this.onSaveFailure.bind(this));
		}
	}).restartable()) saveOnSubmit;

	constructor() {
		super(...arguments);
		this.createFormSchema = SERVICE_CREATE_FORM(this.intl);
		this.currentLocale = this.currentUser.language || this.currentAccount.language || 'en';
		if(this.currentAccount.isMultiWorkspaceMode) {
			this.privilegedWs = this.currentUser.getPrivilegedWorkspaces('manage_ci');
		}
	}
	filterAttachments() {
		this.updateCloudAttachments();
		this.updateAttachments();
	}

	updateCloudAttachments() {
		const cloudFiles = this.cloudFiles.filter((file) => !file.id);
		set(this.modelSchema, 'cloudFiles', cloudFiles);
	}
	updateAttachments() {
		const validAttachments = this.attachments
			.filter((file) => !file.limitError && file.id)
			.map((file) => this.store.peekRecord('attachment', file.id));
		set(this.modelSchema,'attachments', validAttachments);
	}

	async applyValidations() {
		const validationsJsonDefault = populateValidations(this.generalFormFields, {
			disableCamelizeForCustomFields: true
		});
		const validationsJsonCustom = populateValidations(this.customFormFields, {
			disableCamelizeForCustomFields: true
		});
		const customNameArr = [];
		this.customFormFields.forEach((field) => {
		if (field.inputType === 'number-field') {
				const options = validationsJsonCustom[field.name][0].options;
				validationsJsonCustom[field.name][0].options = { ...options, message: this.intl.t('fs.services.create_form.mandatory_field')};
				if (!field.required && field.dataType === 'integer') {
					validationsJsonCustom[field.name][0].options = { ...options, integer: true };
				}
			} else if (field.inputType === 'power-select-dependent-field') {
				// Removing validation for empty child field
				if(validationsJsonCustom[field.name]) {
					let currField = field;
					let parentField = null;
					for (let level = 0; level < 3; level++) {
						if(parentField) {
							const fieldName = parentField.name.replace(this.customFieldPrefix, '');
							const modelChoice = parentField.getChoices.find((choice) => {
								return choice.value === this.modelSchema.typeFields[fieldName];
							});
							// Removing validation for child level if choices are empty.
							if(!modelChoice?.dependentIds?.choice?.length && currField?.name && validationsJsonCustom[currField.name]) {
								delete validationsJsonCustom[currField.name];
							}
						}
						parentField = currField;
						currField = currField?.fields[0];
					}
				}
			}
			if(field.required) {
				const options = validationsJsonCustom[field.name].options;
				validationsJsonCustom[field.name].options = { ...options, message: this.intl.t('fs.services.create_form.mandatory_field') };
			}
      customNameArr.push(field.name);
		});
		this.generalFormFields.forEach((field) => {
			if(field.required) {
				const options = validationsJsonDefault[field.name].options;
				validationsJsonDefault[field.name].options = { ...options, message: this.intl.t('fs.services.create_form.mandatory_field') };
			}
		})

		// Disabling validations for unnecessary field (i.e the custom fields of old asset type saved in validators)
		Object.keys(this.modelSchema.typeFields).forEach((field) => {
			const key = this.customFieldPrefix.concat(field);
			let fieldPresent = false;
			fieldPresent = customNameArr.includes(key);
			if (!fieldPresent) {
					validationsJsonCustom[key] = validator('presence', {
						presence: true,
						disabled: true
					});
			}
		})

		const Validations = buildValidations({ ...validationsJsonDefault, ...validationsJsonCustom });
		await this.modelSchema.reopen(Validations);

	}

	onSaveSuccess(createdService) {
		this.newModalActive = false;

		if(this.args.isEditMode) {
			this.args.onSuccess?.();
		} else {
			this.router.transitionTo('services.show', createdService);
		}

    run.later(() => {
      const currentMode = this.args.isEditMode ? 'update' : 'create';
      this.flashMessages.success(this.intl.t(`fs.services.status_texts.${currentMode}_success`));
    }, 100);
	}

	onSaveFailure(err) {
		if(err?.errors?.[0]?.detail?.message){
			this.flashMessages.danger(err.errors[0].detail.message);
		} else {
			const currentMode = this.args.isEditMode ? 'update' : 'create';
			this.flashMessages.danger(this.intl.t(`fs.services.status_texts.${currentMode}_failure`) );
		}
	}

	getGroupsChoices(workspaceId) {
		if(this.currentAccount.isMultiWorkspaceMode && workspaceId) {
			return this.agentsGroupsService.getMappedAllGroupsByWorkspace(+workspaceId);
		} else {
			return this.agentsGroupsService.getMappedAllGroups();
		}
	}

	loadWorkspaceGroupsChoices(newWorkspaceId) {
		const workspaceId = this.modelSchema.workspaceId || newWorkspaceId;

		this.formSchema.fields.some((field) => {
			const isGroupIdField = field.name === 'groupId';

			if (isGroupIdField) {
				workspaceId && set(this.modelSchema, field.name, null);
				set(field, 'getChoices', this.getGroupsChoices(workspaceId));
			}
			return isGroupIdField;
		});
	}

	getAgentsChoices(groupId, workspaceId) {
		let choices = [];
		const isWsIdExist = workspaceId;

		//If Ws is selected
		if(isWsIdExist) {
			choices = this.agentsGroupsService.getMappedAllAgentsByWorkspace(+workspaceId, true)
								?.filter(agent => !agent.deleted);
		}

		// If group is selected
		if(groupId) {
			choices = this.agentsGroupsService
								.getMappedAgentsByGroup(groupId+'')
								?.filter(agent => !agent.deleted);
		}

		//If none selected
		if(!groupId && !isWsIdExist) {
			choices = this.agentsGroupsService.getMappedAllActiveAgents();
		}
		return choices;
	}

	loadAgentsChoices(newGroupId, newWorkspaceId) {
		const groupId = this.modelSchema.groupId || newGroupId;
		const workspaceId = this.modelSchema.workspaceId || newWorkspaceId;
		this.formSchema.fields.some((field) => {
			const isAgentIdField = field.name === 'agentId';
			if (isAgentIdField) {
				if(groupId ||  workspaceId) {
					set(this.modelSchema, field.name, null);
				}
				set(field, 'getChoices', this.getAgentsChoices(groupId, workspaceId));
			}
			return isAgentIdField;
		});
	}

	changeDeptUserSearch(deptObj) {
		this.formSchema.fields.some((field) => {
			const isUserIdField = field.name === 'userId';
			if(isUserIdField) {
				let link = REQUESTER_SEARCH_URL.ALL
				if (deptObj?.id) {
					set(this.modelSchema, field.name, null);
					link = this.intl.formatMessage(REQUESTER_SEARCH_URL.WITH_DEPT, { deptId: deptObj.id });
				}
				set(field, 'link', link);
			}
			return isUserIdField;
		});
	}

	@action
	didInsert() {
		this.initTask.perform();
	}

	@action
	onUpdate(model, fieldName, value, field) {
		if (fieldName.startsWith(this.customFieldPrefix)) {
			const orgFieldName = fieldName.replace(this.customFieldPrefix, '');
			const updatedTypeFields = { ...model.typeFields, [orgFieldName]: value };
			if (['power-select-dependent-field', 'power-select-field'].includes(field?.class)) {
				/**
				 * Here typeFields is an Object. we need to update by creating new object
				 * To avoid change detection error in power select field, we have used run.next
				*/
				run.next(() => {
					this.modelSchema.typeFields = updatedTypeFields;
				});
			} else {
				this.modelSchema.typeFields = updatedTypeFields;
			}
		} else {
			const prevValue = model[fieldName];
			model[fieldName] = value;
			if (fieldName === 'assetTypeId' && prevValue !== value) {
				this.loadTypeFields.perform();
			} else if (fieldName === 'groupId' && prevValue !== value) {
				this.loadAgentsChoices(value, null);
			} else if (fieldName === 'workspaceId' && prevValue !== value) {
				this.loadWorkspaceGroupsChoices(value);
				let workspaceId = this.serviceWorkspaceId?.toString();
				if(workspaceId && workspaceId !== value) {
					isStatusPageComponentAssociated(workspaceId, this.modelSchema.id, this.fetch, this.currentAccount.hasFeature('status_page'))
					.then((isAssociated) => this.hasServiceComponentsForSelectedWS = isAssociated);
				}
				else {
					this.hasServiceComponentsForSelectedWS = false;
				}
				this.loadAgentsChoices(null, value);
			} else if (fieldName === 'departmentId' && prevValue !== value) {
				this.changeDeptUserSearch(value);
			}
		}
	}

	@action
	onFileSelected(selectedFiles) {
		this.attachments.pushObjects(selectedFiles);
		this.modelSchema.send('becomeDirty');
	}

	@action
	onCloudFileSelected(cloudFile) {
		this.cloudFiles.pushObject(cloudFile);
		this.modelSchema.send('becomeDirty');
	}

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
		this.isAttachmentDeleted = true;
		this.modelSchema.send('becomeDirty');
	}

	@action
	deleteCloudFile(targetFile) {
		this.cloudFiles.removeObject(targetFile);
		targetFile.deleteRecord();
		this.isAttachmentDeleted = true;
		this.modelSchema.send('becomeDirty');
	}

	willDestroy() {
		if(this.modelSchema.hasDirtyAttributes) {
			this.modelSchema?.rollbackAttributes();
		}
		if(this.isAttachmentDeleted) {
				this.args.onSuccess?.();
			}
	}
}
