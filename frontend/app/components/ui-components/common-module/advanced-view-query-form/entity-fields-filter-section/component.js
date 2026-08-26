/**
 * USAGE OF THE COMPONENT
 *
 **/

import Component from '@glimmer/component';
import ENV from 'freshservice/config/environment';

import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { run } from '@ember/runloop';

/**** constants ****/
import {
	getFieldNameAlias,
	DEFAULT_STATUS_CHOICES,
	DEFAULT_AGENT_CHOICES,
	DEFAULT_GROUP_CHOICES,
	DEPARTMENT_FIELD_NAMES
} from 'freshservice/constants/module-view';
import {
	ADV_FILTER_AUTOCOMPLETE_FIELD_CONFIGS,
	LOCATION_FIELDS,
	AGENT_DD_FIELD_TYPES,
	GROUP_DD_FIELD_TYPES,
	ASSOCIATION_SEC_CHECKBOX_FIELDS,
	ASSOCIATION_SEC_DD_FIELDS_TO_ADD_EMPTY_CHOICE,
	ONE_CONDITION_RESTRICTED_ASSOCIATIONS,
	ADV_FILTER_DEFAULT_DATE_FIELDS,
	DEVICE42_AUTOCOMPLETE_FIELDS
} from 'freshservice/constants/advanced-view-query-form';
import {
	LIST_VIEW_CHECK_BOX_OPTIONS,
	CUSTOM_DROPDOWN_UNASSIGNED,
	getCustomDropdownUnassigned,
	getCustomLookupUnassigned,
	getCustomDropdownLocationUnassigned
} from 'freshservice/constants/filter-fields-options';
import { SR_TYPES } from 'freshservice/constants/ticket';
import { BUSINESS_AGENT_RESTRICTED_MODULES } from 'freshservice/constants/modules';
import { LOOKUP_DATA_SOURCE_MAP, WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { isWorkspaceMultiSelect, withWorkspaceId } from 'freshservice/utils/module-view';

/**** utils ****/
import { getDateFieldOptions, processNestedFieldChoicesForAdvForm, isApiSourcedAutocompleteField, isEnhancedNestedField, isValidWithNestedValues} from 'freshservice/utils/advanced-view-query-form';
import { excludeBusinessAgents, getAutocompleteSearchUrl, updateUrlsWithWorkspaceIds, createFieldActions } from 'freshservice/utils/workspace';
import translatePaths from 'freshservice/utils/translate-path-value';
import { fetchFieldValueFromAPI } from 'freshservice/utils/autocomplete-field';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { updateAutoCompleteFieldLinkWithWorkspaceId } from 'freshservice/utils/form-field-utils/autocomplete-field-config';


const PCRModules = ['problem', 'change', 'release'];

export default class UiComponentsCommonModuleAdvancedViewQueryFormEntityFieldsFilterSection extends Component {
	/*** services ***/
	@service intl;
	@service moduleFields;
	@service moment;
	@service currentAccount;
	@service agentsGroups;
	@service currentUser;
	@service flashMessages;

	/*** variables ***/
	config = this.args.config;
	entity = this.args.entity;
	listPageFeatures = this.args.listPageFeatures || {};
	advFilterFieldTypeToOperatorMap = this.args.advFilterFieldTypeToOperatorMap;
	advFilterDateOperatorToValueChoicesMap = this.args.advFilterDateOperatorToValueChoicesMap;
	hasDepartmentSearch = this.currentAccount.hasFeature('department_search');
	showUnassignedFilter = this.listPageFeatures?.showUnassignedInFilters;
	fieldNameDropdownChoices = [];
	advFilterFieldTypeMap = this.args.advFilterFieldTypeMap;
	autoCompleteFieldsConfig = ADV_FILTER_AUTOCOMPLETE_FIELD_CONFIGS(this.intl, this.currentAccount, this.args.workspaceId, this.config.module, this.args.selectedWorkspaces);
	shouldRestrictBusinessAgents = BUSINESS_AGENT_RESTRICTED_MODULES.includes(this.entity);

	@extendForMSP(EXTENSION_TYPE.PARENT)
	@tracked includeWorkspaceSpecificGroupAgents = false;

	/*** tracked variables ***/
	@tracked moduleFieldsConfigurations = [];
	@tracked filterConditions = [];
	@tracked fieldRemainingChoices = [];
	@tracked ruleFieldInitiallyOpened = false;
	@tracked ruleConditionInitiallyOpened = false;

	/**** getters ****/
	get restrictAddCondition() {
		return ONE_CONDITION_RESTRICTED_ASSOCIATIONS[this.config.module]?.includes(this.entity) && this.filterConditions.length >= 1;
	}

	get hideAddBtn() {
		return this.fieldRemainingChoices.length === 0;
	}

	get workspaceId() {
		return this.args.workspaceId;
	}

	get isWorkspaceMultiSelect() {
		return isWorkspaceMultiSelect(this.currentAccount, this.config.module) && Array.isArray(this.args.selectedWorkspaces);
	}

	/**
	 * Creates field actions for form fields that require workspace-specific name display.
	 *
	 * @returns {Object} actions - Object mapping field property names to their action handlers
	 * @returns {Function} actions[propertyName].overrideSearchResults - Custom search filter function
	 */
	get fieldActions() {
		const fields = this.moduleFieldsConfigurations || [];
		const fieldNameAlias = getFieldNameAlias(this.config.module);
		return createFieldActions(fields, fieldNameAlias, this.currentAccount);
	}

	get shouldFilterAgentsBySelectedWorkspaces() {
		return this.isWorkspaceMultiSelect && Array.isArray(this.args.selectedWorkspaces) && this.args.selectedWorkspaces?.length > 1;
	}

	/**** constructor ****/
	constructor() {
		super(...arguments);

		this.loadFormData();
	}

	/**** functions ****/
	setWorkspaceIdToFilterAG() {
		this.autoCompleteFieldsConfig = ADV_FILTER_AUTOCOMPLETE_FIELD_CONFIGS(
			this.intl,
			this.currentAccount,
			this.workspaceId,
			this.config.module,
			this.args.selectedWorkspaces
		);
		if(this.currentAccount.isMultiWorkspaceMode){
			// to filter agents and groups in formCallback
			let workspaceId = +this.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID;
			if(workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID){// all workspaces is selected
				const workspacePrivilege = this.config.workspacePrivilege;
				let allowedWorkspaceIds = this.currentUser.userData.privileged_workspaces[workspacePrivilege];
				if(this.shouldFilterAgentsBySelectedWorkspaces) {
					const selectedWorkspaceIds = this.args.selectedWorkspaces.map(withWorkspaceId(id => +id));
					this.agentsGroups.selectedWorkspaceId = allowedWorkspaceIds.filter(wsId => selectedWorkspaceIds.includes(wsId));
				}
				else {
					this.agentsGroups.selectedWorkspaceId = allowedWorkspaceIds;
				}
			} else {
				this.agentsGroups.selectedWorkspaceId = workspaceId;
			}
		} else {
			this.agentsGroups.selectedWorkspaceId = PRIMARY_WORKSPACE_DISPLAY_ID;
		}
	}

	updateEntityFilterConditionToParent(isFilterModified) {
		this.args.onFilterUpdate(this.filterConditions, this.entity, isFilterModified);
	}

	constructFilterData() {
		let filterConditions = [];
		let queryHash = this.args.queryHash;
		filterConditions = queryHash?.map((query) => {
			let field = this.fieldNameDropdownChoices.find((choice) => choice.value === query.condition);

			// Add a check for undefined field (could be deleted or not present in WS)
			if (!field) {
				return null; // Skip this entry if fieldConfigs is undefined
			}

			let fieldConfigs = this.moduleFieldsConfigurations.find((choice) => choice.value === query.condition);
			let conditionOption = fieldConfigs.operatorChoices.find((choice) => choice.value === query.operator);

			let fieldFilterData = {
				fieldName: query.condition,
				selectedFieldChoice: [field],
				conditionName: query.operator,
				selectedConditionChoice: [conditionOption]
			}

			if(fieldConfigs.nestedFields?.length) {
				this.constructNestedFieldFilterData(fieldConfigs, query, queryHash, fieldFilterData);
			}
			else if(fieldConfigs.isEnhancedNestedField) { // need to find the nested field which was selected and add key choices, operator choices to the nested_field_level_2
				this.constructEnhancedNestedFieldFilterData(fieldConfigs, query, fieldFilterData)
			}
			else if(isApiSourcedAutocompleteField(fieldConfigs.value)){
				this.setValueFromAPI(fieldConfigs.value, false);
			}

			return fieldFilterData;
		}).filter(Boolean); // To filter out the null entries caused by skipping

		return filterConditions;
	}

	constructEnhancedNestedFieldFilterData(fieldConfigs, query, fieldFilterData){ // need to find the nested field which was selected and add key choices, operator choices to the nested_field_level_2
		const nestedField = query.nested_fields[0];
		const selectedFieldChoice = fieldConfigs.choices.find(choice => choice.value === query.value).nested_selection_fields.find(selection => selection.name === nestedField.condition);
		const selectedConditionChoice = this.advFilterFieldTypeToOperatorMap[this.advFilterFieldTypeMap['default_'+nestedField.condition]].find(operator => operator.value === nestedField.operator)
		fieldFilterData['nested_field_level_2'] = {
			fieldName: nestedField.condition,
			keyChoices: fieldConfigs.choices.find(choice => choice.value === query.value).nested_selection_fields.map(({ name, label }) => ({ text: label, value: name })),
			selectedFieldChoice: [{
				text: selectedFieldChoice.label,
				value: selectedFieldChoice.name
			}],
			operatorChoices: this.advFilterFieldTypeToOperatorMap[this.advFilterFieldTypeMap["default_"+nestedField.condition]],
			conditionName: nestedField.operator,
			selectedConditionChoice: [selectedConditionChoice]
		}
		fieldFilterData['nestedFields'] = this.setRemainingEnhancedNestedFieldChoices(fieldFilterData['nested_field_level_2'].keyChoices, fieldFilterData['nested_field_level_2'].fieldName);
		if (DEVICE42_AUTOCOMPLETE_FIELDS.includes(nestedField.condition) && nestedField.value ) {
			this.setValueFromAPI(nestedField.condition, true); // Only IDs will be available. Need to fetch selected value names from API
		}
	}

	setValueFromAPI(fieldName, isNested){ // For autocomplete fields, if the value details are not provided in filters meta, we can use this function to get details from API
		if (this.args.formModel[fieldName].length && typeof this.args.formModel[fieldName]?.[0] === 'object') {
			return;
		}
		fetchFieldValueFromAPI(fieldName, this.args.formModel[fieldName])
			.then(response => {
				this.args.setFormModelData(fieldName, response);
				const advancedQueryHash = this.args.selectedView.advancedQueryHash;
				const fields = advancedQueryHash['any'] || advancedQueryHash['all'] || [];
				if (isNested){
					const itamField = fields.find(field => isEnhancedNestedField(field.condition));
					itamField['nested_fields'][0]['value'] = response;
				} else {
					const itamField = fields.find(field => field.condition === fieldName);
					itamField['value'] = response;
				}
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}

	setRemainingFieldChoices() {
		this.fieldRemainingChoices = this.fieldNameDropdownChoices.filter((choice) => {
			return !this.filterConditions.some(selectedChoice => selectedChoice.fieldName == choice.value);
		});
	}

	processEntityFields() {
		let entityFields = [];
		if(this.entity == this.config.module) {
			//Processing for module form fields
			entityFields = this.moduleFields[`${this.entity}FormFields`];

			/** Enable below code when extending Adv filter for archived view or any other restricted views **/
			// if(this.selectedView && this.config.restrictedFilterViews?.includes(this.selectedView.id)) {
			// 	// skipping custom plus few default fields for restricted views
			// 	entityFields = entityFields.filter(field => field.defaultField && !this.config.skippedFieldsForRestrictedViews.includes(field.fieldType));
			// }

		} else {
			entityFields = this.args.associationEntitiesFormFields[this.entity];
		}

		if(entityFields?.length) {
			// Sorting fields alphabetically
			// If label is undefined, consider it an empty string and place fields without label at the end - fields which are not displayed in the form(ex: watcher fields)
			const orderedFields = entityFields.sort((a, b) => {
				const fieldA = (a.label || '').toLowerCase();
				const fieldB = (b.label || '').toLowerCase();

				return fieldA === '' ? 1 : fieldB === '' ? -1 : fieldA.localeCompare(fieldB);
			});

			this.processEntityFormFields(orderedFields);
		}
	}

	removeIncompleteFieldError(index) {
		if(this.args.incompleteFieldIndices?.includes(index)) {
			this.args.removeIncompleteFieldIndex(this.entity, index);
		}
	}

	/**** actions ****/
	@action
	loadFormData() {
		this.setWorkspaceIdToFilterAG();
		this.processEntityFields();
		this.filterConditions = this.constructFilterData();
		this.updateEntityFilterConditionToParent(false);
		this.setRemainingFieldChoices();
		this.ruleFieldInitiallyOpened = false;
		this.ruleConditionInitiallyOpened = false;
	}

	@action
	onAddAction() {
		const isEmptyRowExist = this.filterConditions.find(field => field.fieldName === '');
		if(!isEmptyRowExist) {
			const newRowData = { fieldName: '', selectedFieldChoice: [] };
			this.filterConditions = [...this.filterConditions, newRowData];
			this.ruleFieldInitiallyOpened = true;
			this.ruleConditionInitiallyOpened = false;
		}
		this.updateEntityFilterConditionToParent(true);
	}

	@action
	onDeleteAction(index, isNestedField, level) {
		let filterData = this.filterConditions[index];
		if(filterData.fieldName) {
			if(isNestedField) {
				this.handleNestedFieldDeletion(index, level, filterData);
			} else {
				this.args.setFormModelData(filterData.fieldName, undefined);//removing the value from form model
				this.filterConditions.splice(index, 1);
			}
		} else {
			this.filterConditions.splice(index, 1);
		}

		this.filterConditions = [...this.filterConditions];
		this.setRemainingFieldChoices();
		this.updateEntityFilterConditionToParent(true);
		this.removeIncompleteFieldError(index);
		if(this.entity !== this.config.module && this.filterConditions.length === 0) {
			this.args.removeEntitySection(this.entity);
		}
	}

	@action
	onFieldChoiceUpdate(index, selectedFieldName) {
		const field = this.fieldNameDropdownChoices.find(item => item.value === selectedFieldName);
		const newFilterData = {
			fieldName: field.value,
			selectedFieldChoice: [field],
			conditionName: '',
			selectedConditionChoice: []
		};
		this.filterConditions[index] = newFilterData;
		this.filterConditions = [...this.filterConditions];
		this.setRemainingFieldChoices();
		this.ruleFieldInitiallyOpened = false;
		this.ruleConditionInitiallyOpened = true;
		this.updateEntityFilterConditionToParent(true);
	}

	@action
	onEnhancedNestedFieldChoiceUpdate(index, dropDownChoices, selectedFieldName) { // called after nested field's first level choice is updated (eg. Associated inventory fields -> level 1: 'Inventory category' 'is' 'Assets' -> level 2: the nested field will have 'Asset name', 'Type' as dropdown. This function will be called after selecting any of these dropwdown values.
		const nestedSelection = dropDownChoices.find(item => item.value === selectedFieldName);
		const parentField = this.filterConditions[index];
		this.args.formModel[parentField['nested_field_level_2'].fieldName] && this.args.setFormModelData(parentField['nested_field_level_2'].fieldName, undefined);
		let newFilterData = {
			fieldName: parentField.fieldName,
			selectedFieldChoice: parentField.selectedFieldChoice,
			conditionName: parentField.conditionName,
			selectedConditionChoice: parentField.selectedConditionChoice,
			nestedFields: this.setRemainingEnhancedNestedFieldChoices(parentField['nested_field_level_2'].keyChoices, parentField.fieldName) // set remaining choices
		};
		newFilterData['nested_field_level_2'] = {
			fieldName: nestedSelection.value,
			selectedFieldChoice: [nestedSelection],
			conditionName: '',
			selectedConditionChoice: [],
			keyChoices: parentField['nested_field_level_2'].keyChoices,
			operatorChoices: this.advFilterFieldTypeToOperatorMap[this.advFilterFieldTypeMap["default_"+nestedSelection.value]]
		};
		this.filterConditions[index] = newFilterData;
		this.filterConditions = [...this.filterConditions];
		this.updateEntityFilterConditionToParent(true);
	}

	setRemainingEnhancedNestedFieldChoices(allChoices, selectedChoice){ // sets remaining key choices for enhanced nested fields
		return allChoices.filter(item => item.value !== selectedChoice)
	}

	@action
	onConditionChoiceUpdate(index, isNestedField, level, selectedOperatorId) {
		const filterData = this.filterConditions[index];
		const selectedFieldConfig = this.moduleFieldsConfigurations.find(item => item.value === filterData.fieldName);
		const operator = (selectedFieldConfig.isEnhancedNestedField && level != 0 ) ? filterData['nested_field_level_' + level].operatorChoices.find(operator => operator.value === selectedOperatorId) : selectedFieldConfig.operatorChoices.find(operator => operator.value === selectedOperatorId);

		let newFilterData = {
			fieldName: filterData.fieldName,
			selectedFieldChoice: filterData.selectedFieldChoice,
			conditionName: (isNestedField && level != 0) ? filterData.conditionName : selectedOperatorId,
			selectedConditionChoice: (isNestedField && level != 0) ? filterData.selectedConditionChoice : [operator]
		}

		if(isNestedField) {
			this.handleConditionChoiceUpdateForNestedFields(level, selectedOperatorId, operator, filterData, newFilterData);
		}

		this.filterConditions[index] = newFilterData;
		this.filterConditions = [...this.filterConditions];
		this.ruleFieldInitiallyOpened = false;
		this.ruleConditionInitiallyOpened = false;

		this.updateEntityFilterConditionToParent(true);
	}

	@action
	getValueDropdownDetails(selectedFieldChoice, operator) {
		let selectedFieldConfig = this.moduleFieldsConfigurations.find(item => item.value === selectedFieldChoice.value);
		let selectedFieldType = this.advFilterFieldTypeMap[selectedFieldConfig.fieldType];
		let choices;

		if(selectedFieldType == 'date'){
			if(!selectedFieldConfig.dateOnly) selectedFieldType = 'date-time';
			choices = this.advFilterDateOperatorToValueChoicesMap[selectedFieldType]?.[operator];
		}

		let valueDDDetails = {
			valueFieldType: this.advFilterFieldTypeToOperatorMap[selectedFieldType].find(item => item.value === operator).valueFieldType,
			choices: choices || selectedFieldConfig?.choices || []
		}

		return valueDDDetails;
	}

	@action
	getFieldConfigs(fieldName) {
		if(!fieldName) return {};
		let fieldConfig = this.moduleFieldsConfigurations.find(item => item.value === fieldName);
		return {
			url: fieldConfig.link,
			placeholder: fieldConfig.placeholder || this.intl.t('fs.common.type_search'),
			optionsComponent: fieldConfig.optionsComponent || null,
			selectedItemComponent: fieldConfig.selectedItemComponent || null,
			optionTargetPath: fieldConfig.optionTargetPath,
			optionValuePath: fieldConfig.optionValuePath,
			optionLabelPath: fieldConfig.optionLabelPath,
			dateOptions: fieldConfig.dateOptions,
			operatorChoices: fieldConfig.operatorChoices,
			beforeOptionsComponent: fieldConfig.beforeOptionsComponent,
			fieldClasses: fieldConfig.fieldClasses || '',
			isNestedField: fieldConfig.isNestedField,
			nestedSecondLevel: fieldConfig.nestedFields?.find(field => field.level == 2)?.label,
			nestedThirdLevel: fieldConfig.nestedFields?.find(field => field.level == 3)?.label,
			isEnhancedNestedField: fieldConfig.isEnhancedNestedField, // added to identify if enhanced nested field is available for the field
			enhancedNestedFieldsConfig: fieldConfig.enhancedNestedFieldsConfig, // fieldConfig for enhanced nested fields
		}
	}

	@action
	onDateRangeUpdate() {
		//dummy date update fn - need it since date-range expects - need to fix this as optional in form serve later
	}

	@action
	onDateRangeFieldChange(index) {
		this.updateEntityFilterConditionToParent(true);
		this.removeIncompleteFieldError(index);
	}

	@action
	onValueFieldUpdate(index, isNested, parentFieldName, nestedLevel, object, fieldName, value) {
		if(this.args.formModel[fieldName] !== value) {
			this.args.setFormModelData(fieldName, value);
			isNested && this.clearNestedFieldValues(parentFieldName, nestedLevel);
			if(isValidWithNestedValues(parentFieldName) && value ) { // Adds nested field once value is added for parent field. Used where parent and nested field together are considered as a single field.
				this.addNestedField(index, value);
			}
			this.updateEntityFilterConditionToParent(true);
		}
		this.removeIncompleteFieldError(index);
	}

	addNestedField(index, value) { // Adds nested field once value is added for parent field
		const parentField = this.filterConditions[index];
		const fieldConfigs = this.moduleFieldsConfigurations.find(choice => choice.value == parentField.fieldName);
		const parentFieldValue = fieldConfigs.choices.find(choice => choice.value == value)
		const keyChoices = parentFieldValue?.nested_selection_fields?.map(({ name, label }) => ({ text: label, value: name }));
		let newFilterData = {
			fieldName: parentField.fieldName,
			selectedFieldChoice: parentField.selectedFieldChoice,
			conditionName: parentField.conditionName,
			selectedConditionChoice: parentField.selectedConditionChoice,
			nestedFields: keyChoices
		};
		this.clearNestedField(newFilterData, parentField, keyChoices);
		this.filterConditions[index] = newFilterData;
		this.filterConditions = [...this.filterConditions];
	}

	clearNestedField(filterData, parentField, keyChoices){
		this.args.formModel[parentField['nested_field_level_2']?.fieldName] && this.args.setFormModelData(parentField['nested_field_level_2'].fieldName, undefined);
		filterData['nested_field_level_2'] = {
			fieldName: '',
			selectedFieldChoice: [],
			keyChoices: keyChoices,
			operatorChoices: [],
			selectedConditionChoice: ''
		};
	}

	@action
	updateAutocompleteFieldValue(index, object, fieldName, value) {
		this.args.setFormModelData(fieldName,  [...value]);
		this.updateEntityFilterConditionToParent(true);
		this.removeIncompleteFieldError(index);
	}

	@action//for multi select & date range
	onMultiSelectFieldChange(index, object, fieldName, value) {
		this.args.setFormModelData(fieldName, value);
		this.updateEntityFilterConditionToParent(true);
		this.removeIncompleteFieldError(index);
	}

	//Using run.next to avoid the error - "You modified "formModel" twice - since this gets called from selectedValue which has field value as computed property
	@action
	onSelectedOptionNotPresent(object, propertyName) {
		run.next(() => {
			this.args.setFormModelData(propertyName, undefined);
		});
	}

	processEntityFormFields(fields = []) {
		let entityFields = [];
		let fieldNameAlias = {}

		if(this.entity == this.config.module) {
			fieldNameAlias = getFieldNameAlias(this.config.module);
		}

		fields.map(field => {
			let fieldConfig = {};
			fieldConfig.fieldType = field.fieldType || field.field_type;//fieldType is used for module form fields(ember store) and field_type is used for association section(no store)
			if(fieldConfig.fieldType in this.advFilterFieldTypeMap) {
				fieldConfig.text = field.label;
				fieldConfig.value = fieldNameAlias?.[field.name] || field.name;
				fieldConfig.dateOnly = field.dateOnly;
				fieldConfig.choices = field.choices;

				fieldConfig.operatorChoices = this.advFilterFieldTypeToOperatorMap[this.advFilterFieldTypeMap[fieldConfig.fieldType]];

				if(fieldConfig.fieldType === 'default_ticket_type') {
					fieldConfig.optionValuePath = 'value';
					fieldConfig.optionLabelPath = 'label';

					fieldConfig.choices.forEach(choice => {
						if(choice.value === 'Incident') {
							set(choice, 'label', this.intl.moduleName('incident', { capital: true }));
						} else if(choice.value === 'Service Request') {
							set(choice, 'label', this.intl.moduleName('service_request', { capital: true }));
						} else if(choice.value === 'Major Incident') {
							set(choice, 'label', this.intl.moduleName('major_incident', { capital: true }));
						} else if(choice.value === 'Alert') {
							set(choice, 'label', this.intl.moduleName('alert'));
						} else if(SR_TYPES.includes(choice.value)) {
							set(choice, 'label', this.intl.t(`fs.modules.${choice.value}`));
						}
					});
				}

				if((fieldConfig.fieldType === 'default_category' || fieldConfig.fieldType === 'nested_field')) {
					fieldConfig.optionValuePath = 'value';
					fieldConfig.optionLabelPath = 'label';
					fieldConfig.isNestedField = true;

					fieldConfig.nestedFields = field.nestedFields.map(nestedField => {
						return {
							...nestedField,
							text: nestedField.label,
							value: nestedField.name
						};
					});
					if(this.showUnassignedFilter) {
						fieldConfig.choices = processNestedFieldChoicesForAdvForm(field.choices, this.showUnassignedFilter, this.intl);
					}
				}

				if(fieldConfig.fieldType === 'default_associated_itam_category') {
					fieldConfig.optionValuePath = 'value';
					fieldConfig.optionLabelPath = 'label';
					fieldConfig.isEnhancedNestedField = true;
					fieldConfig.isNestedField = true;
					fieldConfig.choices = field.choices;
					fieldConfig.enhancedNestedFieldsConfig = {}; // fieldConfigs for nested fields
					fieldConfig.choices.forEach(choice => {
						choice.nested_selection_fields.forEach(nested_selection => {
							const enhancedNestedFieldsConfig = this.autoCompleteFieldsConfig[nested_selection.field_type];
							if (enhancedNestedFieldsConfig){
								const optionTargetPath = enhancedNestedFieldsConfig.optionTargetPath || null;
								const optionLabelPath = enhancedNestedFieldsConfig.optionLabelPath || '';
								fieldConfig.enhancedNestedFieldsConfig[nested_selection.field_type] = {
									url: enhancedNestedFieldsConfig.link,
									placeholder: this.intl.t('fs.form.dropdown.type_to_search'),
									optionTargetPath: optionTargetPath,
									optionLabelPath: optionLabelPath
								}
							}
						});
					});
				}

				if(field.name === 'status') {
					if(PCRModules.includes(this.entity)) { //TODO: FS-129510 : Bring parity for Problem fields with ticket filter fields post ember problem complete migration. Currently maintaining parity with Problem legacy
						fieldConfig.choices = A([ ...field.choices]);
					} else {//Adds 'All unresolved' option to the status filter
						fieldConfig.choices = A([...translatePaths(DEFAULT_STATUS_CHOICES, this.intl), ...field.choices]);
					}
				}

				if(field.name === 'source') {
					fieldConfig.choices = fieldConfig.choices.filter(choice => choice.visible);
				}

				if(fieldConfig.fieldType === 'custom_checkbox' || ASSOCIATION_SEC_CHECKBOX_FIELDS.includes(fieldConfig.fieldType)) {
					fieldConfig.optionLabelPath = 'label';
					fieldConfig.optionValuePath = 'value';
					fieldConfig.choices = [...translatePaths(LIST_VIEW_CHECK_BOX_OPTIONS, this.intl)];
				}

				if(fieldConfig.fieldType === 'custom_lookup' || fieldConfig.fieldType === 'custom_multi_lookup') {
					fieldConfig.link = isWorkspaceMultiSelect(this.currentAccount, this.config.module)
						? updateUrlsWithWorkspaceIds(this.args.selectedWorkspaces, field.lookupConfig, this.currentAccount)
						: field.lookupConfig?.link;

					updateAutoCompleteFieldLinkWithWorkspaceId(fieldConfig, field, this.currentAccount);

					if(this.showUnassignedFilter) {
						fieldConfig.beforeOptionsComponent = 'ui-components/dropdown/empty-option';
						fieldConfig.fieldClasses = 'empty-option-dropdown';
						fieldConfig.optionsComponent = WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION;
					  fieldConfig.selectedItemComponent = WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION;
						fieldConfig.dataSource = field.lookupConfig?.data_source;
					}
				}

				if (LOOKUP_DATA_SOURCE_MAP[field.lookupConfig?.data_source] === 'locations') {
					fieldConfig.optionLabelPath = 'name';
					fieldConfig.optionValuePath = 'id';
					fieldConfig.choices = this.args.locationChoices;
					const isWsMulti = isWorkspaceMultiSelect(this.currentAccount, this.config.module) && this.currentAccount.msp;
					// TODO: Need to remove this account mode check once location fields are added to autocomplete fields for ITSM
					fieldConfig.optionsComponent = isWsMulti ? WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION : 'ui-components/dropdown/location';
					if (isWsMulti) {
						fieldConfig.optionLabelPath = 'value';
						fieldConfig.selectedItemComponent = WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION;
					}

					if(field.lookupConfig?.data_source) {
						fieldConfig.dataSource = field.lookupConfig.data_source;
					} else if(this.showUnassignedFilter){
						// Adding {empty} option to the filter choices of association section location fields
						let emptyOption = getCustomDropdownLocationUnassigned(this.intl);
						fieldConfig.choices = [emptyOption, ...fieldConfig.choices];
					}
				}

				if (this.config.module === 'change' && fieldConfig.fieldType === 'default_change_type'){
					fieldConfig.choices = fieldConfig.choices.filter(choice => choice.visible);
				}

				if (fieldConfig.fieldType === 'custom_dropdown' || fieldConfig.fieldType === 'custom_multi_select_dropdown') {
					if(this.showUnassignedFilter && field.lookupConfig?.data_source && LOOKUP_DATA_SOURCE_MAP[field.lookupConfig.data_source] === 'locations'){
						// Adding {empty} option to the filter choices
						let emptyOption = getCustomDropdownLocationUnassigned(this.intl);
						fieldConfig.choices = [emptyOption, ...fieldConfig.choices];
					} else if(!field.lookupConfig){
						fieldConfig.optionLabelPath = 'label';

						if(this.config.module === 'change' && fieldConfig.fieldType === 'custom_multi_select_dropdown') {
							fieldConfig.optionValuePath = 'display_id';
						}

						if(fieldConfig.fieldType === 'custom_dropdown') {
							fieldConfig.optionValuePath = 'value';
							if(this.showUnassignedFilter) {
								fieldConfig.choices = [translatePaths({...CUSTOM_DROPDOWN_UNASSIGNED}, this.intl), ...field.choices];
							}
						} else if(this.showUnassignedFilter) {
							if (this.config.module === 'change' && fieldConfig.fieldType === 'custom_multi_select_dropdown') {
								let emptyOption = getCustomDropdownUnassigned(this.intl);
								emptyOption['display_id'] = -1;
								fieldConfig.choices = [emptyOption, ...field.choices];
							}
							else {
								fieldConfig.choices = [getCustomDropdownUnassigned(this.intl), ...field.choices];
							}
						}
					}
				}

				if(this.showUnassignedFilter && ASSOCIATION_SEC_DD_FIELDS_TO_ADD_EMPTY_CHOICE.includes(fieldConfig.fieldType)) {
					fieldConfig.choices = [getCustomLookupUnassigned(this.intl), ...field.choices];
				}

				if(fieldConfig.fieldType in this.autoCompleteFieldsConfig) {
					let autoCompleteFieldConfig = this.autoCompleteFieldsConfig[fieldConfig.fieldType];
					if (typeof autoCompleteFieldConfig === 'function') {
						fieldConfig.link = getAutocompleteSearchUrl({ workspaceId: this.workspaceId, module: this.entity, path: 'tags', setHost: true, currentAccount: this.currentAccount });
					}
					else {
						fieldConfig.link = autoCompleteFieldConfig.link;
					}
					fieldConfig.placeholder = autoCompleteFieldConfig.placeholder;
					fieldConfig.optionsComponent = autoCompleteFieldConfig.optionsComponent;
					if(autoCompleteFieldConfig.optionTargetPath) {
						fieldConfig.optionTargetPath = autoCompleteFieldConfig.optionTargetPath;
					}
					if(autoCompleteFieldConfig.optionLabelPath) {
						fieldConfig.optionLabelPath = autoCompleteFieldConfig.optionLabelPath;
					}
					if(autoCompleteFieldConfig.addEmptyOption && this.showUnassignedFilter) {
						fieldConfig.beforeOptionsComponent = 'ui-components/dropdown/empty-option';
						fieldConfig.fieldClasses = 'empty-option-dropdown';
					}
					if(autoCompleteFieldConfig.selectedItemComponent) {
						fieldConfig.selectedItemComponent = autoCompleteFieldConfig.selectedItemComponent;
					}
				}

				if(fieldConfig.value === 'department_id') {
					fieldConfig.label = ENV.APP.mspEnabled ? this.intl.t('fs.modules.Companies') : this.intl.t('fs.modules.Departments');
				}

				if(DEPARTMENT_FIELD_NAMES.includes(fieldConfig.value)) {
					if(this.hasDepartmentSearch) {
						if (this.showUnassignedFilter) {
							//	Adding "(empty)" option when department is rendered as autocomplete
							fieldConfig.beforeOptionsComponent = 'ui-components/dropdown/empty-option';
							fieldConfig.fieldClasses = 'empty-option-dropdown';
						}
					} else {
						if (this.showUnassignedFilter) {
							//	Adding "(empty)" option when department is rendered as multi-select-dropdown-field
							fieldConfig.choices = A([getCustomLookupUnassigned(this.intl), ...field.choices]);
						}
					}
				}

				// TODO: Need to remove this account mode check once location fields are added to autocomplete fields for ITSM
				if(!this.currentAccount.msp && LOCATION_FIELDS.includes(fieldConfig.fieldType)) {
					fieldConfig.optionLabelPath = 'name';
					fieldConfig.optionValuePath = 'id';
					fieldConfig.choices = this.args.locationChoices;
					delete fieldConfig.selectedItemComponent;
				}

				if(fieldConfig.fieldType === 'default_group' && this.agentsGroups.selectedWorkspaceId) { // display workspace specific groups for multiWS accounts for module's group field
						let workspaceGroups = this.agentsGroups.getMappedAllGroupsByWorkspace(this.agentsGroups.selectedWorkspaceId);
						if(workspaceGroups.length) {
							fieldConfig.choices = A([...translatePaths(DEFAULT_GROUP_CHOICES, this.intl), ...workspaceGroups]);
						} else {
							fieldConfig.choices = A([...translatePaths(DEFAULT_GROUP_CHOICES, this.intl)]);
						}
				} else if(GROUP_DD_FIELD_TYPES.includes(fieldConfig.fieldType)){//display all groups for non multiWS accounts and for association section agent dd fields
					if(this.agentsGroups.groups.length) {
						fieldConfig.choices = A([...translatePaths(DEFAULT_GROUP_CHOICES, this.intl), ...this.agentsGroups.getMappedAllGroups()]);
					} else {
						fieldConfig.choices = A([...translatePaths(DEFAULT_GROUP_CHOICES, this.intl)]);
					}
				}

				if (AGENT_DD_FIELD_TYPES.includes(fieldConfig.fieldType)) {
					let agentsToShow = [];

					if (fieldConfig.fieldType === 'default_agent' && this.agentsGroups.selectedWorkspaceId) { // display workspace specific agents for multiWS accounts for module's agent field
						agentsToShow = this.agentsGroups.getMappedAllAgentsByWorkspace(this.agentsGroups.selectedWorkspaceId, true, false, true, null, true, this.shouldFilterAgentsBySelectedWorkspaces || this.includeWorkspaceSpecificGroupAgents);
					} else if (this.agentsGroups.agents.length) { //display all agents for non multiWS accounts and for association section agent dd fields
						agentsToShow = this.agentsGroups.getMappedAllAgents();
					}

					// Restrict business agents if applicable
					if (this.shouldRestrictBusinessAgents) {
						agentsToShow = excludeBusinessAgents(agentsToShow);
					}

					// Set field choices with translated default agents and any applicable agents
					fieldConfig.choices = A([
						...translatePaths(DEFAULT_AGENT_CHOICES, this.intl),
						...(agentsToShow.length ? agentsToShow : [])
					]);

					// Append "me" and "deactivated" labels
					if(fieldConfig.choices.length) {
						fieldConfig.choices.forEach(choice => {
							if (choice.id === +this.currentUser.userId) {
								choice.value = `${choice.value} (${this.intl.t('fs.common.me')})`;
							}
							if (choice.deleted) {
								choice.value = `${choice.value} (${this.intl.t('fs.common.deactivated')})`;
							}
						});
					}
				}

				if(ADV_FILTER_DEFAULT_DATE_FIELDS.includes(field.name) || fieldConfig.fieldType === 'custom_date') {
					fieldConfig.dateOptions = getDateFieldOptions(true, this.currentAccount, this.currentUser, this.intl);
				}

				if((field.name === 'planned_start_date' || field.name === 'planned_end_date') && this.currentAccount.hasFeature('workload_management')) {
					fieldConfig.dateOptions = getDateFieldOptions(true, this.currentAccount, this.currentUser, this.intl);
				}

				if (fieldConfig.fieldType === 'default_change_window') {
					fieldConfig.choices = A([...this.args.moduleService.maintenanceWindows]);
					if (this.showUnassignedFilter) {
						fieldConfig.choices = [getCustomLookupUnassigned(this.intl), ...fieldConfig.choices];
					}
					fieldConfig.optionLabelPath = 'name';
					fieldConfig.optionsComponent = 'ui-components/dropdown/options-component/change-window'
				}

				entityFields.push(fieldConfig);
			}
		});

		this.moduleFieldsConfigurations = entityFields;
		this.fieldNameDropdownChoices = entityFields.map(({ text, value }) => ({ text, value }));
	}

	/*** Nested Field Component Code ***/

	@action
	addNestedRule(index, level) {
		let nestedFieldRow = this.filterConditions[index];
		let fieldConfigs = this.moduleFieldsConfigurations.find(choice => choice.value == nestedFieldRow.fieldName);

		if(fieldConfigs.nestedFields?.length) {
			let nestedField = fieldConfigs.nestedFields.find((nestedField) => nestedField.level == level);

			let newFilterData = {
				fieldName: nestedFieldRow.fieldName,
				selectedFieldChoice: nestedFieldRow.selectedFieldChoice,
				conditionName: nestedFieldRow.conditionName,
				selectedConditionChoice: nestedFieldRow.selectedConditionChoice,

			};
			if(level == 2) {
				newFilterData['nested_field_level_' + level] = {
					fieldName: nestedField.value,
					selectedFieldChoice: [nestedField]
				};
			} else if(level == 3) {
				newFilterData['nested_field_level_2'] = {
					fieldName: nestedFieldRow['nested_field_level_2'].fieldName,
					selectedFieldChoice: nestedFieldRow['nested_field_level_2'].selectedFieldChoice,
					conditionName: nestedFieldRow['nested_field_level_2'].conditionName,
					selectedConditionChoice: nestedFieldRow['nested_field_level_2'].selectedConditionChoice
				}

				newFilterData['nested_field_level_' + level] = {
					fieldName: nestedField.value,
					selectedFieldChoice: [nestedField]
				};
			}
			this.filterConditions[index] = newFilterData;
			this.filterConditions = [...this.filterConditions];
			this.updateEntityFilterConditionToParent(true);
		}
		this.ruleFieldInitiallyOpened = false;
		this.ruleConditionInitiallyOpened = false;
	}

	@action
	getNestedDropdownChoices(fieldName, level, parentFieldChoice) {
		let fieldConfig = this.moduleFieldsConfigurations.find(item => item.value === fieldName);
		let firstLevelFieldConfig = fieldConfig?.choices?.find(item => item.value === this.args.formModel[fieldName]);
		if(level == '2') {
			let nested_options = [];
			if (fieldConfig.isEnhancedNestedField){ // Adding key choices for enhanced nested field
				const nestedFieldName = this.filterConditions[0]?.nested_field_level_2?.fieldName;
				nested_options = A(firstLevelFieldConfig?.nested_selection_fields.find(field => field.name === nestedFieldName)?.choices || []);
			} else {
				nested_options = firstLevelFieldConfig?.nested_options;
			}
			return nested_options || [];
		}
		if(level == '3') {
			let secondLevelFieldConfig = firstLevelFieldConfig?.nested_options?.find(item => item.value === parentFieldChoice);
			return secondLevelFieldConfig?.nested_options || [];
		}
	}

	handleNestedFieldDeletion(index, level, filterData) {
		if (level == 2) {

			this.args.setFormModelData(filterData['nested_field_level_2'].fieldName, undefined);//removing level 2 field value from model
			filterData['nested_field_level_3'] && this.args.setFormModelData(filterData['nested_field_level_3'].fieldName, undefined);//removing level 3 field value from model, if any

			let newFilterData = {
				fieldName: filterData.fieldName,
				selectedFieldChoice: filterData.selectedFieldChoice,
				conditionName: filterData.conditionName,
				selectedConditionChoice: filterData.selectedConditionChoice
			}

			this.filterConditions[index] = newFilterData;
		} else if(level == 3) {
			this.args.setFormModelData(filterData['nested_field_level_3'].fieldName, undefined);//removing level 3 field value from model

			let newFilterData = {
				fieldName: filterData.fieldName,
				selectedFieldChoice: filterData.selectedFieldChoice,
				conditionName: filterData.conditionName,
				selectedConditionChoice: filterData.selectedConditionChoice,
				nested_field_level_2: filterData['nested_field_level_2']
			}

			this.filterConditions[index] = newFilterData;
		} else {
			this.args.setFormModelData(filterData.fieldName, undefined);//removing level 1 field value from model
			filterData['nested_field_level_2'] && this.args.setFormModelData(filterData['nested_field_level_2'].fieldName, undefined);//removing level 2 field value from model
			filterData['nested_field_level_3'] && this.args.setFormModelData(filterData['nested_field_level_3'].fieldName, undefined);//removing level 3 field value from model

			this.filterConditions.splice(index, 1);
		}
	}

	handleConditionChoiceUpdateForNestedFields(level, selectedOperatorId, operator, filterData, newFilterData) {
		if(level == 2) {
			newFilterData['nested_field_level_2'] = {
				fieldName: filterData['nested_field_level_2'].fieldName,
				selectedFieldChoice: filterData['nested_field_level_2'].selectedFieldChoice,
				conditionName: selectedOperatorId,
				selectedConditionChoice: [operator]
			}

			//Clearing the form model because the field type can change from single dropdown to multi. Will need to do more handling if we would want to retain the values. Skipping for now since its not worth the code
			this.args.formModel[filterData['nested_field_level_2'].fieldName] && this.args.setFormModelData(filterData['nested_field_level_2'].fieldName, undefined);

			if(selectedOperatorId != 'is') {
				filterData['nested_field_level_3'] && this.args.setFormModelData(filterData['nested_field_level_3'].fieldName, undefined);
			}
			if(isEnhancedNestedField(newFilterData['fieldName']) && newFilterData['nested_field_level_2']){
				this.handleConditionChoiceUpdateForEnhancedNestedFields(filterData, newFilterData, level);
			}
		} else if(level == 3){
			newFilterData['nested_field_level_2'] = {
				fieldName: filterData['nested_field_level_2'].fieldName,
				selectedFieldChoice: filterData['nested_field_level_2'].selectedFieldChoice,
				conditionName: filterData['nested_field_level_2'].conditionName,
				selectedConditionChoice: filterData['nested_field_level_2'].selectedConditionChoice
			}
			newFilterData['nested_field_level_3'] = {
				fieldName: filterData['nested_field_level_3'].fieldName,
				selectedFieldChoice: filterData['nested_field_level_3'].selectedFieldChoice,
				conditionName: selectedOperatorId,
				selectedConditionChoice: [operator]
			}

			//Clearing the form model because the field type can change from single dropdown to multi. Will need to do more handling if we would want to retain the values. Skipping for now since its not worth the code
			this.args.formModel[filterData['nested_field_level_3'].fieldName] && this.args.setFormModelData(filterData['nested_field_level_3'].fieldName, undefined);
		} else {
			if(selectedOperatorId != 'is') {
				filterData['nested_field_level_2'] && this.args.setFormModelData(filterData['nested_field_level_2'].fieldName, undefined);
				filterData['nested_field_level_3'] && this.args.setFormModelData(filterData['nested_field_level_3'].fieldName, undefined);
			}

			//Clearing the form model because the field type can change from single dropdown to multi. Will need to do more handling if we would want to retain the values. Skipping for now since its not worth the code
			this.args.formModel[filterData.fieldName] && this.args.setFormModelData(filterData.fieldName, undefined);
		}
	}

	handleConditionChoiceUpdateForEnhancedNestedFields(filterData, newFilterData, level){ // Setting key choices and operator choices
		newFilterData['nestedFields'] = this.setRemainingEnhancedNestedFieldChoices(filterData['nested_field_level_'+level].keyChoices, newFilterData['nested_field_level_'+level].fieldName);
		newFilterData['nested_field_level_'+level]['keyChoices'] = filterData['nested_field_level_'+level].keyChoices;
		newFilterData['nested_field_level_'+level]['operatorChoices'] = this.advFilterFieldTypeToOperatorMap[this.advFilterFieldTypeMap["default_"+newFilterData['nested_field_level_'+level].fieldName]];
	}

	constructNestedFieldFilterData(fieldConfigs, query, queryHash, fieldFilterData) {
		fieldFilterData.nestedFields = fieldConfigs.nestedFields;
		let secondLevelField = fieldConfigs.nestedFields.find((nestedField) => nestedField.level == 2);
		let secondLevelFieldName = secondLevelField?.name;
		if(secondLevelFieldName) {
			let secondLevelNestedQuery = query.nested_fields?.find((nestedQuery) => nestedQuery.condition === secondLevelFieldName);
			secondLevelNestedQuery = secondLevelNestedQuery || queryHash.find((nestedQuery) => nestedQuery.condition === secondLevelFieldName);//use case : to carry forward nested fields data from basic to adv filters

			if(secondLevelNestedQuery) {
				let secondLevelConditionOption = fieldConfigs.operatorChoices.find((choice) => choice.value === secondLevelNestedQuery.operator);
				fieldFilterData['nested_field_level_2'] = {
					fieldName: secondLevelNestedQuery.condition,
					selectedFieldChoice: [secondLevelField],
					conditionName: secondLevelNestedQuery.operator,
					selectedConditionChoice: [secondLevelConditionOption]
				}
				let thirdLevelField = fieldConfigs.nestedFields.find((nestedField) => nestedField.level == 3);
				let thirdLevelFieldName = thirdLevelField?.name;
				if(thirdLevelFieldName) {
					let thirdLevelNestedQuery = query.nested_fields?.find((nestedQuery) => nestedQuery.condition === thirdLevelFieldName);
					thirdLevelNestedQuery = thirdLevelNestedQuery || queryHash.find((nestedQuery) => nestedQuery.condition === thirdLevelFieldName);
					if(thirdLevelNestedQuery) {
						let thirdLevelConditionOption = fieldConfigs.operatorChoices.find((choice) => choice.value === thirdLevelNestedQuery.operator);
						fieldFilterData['nested_field_level_3'] = {
							fieldName: thirdLevelNestedQuery.condition,
							selectedFieldChoice: [thirdLevelField],
							conditionName: thirdLevelNestedQuery.operator,
							selectedConditionChoice: [thirdLevelConditionOption]
						}
					}
				}
			}
		}
	}

	//If a nested field value is changed, then clear the value of the sub-nested fields from model if the new choices don't have the selected value
	clearNestedFieldValues(parentFieldName, nestedLevel) {
		let fieldConfig = this.moduleFieldsConfigurations.find(item => item.value === parentFieldName);
		if(nestedLevel == 1) {
			let secondLevelField = fieldConfig.nestedFields?.find(subField => subField.level == 2)?.name;
			let thirdLevelField = fieldConfig.nestedFields?.find(subField => subField.level == 3)?.name;
			let secondFieldValue = this.args.formModel[secondLevelField];
			let thirdFieldValue = this.args.formModel[thirdLevelField];
			if(secondFieldValue) {
				const secondLevelChoices = this.getNestedDropdownChoices(parentFieldName, 2, this.args.formModel[parentFieldName]);
				if(!secondLevelChoices.find(choice => choice.value == secondFieldValue)) {
					this.args.setFormModelData(secondLevelField, undefined);
					thirdFieldValue && this.args.setFormModelData(thirdLevelField, undefined);
				} else if(thirdFieldValue){
					const thirdLevelChoices = this.getNestedDropdownChoices(parentFieldName, 3, secondFieldValue);
					if(!thirdLevelChoices.find(choice => choice.value == thirdFieldValue)) {
						this.args.setFormModelData(thirdLevelField, undefined);
					}
				}
			}
		} else if(nestedLevel == 2) {
			let secondLevelField = fieldConfig.nestedFields?.find(subField => subField.level == 2)?.name;
			let thirdLevelField = fieldConfig.nestedFields?.find(subField => subField.level == 3)?.name;
			let secondFieldValue = this.args.formModel[secondLevelField];
			let thirdFieldValue = this.args.formModel[thirdLevelField];
			if(thirdFieldValue){
				const thirdLevelChoices = this.getNestedDropdownChoices(parentFieldName, 3, secondFieldValue);
				if(!thirdLevelChoices.find(choice => choice.value == thirdFieldValue)) {
					this.args.setFormModelData(thirdLevelField, undefined);
				}
			}
		}
	}
}

