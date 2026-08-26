/**
 * USAGE OF THE COMPONENT
 * Advanced view query form
 * Has additional capabilities to filter
 * 1. by entity fields
 * 2. excludes operator
 *
 **/

import EmberObject from '@ember/object';
import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import { isEmpty } from '@ember/utils';

//constants
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import { DEFAULT_CATEGORY } from 'freshservice/constants/tickets/new-ticket';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import {
	USER_FILTER_NEW_LIMIT,
	USER_FILTER_LIMIT,
	getFieldNameAlias,
	DEPARTMENT_FIELD_NAMES,
	AUTOCOMPLETE_FIELDS,
} from 'freshservice/constants/module-view';
import {
	ALL_OR_ANY_OPTIONS,
	ADV_FILTER_FIELD_TYPE_MAP,
	ADV_FILTERS_DATE_OPERATOR_TO_VALUE_CHOICES_MAP,
	ADV_FILTER_FIELD_TYPE_TO_OPERATORS_MAP,
	ENHANCED_NESTED_FIELDS_MAP
} from 'freshservice/constants/advanced-view-query-form';

//utils
import {
	transformQueryHashToAdvancedQueryHash,
	processQueryHashForAdvancedViewQueryForm,
	isEnhancedNestedField,
	isApiSourcedAutocompleteField
} from 'freshservice/utils/advanced-view-query-form';
import { resetFieldValuesByWorkspace } from 'freshservice/utils/workspace';
import { viewAdvancedHashGenerator,
		withWorkspaceId,
		isWorkspaceMultiSelect,
		getProcessedWorkspaceId,
	} from 'freshservice/utils/module-view';
import { deepCloneNestedObject, hookDynamicBannerBasedCalc } from 'freshservice/utils/common';
import AllyUtils from 'freshservice/utils/ally-utils';
import translatePaths from 'freshservice/utils/translate-path-value';


class moduleFilterConditions {
	entity;
	queryHash = [];
	@tracked incompleteFieldIndices = [];
}

export default class UiComponentsCommonModuleAdvancedViewQueryForm extends Component {

	/**** Services ****/
	@service moduleFields;
	@service store;
	@service currentAccount;
	@service currentUser;
	@service agentsGroups;
	@service workspaces;
	@service intl;
	@service moment;
	@service('locations') locationsService;

	/**** variables ****/
	config = this.args.config;
	listPageFeatures = this.args.listPageFeatures || {};
	isMultiWorkspaceMode = this.currentAccount.isMultiWorkspaceMode;
	showWSDropdown = this.isMultiWorkspaceMode;
	allOrAnyOptions = ALL_OR_ANY_OPTIONS;
	module = this.config.module
	isWorkspaceMultiSelectField = isWorkspaceMultiSelect(this.currentAccount, this.module);
	advFilterFieldTypeToOperatorMap = ADV_FILTER_FIELD_TYPE_TO_OPERATORS_MAP(this.intl);
	advFilterDateOperatorToValueChoicesMap = ADV_FILTERS_DATE_OPERATOR_TO_VALUE_CHOICES_MAP(this.intl);
	advFilterFieldTypeMap = ADV_FILTER_FIELD_TYPE_MAP(this.currentAccount);
	advQueryHashFromBasicQueryHash = null;
	fetchWSFieldsTask = null;
	workspaceFieldOptions = this.getWorkspaceFieldOptions();
	associationEntitiesFormFields = this.args.associationEntitiesFormFields || {};
	allAssociationEntityList = Object.keys(this.associationEntitiesFormFields) || [];
	orderOfEntitySections = [this.module, ...this.allAssociationEntityList]; //Rely on BE for the order of showing association sections
	defaultSingleWorkspaceId = PRIMARY_WORKSPACE_DISPLAY_ID;

	/**** Tracked variables ****/
	@tracked selectedView = this.args.selectedView;
	@tracked matchAllOrAny = this.fetchAllOrAnyOption();
	@tracked filtersChanged = false;
	@tracked workspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;
	@tracked errorMap = {};
	@tracked entityFilterSections = [];
	@tracked formModel = null;
	@tracked workspaceChoices = [];
	@tracked isFormInvalid = false;
	@tracked selectedWorkspaces = [];

	/**** getters ****/
	get allWorkspace() {
		translatePaths(ALL_WORKSPACES_OPTION, this.intl);
		return ALL_WORKSPACES_OPTION;
	}

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get selectedWorkspace() {
		return this.workspaceChoices.find(ws => ws.id == this.workspaceId);
	}

	get filterValidations(){
		let validations = buildValidations({
			requester_id: validator('custom-array-length-validator', {
				attributeName: 'requester_id',
				maxLength: this.listPageFeatures.newUserFilterLimitEnabled ? USER_FILTER_NEW_LIMIT : USER_FILTER_LIMIT,
			}),
			created_by: validator('custom-array-length-validator', {
				attributeName: 'created_by',
				maxLength: this.listPageFeatures.newUserFilterLimitEnabled ? USER_FILTER_NEW_LIMIT : USER_FILTER_LIMIT,
			})
		});

		return validations;
	}

	get isFilterQueryDirty() {
		const changedAttributes = this.selectedView.changedAttributes();
		return (
			'advancedQueryHash' in changedAttributes ||
			'queryHash' in changedAttributes
		);
	}

	get isDataLoading() {
		return this.locationsService?.isRunning  || this.fetchWSFieldsTask?.isRunning;
	}

	get isWatchFilter() {
		if(this.selectedView.id === 'monitored_by') return false;
		return this.advancedQueryHashInForm?.all?.some(query => query.condition === 'watcher_ids');
  }

	get advancedQueryHashInForm() {
		return this.selectedView?.advancedQueryHash || this.advQueryHashFromBasicQueryHash;
	}

	/**** Constructor ****/
	constructor() {
		super(...arguments);

		// initialize fetch locations (parity with view-query-form: always load labels for Locations custom field)
		this.locationsService.fetch();

		//On switching to advanced filters, form needs to be filled with filters from basic filters form
		if(!this.selectedView?.advancedQueryHash) {
			this.advQueryHashFromBasicQueryHash = transformQueryHashToAdvancedQueryHash(this.selectedView, this.currentAccount, this.module);
		}

		//If is esm enabled, the advanced query hash will have workspace id. for single workspace, primary WS id query will be present in the query hash
		this.showWSDropdown && this.computeWorkspaceOptions();

		let workspaces = this.fetchSelectedWs();
		this.workspaceId = getProcessedWorkspaceId(workspaces, this.currentAccount, this.module);
		if(this.isMultiWorkspaceMode) {
			//case ex : If user has changed WS in basic form(applied or not applied), then switching back to adv filter needs to fetch the adv's WS form fields
			//case ex : If a page is loaded with basic filter - WS 3, then on view change to a view with advanced filter - WS 4, the form needs to be updated
			if(+this.moduleFields.mostRecentWSForModule[this.module] != +this.workspaceId){
				this.fetchWSFieldsTask = this.fetchWorkspaceFormFieldsTask.perform();
			}
			if(this.isWorkspaceMultiSelectField) {
				this.setSelectedWorkspaces(workspaces);
			}
		}

		this.setupAdvancedFilterForm();

	}
	/**** End of Constructor ****/

	/**** Tasks ****/
	@(task(function* () {
		yield this.moduleFields.fetchModuleFields.perform(this.config.module, null, this.workspaceId);
	}).restartable())
	fetchWorkspaceFormFieldsTask;
  /**** End of Tasks ****/

	/**** Actions ****/
	@action
	onFormInsert() {
		const advanceFilterSidebarEl = document.getElementById('module-adv-view-query-container');
		const filterTypeTogglerEl = document.getElementById('basic-advanced-filter-combo');
		let eleDependencies = [{ el: filterTypeTogglerEl}];
		let dependentElements = [];
		let additionalTopSpacing = 0;

		if(this.args.sidebarFilterTopCalcInfo) {
			const sidebarFilterTopCalcInfo = this.args.sidebarFilterTopCalcInfo;
			dependentElements = sidebarFilterTopCalcInfo.dependentElements;
			additionalTopSpacing = sidebarFilterTopCalcInfo.additionalTopSpacing;
		}

		hookDynamicBannerBasedCalc([{ el: advanceFilterSidebarEl, dependencies: [...eleDependencies, ...dependentElements], additionalTopSpacing }]);
	}

	@action
	onViewChange(viewId) {
		this.filtersChanged = false;
		this.selectedView = this.store.peekRecord(this.config.moduleViewModel, viewId);
		//Make changes to the form if the changed view has advanced query hash form
		if(this.selectedView.advancedQueryHash) {
			this.matchAllOrAny = this.fetchAllOrAnyOption();
			this.fetchWorkspaceFormFields();
			this.setupAdvancedFilterForm();
			this.trackAppliedFilterForSW();
		}
	}

	@action
	onWsChange(ws) {
		this.workspaceId = ws.id;
		this.fetchWorkspaceFormFieldsTask.perform();
		this.handleApplyFilterBtn({ disabled: false });
		this.filtersChanged = true;
	}

	@action
	onMultiSelectWorkspaceChange(_, __, value) {
		this.selectedWorkspaces = value;
		this.workspaceId = getProcessedWorkspaceId(value, this.currentAccount, this.module);
		this.fetchWorkspaceFormFieldsTask.perform();
		resetFieldValuesByWorkspace(
			value,
			this.formModel,
			[...this.moduleFields[`${this.config.module}FormFields`], ...Object.values(this.associationEntitiesFormFields).flat()],
			this.currentAccount
			);
		this.handleApplyFilterBtn({ disabled: false });
		this.filtersChanged = true;
	}

	@action
	onAllOrAnyChange(allOrAny) {
		this.matchAllOrAny = allOrAny;
		this.handleApplyFilterBtn({ disabled: false });
		this.filtersChanged = true;
	}

	//List of entities to be shown under 'add association' btn
	get associationEntityList() {
		//Filter out the sections already added in the UI and show the rest under add-association btn
		let associationEntityList = this.allAssociationEntityList.filter(entity => !this.entityFilterSections.map(section => section.entity).includes(entity));

		//Need to maintain the priority order of the entity list in 'add association' btn list
		return associationEntityList.sort((a, b) => {
			return this.orderOfEntitySections.indexOf(a) - this.orderOfEntitySections.indexOf(b);
		});
	}

	@action
	handleKeyDown(entity, dropdown, e) {
		if (e.key === 'Enter') {
			e.preventDefault();
			this.addAssociationSection(entity, dropdown);
		}
	}

	@action
	addAssociationSection(entity, dropdown) {
		let entitySection = new moduleFilterConditions();
		entitySection.entity = entity;
		entitySection.queryHash = [];
		this.entityFilterSections = [...this.entityFilterSections, entitySection];
		dropdown?.actions?.close();
	}

	//Remove the empty entity section on removal of last filter from the section
	@action
	removeEntitySection(entity) {
		this.entityFilterSections = this.entityFilterSections.filter(instance => instance.entity !== entity);
	}

	@action
	onFilterUpdate(filterQuery, entity, isFiltersModified) {
		if(isFiltersModified) {
			this.filtersChanged = true;
			this.handleApplyFilterBtn({ disabled: false });
		}
		this.entityFilterSections.find(instance => instance.entity === entity).entityFilter = filterQuery;
	}

	@action
	discardViewChanges() {
		this.fetchWorkspaceFormFields();
		this.trackAppliedFilterForSW();

		if (this.filtersChanged && !this.isFilterQueryDirty) {
			this.matchAllOrAny = this.fetchAllOrAnyOption();
			this.setupAdvancedFilterForm();
			this.handleApplyFilterBtn({ disabled: true });
		} else {
			document.querySelector('#view-action-discard')?.click();
		}
		if (document.querySelector('.module-adv-view-query-form-monitored-by')?.classList?.contains('hide')) {
			this.handleWatcherFilterBtn({ hide: false });
		}

		if (this.args.discardCallback) {
			this.args.discardCallback();
		}

		if(this.isWorkspaceMultiSelectField) {
			const workspaces = this.fetchSelectedWs();
			this.setSelectedWorkspaces(workspaces);
		}

		this.filtersChanged = false;
	}

	@action
	discardWatcherChanges() {
		this.handleApplyFilterBtn({ disabled: false });
		this.handleWatcherFilterBtn({ hide: true });
		this.filtersChanged = true;
		this.setFormModelData('watcher_ids', null);
		this.setFormModelData('share_type', null);
	}

	@action
	onFormSubmit(e) {
		e.preventDefault();
	}

	@action
	removeIncompleteFieldIndex(entity, index) {
		let filterSection = this.entityFilterSections.find(instance => instance.entity === entity);
		filterSection.incompleteFieldIndices = filterSection.incompleteFieldIndices.filter(i => i !== index);
	}

	@action
	async applyFilter() {
		this.isFormInvalid = false;
		this.entityFilterSections.forEach((section) => {
			let incompleteFields = [];
			section.entityFilter?.forEach((filterData, index) => {
				let fieldValue = this.formModel[filterData.fieldName];
				let isFieldValueEmpty = (fieldValue == undefined) || (Array.isArray(fieldValue) && !fieldValue.length) || (typeof fieldValue === 'string' && fieldValue.trim() === '');
				if(!filterData.fieldName || !filterData.conditionName || isFieldValueEmpty) {
					incompleteFields.push(index);
				}

				if (filterData.nested_field_level_2) {
					let fieldValue = this.formModel[filterData.nested_field_level_2.fieldName];
					let isFieldValueEmpty = !fieldValue || (Array.isArray(fieldValue) && !fieldValue.length);
					if(!filterData.nested_field_level_2.fieldName || !filterData.nested_field_level_2.conditionName || isFieldValueEmpty) {
						incompleteFields.push(`${index}-2`);
					}
				}

				if (filterData.nested_field_level_3) {
					let fieldValue = this.formModel[filterData.nested_field_level_3.fieldName];
					let isFieldValueEmpty = !fieldValue || (Array.isArray(fieldValue) && !fieldValue.length);
					if(!filterData.nested_field_level_3.fieldName || !filterData.nested_field_level_3.conditionName || isFieldValueEmpty) {
						incompleteFields.push(`${index}-3`);
					}
				}
			});
			if(incompleteFields.length) {
				this.isFormInvalid = true;
			}
			section.incompleteFieldIndices = incompleteFields;
		});
		this.entityFilterSections = this.entityFilterSections;

		let { validations } = await this.formModel.validate();

		this.errorMap = {};

		if (!validations.isValid) {
			this.isFormInvalid = true;
			validations.errors?.forEach((error) => {
				this.errorMap[error.attribute] = error.message
			})
		}
		this.errorMap = this.errorMap;

		if(!this.isFormInvalid) {
			let transformedFormModel = this.getIndexQueryModel(this.formModel);
			let workspaceId = this.isMultiWorkspaceMode ? this.workspaceId : this.defaultSingleWorkspaceId;
			if(this.isWorkspaceMultiSelectField) {
				const workspaces = this.selectedWorkspaces?.length ? this.selectedWorkspaces.map(withWorkspaceId(id => ({id}))) : [{id: GLOBAL_WORKSPACE_DISPLAY_ID}];
				workspaceId = this.isMultiWorkspaceMode ? workspaces : [{id: this.defaultSingleWorkspaceId}];
			}
			this.selectedView.advancedQueryHash = viewAdvancedHashGenerator(transformedFormModel, this.entityFilterSections, this.matchAllOrAny?.id, workspaceId, this.module, this.currentAccount);
			// transition to route from parent component, to fetch new module entity data
			this.args.callback(this.selectedView.advancedQueryHash, true);

			this.handleApplyFilterBtn({ disabled: true });

			this.trackAppliedFilterForSW();

			AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.view_filters_applied'));
		} else {
			document.querySelector('#module-adv-view-query-form .error-in-field')?.scrollIntoView({behavior: 'smooth'});
		}
	}

	@action
	setFormModelData(fieldName, value) {
		set(this.formModel, fieldName, value);
	}

	/**** End of Actions ****/

	/**** functions ****/
	fetchAllOrAnyOption() {
		return this.allOrAnyOptions.find(entry => entry.id === (this.selectedView.advancedQueryHash?.any?.length ? 'any' : 'all'));
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	getSelectedWorkspace(id) {
		return id;
	}

	setSelectedWorkspaces(workspaces) {
		this.selectedWorkspaces = withWorkspaceId(id => +id)(workspaces[0]) === GLOBAL_WORKSPACE_DISPLAY_ID
			? undefined : workspaces.map(withWorkspaceId(this.getSelectedWorkspace.bind(this)));
	}

	getWorkspaceFieldOptions() {
		return {
			multiple: true,
			minSearchCharLength: 2,
			searchEnabled: true,
			showLabel: false,
			allowClear: false,
			optionsComponent: 'ui-components/dropdown/with-workspace-name/select-option',
			selectedItemComponent: 'ui-components/dropdown/with-workspace-name/selected-option'
		};
	}

	//Gets the list of options to show in the Workspace dropdown (has text and logo)
	computeWorkspaceOptions(){
		const workspacePrivilege = this.config.workspacePrivilege;
		let allowedWorkspaceIds = this.currentUser.userData.privileged_workspaces[workspacePrivilege];
		let workspaceChoices = this.workspaces.activeWorkspaces
													.filter(obj => allowedWorkspaceIds.includes(+obj.id) || +obj.id === GLOBAL_WORKSPACE_DISPLAY_ID)
													.map(obj => {
														return { id: +obj.id, name: obj.name, workspace_logo: obj.workspaceLogo };
													});
		const globalWS = workspaceChoices.find(entry => entry.id === GLOBAL_WORKSPACE_DISPLAY_ID);

		if (globalWS) {
			if(this.isWorkspaceMultiSelectField) {
				// remove global workspace if multi select workspace is enabled
				workspaceChoices = workspaceChoices.filter(ws => +ws.id !== GLOBAL_WORKSPACE_DISPLAY_ID);
			} else {
				globalWS.name = this.allWorkspace.name; // rename global workspace
				globalWS.workspace_logo = this.allWorkspace.workspaceLogo;
				// Remove the object with id === 1 from its current position
				const index = workspaceChoices.indexOf(globalWS);
				if (index !== -1) {
					workspaceChoices.splice(index, 1);
				}

				// Move the object to the beginning of the array
				workspaceChoices.unshift(globalWS);
			}
		}
		this.workspaceChoices = workspaceChoices || [];
	}

	setupAdvancedFilterForm() {
		this.filterConditions = this.setFilterConditions();
		this.formModel = this.setFormModel();
		this.entityFilterSections = this.setEntityFilterSections();
	}

	setFilterConditions() {
		let filterConditions = [];
		const advQueryHash = this.advancedQueryHashInForm;
		if(advQueryHash?.any) {
			filterConditions = deepCloneNestedObject(advQueryHash.any) || [];
		} else if(advQueryHash?.all){
			filterConditions = deepCloneNestedObject(advQueryHash.all) || [];
			filterConditions = filterConditions.filter(entry => entry.condition !== 'workspace_id');//Remove WS entry from queryHash. This is rendered separately by a power select
		}
		return filterConditions;
	}

	setFormModel() {
		let queryHashForForm = processQueryHashForAdvancedViewQueryForm(this.filterConditions, this.selectedView, this.currentAccount, this.module);

		return EmberObject
			.extend(queryHashForForm)
			.reopen(this.filterValidations)
			.create(getOwner(this).ownerInjection());
	}

	//Creates an array of sections(ex: tickets and its associated sections) to be shown in the form
	setEntityFilterSections() {
		let fieldSections = {}; //ex: {'ticket': [condition1, condition2], 'requester': [condition3, condition4], 'associated_asset': [condition5, condition6]}
		let entityFilterSections = [];

		if(this.filterConditions.length) {
			fieldSections = this.filterConditions?.reduce((acc, condition) => {
				const key = condition.evaluate_on ? condition.evaluate_on : this.module;

				if (!acc[key]) {
						acc[key] = [];
				}

				acc[key].push(condition);

				return acc;
			}, {});
		}

		let hasModuleEntity = Object.keys(fieldSections).length > 0 && Object.keys(fieldSections).includes(this.module);
		//Creating a mandatory section for the actual module(ticket/problem etc)
		if(!hasModuleEntity) {
			fieldSections[this.module] = [];
		}

		/*
		- Arranging the field sections in a particular order
		- Order of entities is the order in which API gives form fields
		- Since we cannot retain the order in which the user might add the sections, we need to maintain an order
		*/
		fieldSections = this.orderOfEntitySections.reduce((acc, key) => {
			if (Object.prototype.hasOwnProperty.call(fieldSections, key)) {
				acc[key] = fieldSections[key] || [];
			}
			return acc;
		}, {});

		entityFilterSections = Object.keys(fieldSections)
		.filter(entity => entity === this.module || this.allAssociationEntityList.includes(entity))
		.map((entity) => {
			let entitySection = new moduleFilterConditions();
			entitySection.entity = entity;
			entitySection.queryHash = fieldSections[entity];
			return entitySection;
		});

		return entityFilterSections;
	}

	/**
	* Function: handleApplyFilterBtn
	* Adds or removes the "disabled" css class for the apply filter button
	*
	*/
	handleApplyFilterBtn({ disabled }) {
		let applyFilterBtn = document.querySelector('#module-adv-view-query-form-submit');
		applyFilterBtn.classList.toggle('disabled', disabled);
	}

	handleWatcherFilterBtn({ hide }){
		let parentElementClass, watcherFilterBtn = document.querySelector('.module-adv-view-query-form-monitored-by');
		watcherFilterBtn.classList.toggle('hide', hide);
		parentElementClass = watcherFilterBtn.parentElement.classList;
		hide ? parentElementClass.remove('watcher-filter') : parentElementClass.add('watcher-filter');
	}

	getAllFormFieldNames() {
		let associationSectionFields = [];

		if(this.associationEntitiesFormFields) {
			associationSectionFields = Object.values(this.associationEntitiesFormFields).flat();
		}

		return [...this.moduleFields[`${this.config.module}FormFieldNames`], ...associationSectionFields];
	}

		/**
	* Function: getIndexQueryModel
	* Returns a clean model for generating the queryHash
	*
	* Reason: As validations are added, jsonStringify stringifies all properties of the validation class in applyQueries.
	*/
	getIndexQueryModel(model) {
		let queryHash = {};

		let fieldsHash = this.getAllFormFieldNames();
		let fieldNames = ['responder_id', 'status', 'group_id'];

		/**
		 * ticket uses fieldName, fieldType
		 * task custom fields uses name, type
		**/

		fieldsHash.forEach((field) => {
			let fieldName = field.fieldName || field.name;
			let fieldType = field.fieldType || field.type || field.field_type;
			let nestedFields = field.nestedFields;

			// to follow conventions of form-serv addon, we have to use alias name for certain fields to work
			const fieldNameAlias = getFieldNameAlias(this.config.module);
			fieldName = fieldNameAlias?.[fieldName] || fieldName;

			// form-serv addon expects all values of dependent fields to be present even if undefined, otherwise it hides the field
			if((fieldName in model) && typeof model[fieldName] !== 'undefined' && !isEmpty(model[fieldName])) {

				queryHash[fieldName] = model[fieldName];

				if((fieldType === DEFAULT_CATEGORY || fieldType === 'nested_field') && nestedFields.length) {

					queryHash[nestedFields[0]] = model[nestedFields[0]];
					queryHash[nestedFields[1]] = model[nestedFields[1]];

				}
				if (isEnhancedNestedField(fieldName)) {
					const nestedField = ENHANCED_NESTED_FIELDS_MAP[fieldName][model[fieldName]].find(key => Boolean(model[key])); // Find the nested field that has value in model
					if (this.isAutoCompleteField(nestedField)) {
						queryHash[nestedField] = model[nestedField].map(data => ({ id: data.id, text: data.text }));
					} else {
						queryHash[nestedField] = model[nestedField];
					}
				}
			}

			if(fieldNames.includes(fieldName) && typeof model[fieldName] !== 'undefined') {
				queryHash[fieldName] = model[fieldName].map(v => v.toString());
			}

			if(fieldName === 'tags' && typeof model[fieldName] !== 'undefined') {
				queryHash[fieldName] = model[fieldName].map(tag => tag.value.trim(''));
			}

			if (
				this.isAutoCompleteField(fieldName) &&
				typeof model[fieldName] !== 'undefined'
			) {
				queryHash[fieldName] = model[fieldName].map(field => {
					if (isApiSourcedAutocompleteField(fieldName)){
						return { id: field.id, text: field.text }; // The autocomplete API response will be { id: <id>, text: <name> }
					}
					const fieldData = { id: field.id, name: field.value || field.name };
					if (field.workspace) {
						fieldData.workspace = { id: field.workspace.id, name: field.workspace.name };
					}
					return fieldData;
			  });
			}
		});

		return queryHash;
	}

	isAutoCompleteField(fieldName) {
		// check if field supports autocomplete
		if(!AUTOCOMPLETE_FIELDS.includes(fieldName)) return false;
		// feature check handling for department field
		if(DEPARTMENT_FIELD_NAMES.includes(fieldName) && !this.currentAccount.hasFeature('department_search')) return false;

		return true;
	}

	fetchWorkspaceFormFields(){
		if (this.isMultiWorkspaceMode) {
			const changedWorkspace = this.fetchSelectedWs();
			const changedWorkspaceId = getProcessedWorkspaceId(changedWorkspace, this.currentAccount, this.module);
			if(+this.workspaceId != +changedWorkspaceId){
				this.workspaceId = changedWorkspaceId;
				this.fetchWSFieldsTask = this.fetchWorkspaceFormFieldsTask.perform();
			}
		}
	}

	fetchSelectedWs() {
		return this.advancedQueryHashInForm?.all?.find(obj => obj.condition === 'workspace_id')?.value;
	}

	trackAppliedFilterForSW(){
		if(this.isMultiWorkspaceMode){
			this.moduleFields.setMostRecentWSData(this.module, this.workspaceId, true);
		}
	}
}
