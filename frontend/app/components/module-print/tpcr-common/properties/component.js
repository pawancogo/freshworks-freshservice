import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { set, computed } from '@ember/object';
import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { pluralize } from 'ember-inflector';

import TimeUtil from 'freshservice/utils/time-util';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';

import { unescapeHtml, snakeCaseToCamelCase } from 'freshservice/utils/common';
import { deepCloneNestedObject } from 'freshservice/utils/common';

import { BUSINESS_RULES_URL, customFieldNamePrefix, getBRSupportedModules } from 'freshservice/constants/business-rule-executor';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { LOCATION_LOOKUP_API } from 'freshservice/constants/common/form-field-configs/default';
import { MAJOR_INCIDENT } from 'freshservice/constants/tickets/details';
import { NEW_ENTITY_FORM_CALLBACK } from 'freshservice/constants/common/form-callbacks/new-entity';
import { TYPE, GROUP, RESPONDER, DEPARTMENT, TAGS, CATEGORY, PLANNED_EFFORT } from 'freshservice/constants/print/ticket';

const MODULES_WITH_DNFS_FIELDS = ['ticket'];
export default class ModulePrintPropertiesComponent extends Component {

	@service intl;
	@service store;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service fetch;
	@service moment;
	@service dateTimeFormats;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	@service('locations') locationsService;

	fields = {};
	brExecutor;
	fieldActions = {};
	group = { name: '' };
	agent = { name: '' };
	config = this.args.config;
	module = this.config.module;
	hasBRSupport = this.currentAccount.hasFeature('business_rules') && getBRSupportedModules(this.currentAccount).includes(this.module);
	moduleHasDNFSFields = MODULES_WITH_DNFS_FIELDS.includes(this.module);

	@tracked propertiesFieldsData;    

	constructor() {
		super(...arguments);
		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.module)}`);

		this.loadDependencies.perform();
	}

	get modelSchema() {
		return this.args.model;
	}

	get workspaceField() {
		return this.allFields.find(field => field.name === 'workspace_id');
	}

	get allFields() {
		return this.moduleFieldsService[`${this.module}FormFields`];
	}

	get showDueBy() {
		return this.module == 'ticket';
	}

	@(task(function* () {
		yield this.agentsGroupsService.taskInstance;
		let workspaceID = this.modelSchema.workspaceId ? this.modelSchema.workspaceId : null;
		yield this.moduleFieldsService.fetchModuleFields.perform(this.module, null, workspaceID);
		if(this.modelSchema.groupId) {
			this.group = yield this.store.peekRecord('group', this.modelSchema.groupId);
		}
		if(this.modelSchema.responderId) {
			this.agent = yield this.store.peekRecord('agent', this.modelSchema.responderId);
		}
		if (this.hasBRSupport) {
			this.initBusinessRules();
		} else {
			this.renderFields();
		}
	}).drop()) loadDependencies;

	createFieldsObject() {
		const propertiesFields = this.formSchema.fields.sort(({position:a}, {position:b}) => a-b);
		const fieldDetails = [];
		propertiesFields.forEach((field)=>{
			if(!field.hidden) {
				let propertiesField = {
					label: field.label,
					name: field.name
				};
				if(field.defaultField) {
					if(field.name === TYPE) {
						propertiesField['value'] = this.modelSchema.type;
					} else if(field.name === DEPARTMENT) {
						propertiesField['value'] = unescapeHtml(this.modelSchema.department?.name || '');
					} else if(field.name === RESPONDER) {
						if(this.modelSchema.responderName) {
							propertiesField['value'] = unescapeHtml(this.modelSchema.responderName || '');
						} else {
							propertiesField['value'] = unescapeHtml(this.agent?.name || '');
						}
					} else if(field.name === GROUP) {
						propertiesField['value'] = unescapeHtml(this.group.name || '');
					} else if(field.name === TAGS) {
						propertiesField['value'] = (this.modelSchema.tags?.map(tag => tag.value) || []).join(',');
					} else if(field.name === CATEGORY) {
						propertiesField['value'] = this.modelSchema[field.name];
					} else if(this.isDateField(field.inputType)) {
						propertiesField['value'] = this.getDateTimeFormat(this.modelSchema[snakeCaseToCamelCase(field.name)], field.inputType === 'date-field');
					} else if(field.name === PLANNED_EFFORT) {
						propertiesField['value'] = this.modelSchema[snakeCaseToCamelCase(field.name)];
					} else {
						propertiesField['value'] = this.modelSchema[snakeCaseToCamelCase(field.name)+'Name'];
					}
					fieldDetails.push(propertiesField);
				} else {
					propertiesField['value'] = this.getFieldValue(field);
					fieldDetails.push(propertiesField);
				}
				if(field.isNestedField) {
					this.getNestedFields(field, fieldDetails);
				}
			}
			if(field.isSectionField) {
				this.getSectionFields(field, fieldDetails);
			}
		});
		this.propertiesFieldsData = fieldDetails;
		this.args.setDependencyAsLoaded('properties');
	}

	isDateField(fieldType) {
		return ['date-field', 'date-time-split-field'].includes(fieldType);
	}

	getFieldsData(fields, fieldDetails) {
		fields.forEach(nfield => {
			if(!nfield.hidden) {
				let nestedField = {
					label: nfield.label,
					name: nfield.name,
					value: this.getFieldValue(nfield)
				};
				fieldDetails.push(nestedField);
			}
		});
	}

	getNestedFields(field, fieldDetails) {
		// Skip showing Sub-Category field if Category field value is not present
		if(!this.getFieldValue(field)) return;
		const subCategoryFields = field.fields;
		this.getFieldsData(subCategoryFields, fieldDetails);
		// Skip showing Item field if Sub-Category field value is not present
		if(!this.getFieldValue(subCategoryFields[0])) return;
		const itemCategoryFields = subCategoryFields[0].fields;
		this.getFieldsData(itemCategoryFields, fieldDetails);
	}

	getSectionFields(field, fieldDetails) {
		const dyFieldValue = this.getFieldValue(field);
		// Don't show section fields if the parent field was empty
		if(!dyFieldValue) return;
		if(field.fields?.length) {
			const sectionChoice = field.getChoices.find(choice => choice.value === dyFieldValue);
			// Check whether the choice has dynamic section
			if(sectionChoice?.dependentIds) {
				const sectionFields = field.fields.filter(secField => sectionChoice.dependentIds.field.includes(secField.id));
				sectionFields.forEach(sectionField => {
					if (!sectionFields.hidden) {
						fieldDetails.push({
							label: sectionField.label,
							name: sectionField.name,
							value: this.getFieldValue(sectionField)
						});
						if(sectionField.isNestedField) {
							this.getNestedFields(sectionField, fieldDetails);
						}
					}
				})
			}
		}
	}

	getDateTimeFormat(dateTime, isDateOnly) {
		if(!dateTime) return '';
		let format = this.dateTimeFormats.getFormat[isDateOnly ? 'fullDateWithoutTime' : 'dateTimeAtWithoutSecsAt'];
		return TimeUtil.formatDate(dateTime, format, this.moment);
	}

	getFieldValue(field) {
		if(field.defaultField && (field.isNested || field.isSectionField)) {
			return this.modelSchema[snakeCaseToCamelCase(field.name)];
		} else {
			const fieldName = field.name.split('.')[1]; // get joining_date from customFields.joining_date 
			const fieldValue = this.modelSchema.customFields[fieldName];
			if(this.isDateField(field.inputType)) {
				return this.getDateTimeFormat(fieldValue, field.inputType === 'date-field');
			} else {
				if(Array.isArray(fieldValue)) {
					return fieldValue.map(choice => this.getCustomFieldValue(choice)).join(', ');
				}
				return this.getCustomFieldValue(fieldValue);
			}
		}
	}

	getCustomFieldValue(fieldValue) {
		const raw = (fieldValue && (typeof fieldValue === 'object')) ? (fieldValue.value || fieldValue.name) : fieldValue;
		return typeof raw === 'string' ? unescapeHtml(raw) : raw;
	}

	// Business rules related logics
	// eslint-disable-next-line ember/require-computed-property-dependencies
	@computed('moduleFieldsService.moduleFieldsUpdated', 'agentsGroupsService.agentsGroupsUpdated')
	get formSchema() {
		let fields = this.allFields;

		fields = fields.rejectBy('name', 'workspace_id');

		if (fields) {
			let options = {
				module: this.module,
				defaultFieldMap: this.config.fieldsMap,
				excludedFields: this.config.excludedFields,
				fieldConfig: this.config.fieldConfig,
				hasEditPermission: this.config.editable,
				locationLookupApiLink: `${this.fetch.host}${LOCATION_LOOKUP_API}`,
				shouldUsePosition: true,
				isAlert: this.isAlertTicket,
				workspaceId: this.modelSchema.workspaceId,
				subModule: this.modelSchema.type
			}

			// in details page need to show source irrespective of admin setting
			// to show that we are making changes to source field which makes the field dirty
			let sourceField = A(fields).findBy('name', 'source');
			if(sourceField) {
				set(sourceField, 'displayedToAgents', true);
			}

			// final schema after api call
			let schema = fieldsBuilder(
				fields,
				this.intl,
				this.currentAccount,
				this.currentUser,
				this.agentsGroupsService,
				this.locationsService,
				NEW_ENTITY_FORM_CALLBACK.bind(null, options)
			);

			schema.formOptions = {
				reApplyValidations: true,
				allowMissingOrRenamedChoice: true
			};

			// reverting changes done above so model becomes clean
			sourceField && (sourceField.rollbackAttributes());
			if(this.modelSchema.type === MAJOR_INCIDENT) {
				const ticketType = schema.fields.find(field => field.name === 'type');
				if(ticketType.isSectionField) ticketType.fieldClasses = 'section-parent-field';
			}
			return schema;
		}

		// default case
		return { fields: [] };
	}

	initBusinessRules() {

		const prefix = customFieldNamePrefix[this.module],
			url = BUSINESS_RULES_URL({
				moduleType: this.module,
				cfNamePrefix: (prefix ? prefix.formSchema : ''),
				formType: 'edit_form',
				workspaceId: this.modelSchema.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID
			});

		this.fetch.request(url).then((res) => {
			if (!res.business_rules.length) {
				this.renderFields();
				return;
			} 
			const services = {
				intl: this.intl,
				currentUserData: res?.user || {},
				flashMessages: this.flashMessages,
				moduleFields: this.moduleFieldsService,
				currentAccount: this.currentAccount,
				currentUser: this.currentUser,
				currentEntity: deepCloneNestedObject(this.modelSchema),
				agentsGroups: this.agentsGroupsService,
				locationsService: this.locationsService,
				moduleService: this.moduleService
			},
			moduleConfig = {
				module: this.module,
				isBrEditForm: true,
				prefix
			},
			brConfig = { business_rules: res.business_rules, services };

			this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
			this.modelSchema.business_rules = { data: res.business_rules, services };
			this.modelSchema.brFieldStates = this.brExecutor.nonFormSchemaFields;
			this.modelSchema.brExecutor = this.brExecutor;
			this.modelSchema.brExecutor.formSchema = this.formSchema; // used this inside edit form to call properties BR
			this.brExecutor.setFieldActions(this.formSchema, this.fieldActions);
			this.executeBusinessRules(); // apply onload
			this.renderFields();
		});
	}

	executeBusinessRules(trigger, resetFieldStates) {
		this.brExecutor?.execute(this.formSchema, this.modelSchema, trigger, resetFieldStates);
	}

	renderFields() {
		this.createFieldsObject();
	}

}
