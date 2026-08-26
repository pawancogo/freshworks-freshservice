/**
 * USAGE OF THE COMPONENT
 *
 * NOTE: fetchModuleFields service call must be called & completed in the parent component where this is rendered
 *
 * <UiComponents::CommonModule::ViewQueryForm
 *   @formType							= "formType" => String
 *   @config							= {{config}} => Object
 *   @callback							= {{callback}} => Function
 *   @modelParams						= {{modelParams}} => Object
 *   @selectedView						= {{selectedView}} => Model Object
 *   @customFilteredFieldNames			= {{customFormFieldNames}} => Object
 *   @customFormSchema					= {{customFormSchema}} => Object
 *   @discardCallback					= {{callback}} => Function
 *   @triggerFormSchemaRefresh			= {{true}} => Boolean
 *   @restrictFieldNameAlias			= {{true}} => Boolean
 *   @restrictOverrideFieldNameAlias	= {{true}} => Boolean
 *   @skipWsModuleFetchFields   		= {{true}} => Boolean
 *   @onFieldChange			    		= {{callback}} => Function
 *   @updateModelInNextRunLoop  		= {{updateModelInNextRunLoop} => Boolean
 *   @updateCallback					= {{callback}} => Function
 *   @statusChoices						= {{statusChoices}} => Array />
 *
 *   ViewQueryForm is used where we want to filter the subset of a list from a larger list in a module list view.
 * 	 The component expects to pass the below mentioned params.
 *
 * 	 1. "formType" param which is used for postProcessing of the filter fields for the required view.
 *   2. "config" param is the module config, which mostly contains the module name.
 *   3. "callback" param is called once the "apply filter" is called.
 *   4. "modelParams" params give info about the current state of the selected filter which is returned from the model hook.
 * 	 5. "selectedView" is the current selected filter which is returned from the model hook.
 * 	 6. "discardCallback" This method can be passed in order to override the reset functionality, invokes the action passed from the component that wraps view-query-form.
 *   7. "triggerFormSchemaRefresh" this value change will re-compute the formSchema getter.
 *   8. "restrictFieldNameAlias" If true fallback to default field name, else FIELD_NAME_ALIAS mapping is done for field name to support form serv
 *   9. "restrictOverrideFieldNameAlias" If true, then FIELD_NAME_ALIAS mapping is done without looking at overridden fields for any module
 *   10. "skipWsModuleFetchFields" If true, form_fields API is not triggered when workspace dropdown is updated.
 *   11. "onFieldChange" This method can be passed to handle field change based event, this event is relayed from DynamicFormFor
 *   12. "updateModelInNextRunLoop" If true, update the model value in next run loop on field change.
 *   13. "statusChoices" will have status choices, throws validation error if model has deleted choices.
 **/

import EmberObject from '@ember/object';
import Component from '@glimmer/component';

import { A, isArray } from '@ember/array';
import { computed } from '@ember/object';
import { action, set, get } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';
import { getOwner } from '@ember/application';
import { isEmpty } from '@ember/utils';
import { inject as service } from '@ember/service';
import { validator, buildValidations } from 'ember-cp-validations';
import { reads } from 'macro-decorators';
import { modifyIncomingPayload, viewHashGenerator, getCustomDateFields,
	withWorkspaceId, getProcessedWorkspaceId, isWorkspaceMultiSelect,
 } from 'freshservice/utils/module-view';
import { task } from 'ember-concurrency';

import {
	getFieldNameAlias,
	USER_FILTER_LIMIT,
	USER_FILTER_NEW_LIMIT,
	TASK_CUSTOM_FIELDS_MAP,
	DEFAULT_AGENT_CHOICES,
	AUTOCOMPLETE_FIELDS,
	DEPARTMENT_FIELD_NAMES,
	WORKSPACE_AUTOCOMPLETE_FIELDS
} from 'freshservice/constants/module-view';
import { CUSTOM_DATE_ONLY_TIME_FIELDS, CUSTOM_DATE_TIME_FIELDS, CUSTOM_DATE_OPERATORS } from 'freshservice/constants/filter-fields-options';
import { FORM_CALLBACKS } from 'freshservice/constants/common/form-callbacks/list';
import { DEFAULT_CATEGORY } from 'freshservice/constants/tickets/new-ticket';

import AllyUtils from 'freshservice/utils/ally-utils';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject, hookDynamicBannerBasedCalc } from 'freshservice/utils/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID, WORKSPACE_STATES, FILTER_FIELDS_TO_SHOW_WORKSPACE_NAME } from 'freshservice/constants/workspace/common';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import { defaultBasicQueryHash } from 'freshservice/utils/advanced-view-query-form';
import { resetFieldValuesByWorkspace, updateUrlsWithWorkspaceIds, createFieldActions } from 'freshservice/utils/workspace';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class UiComponentsCommonModuleViewQueryForm extends Component {
	config = this.args.config;
	formCallback = FORM_CALLBACKS[this.args.formType];
	isWorkspaceMultiSelectField;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	includePrivilegedWorkspacesForAgents = false;

	@service intl;
	@service store;
	@service fetch;
	@service currentUser;
	@service agentsGroups;
	@service moduleFields;
	@service flashMessages;
	@service currentAccount;
	@service('locations') locationsService;
	@service('changes') changesService;

	// passed from parent
	@tracked selectedView = this.args.selectedView;
	@tracked refreshFormSchema = false;
	@tracked fieldsChanged = false;
	@tracked reset;
	@tracked fieldActions;

	@reads('args.updateModelInNextRunLoop') updateModelInNextRunLoop;
	@reads('args.customFilteredFieldNames') customFilteredFieldNames;
	// TODO: Remove this after refactor for multi select workspace field check
	@reads('args.renderSingleSelectWorkspaceField') renderSingleSelectWorkspaceField;

	@computed('selectedView.queryHash', 'reset')
	get modelSchema() {
		let queryHash = deepCloneNestedObject(this.selectedView?.queryHash) || {};

		//On switching from advanced filters, form needs to be filled basic filters template if no saved basic filter is available for that view
		if(this.args.hasAdvFilterEnhancements && (!this.selectedView?.queryHash || this.selectedView?.queryHash?.length === 0) && this.selectedView?.advancedQueryHash) {
			queryHash = defaultBasicQueryHash(this.selectedView?.advancedQueryHash, this.currentAccount, this.isWorkspaceMultiSelectField);
		}

		if(isArray(queryHash)) queryHash = modifyIncomingPayload(queryHash, this.selectedView, this.currentAccount, getCustomDateFields(this.moduleFormFieldNames), this.config);

		if(this.isWorkspaceMultiSelectField) {
			const workspaces = queryHash.workspace_id ? queryHash.workspace_id : [];
			queryHash.workspace_id = withWorkspaceId(id => +id)(workspaces[0]) === GLOBAL_WORKSPACE_DISPLAY_ID ? undefined : workspaces.map(withWorkspaceId(this.getSelectedWorkspace.bind(this)));

			const parentWorkspaces = queryHash.parent_workspace_id ? queryHash.parent_workspace_id : [];
			queryHash.parent_workspace_id = withWorkspaceId(id => +id)(parentWorkspaces[0]) === GLOBAL_WORKSPACE_DISPLAY_ID ? undefined : parentWorkspaces.map(withWorkspaceId(this.getSelectedWorkspace.bind(this)));
		}

		// as validations are used, depending on ember object
		queryHash = EmberObject
			.extend(queryHash)
			.reopen(this.requesterValidations)
			.create(getOwner(this).ownerInjection());

		return queryHash;
	}

	get workspaceChoices() {
		return this.formSchema.fields.find(field => field.name === 'workspace_id')?.getChoices || [];
	}

	get addCustomWSDropdown() {
		return this.currentAccount.isMultiWorkspaceMode && !!this.args.wormholeWSDropdownTo;
	}

	get canAgentFilterByWorkspace() {
		return this.isWorkspaceMultiSelectField && Array.isArray(this.modelSchema.workspace_id) && this.modelSchema.workspace_id?.length > 1;
	}

	// will trigger initially and for every subsequent form field changes through service worker reload Model
	@computed('reset', 'moduleFields.moduleFieldsUpdated', 'refreshFormSchema', 'agentsGroups.agentsGroupsUpdated', 'args.triggerFormSchemaRefresh')
	get formSchema() {
		// In order to pass selected fields and not the entire form schema customFormSchema is used
		if (this.args.customFormSchema) {
			if (this.fieldsChanged) {
				run.next(() => {
					this.handleApplyFilterBtn({ disabled: false });
				});
			}
			return this.args.customFormSchema;
		}

		let fields = this.moduleFields[`${this.config.module}FormFields`];
		if(fields?.length) {
			this.handleWorkspaceField(fields);

			if(this.selectedView && this.config.restrictedFilterViews?.includes(this.selectedView.id)) {
				// skipping custom plus few default fields for restricted views
				fields = fields.filter(field => field.defaultField && !this.config.skippedFieldsForRestrictedViews.includes(field.fieldType));
			}

			let selectedFields = this.selectedView?.queryHash?.map(query => query.condition) || [];

			//On switching from advanced filters, form needs to be filled basic filters template if no saved basic filter is available for that view
			if(this.args.hasAdvFilterEnhancements && this.selectedView?.advancedQueryHash) {
				if(!this.selectedView?.queryHash || this.selectedView?.queryHash?.length === 0) {
					selectedFields = defaultBasicQueryHash(this.selectedView?.advancedQueryHash, this.currentAccount, this.isWorkspaceMultiSelectField).map(query => query.condition);
					run.next(() => {
						this.handleApplyFilterBtn({ disabled: false });
					});
				}
			}

			// final schema after api call
			let schema = fieldsBuilder(
				fields,
				this.intl,
				this.currentAccount,
				this.currentUser,
				this.agentsGroups,
				this.locationsService,
				this.formCallback.bind(null, {
					module: this.config.module,
					overrideFieldNameAlias: this.config.module,
					workspaceId: getProcessedWorkspaceId(this.modelSchema.workspace_id, this.currentAccount, this.config.module, this.renderSingleSelectWorkspaceField),
					selectedView: this.selectedView?.id,
					selectedFields: selectedFields,
					changesService: this.changesService,
					shouldIncludeAgentsByPrivilegedWorkspaces: this.canAgentFilterByWorkspace || this.includePrivilegedWorkspacesForAgents,
					...this.args.formOptions
				})
			);

			schema.formOptions = {
				// pass false via config to get new inline search for single select dropdowns
				allowRenderLikeSIC: this.config.allowRenderLikeSIC
			};

			if(this.addCustomWSDropdown) {
				//Hide the workspace dropdown in the actual form, since it cannot be ember wormholed.
				// WS dropdown will be shown using 'basic-filter-ws' which will have same field id as this dropdown.
				//So other props like onFieldChange & update can be reused and need not write separate code
				const wsField = schema.fields.find(field => field.name === 'workspace_id');

				if (wsField) {
					wsField.hidden = true;
				}

			}

			return schema;
		}

		// default case
		return { fields: [] };
	}

	get moduleFormFieldNames() {
		// customFilteredFieldNames will be used when customFormSchema is passed
		return this.customFilteredFieldNames ? this.customFilteredFieldNames : this.moduleFields[`${this.config.module}FormFieldNames`];
	}

	getFormFieldsForModule() {
		if (this.config.module === 'task') {
			return this.moduleFormFieldNames;
		}
		return this.moduleFields[`${this.config.module}FormFields`];
	}

	@computed('selectedView.{queryHash,advancedQueryHash}')
	get isFilterQueryDirty() {
		const changedAttributes = this.selectedView.changedAttributes();
		return (
			'queryHash' in changedAttributes ||
			'advancedQueryHash' in changedAttributes
		);
	}

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get isWorkspaceApplicable(){
		return this.isMultiWorkspaceMode && !this.config.workspaceNotApplicable;
		// workspace is not applicable in onboarding-requests, offboarding-requests modules
	}

	get isWatchFilter() {
		if(this.selectedView.id == 'monitored_by') return false;
		return this.selectedView?.queryHash?.some(query => query.condition === 'watcher_ids');
	}

	get allWorkspace() {
		translatePaths(ALL_WORKSPACES_OPTION, this.intl);
		return ALL_WORKSPACES_OPTION;
	}

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get applyCtaText() {
		return this.isModernPage ? this.intl.t('fs.form.button.apply') : this.intl.t("fs.common.module_views.apply");
	}

	get requesterValidations(){
		let validations = buildValidations({
			requester_id: validator('custom-array-length-validator', {
				attributeName: 'requester_id',
				maxLength: (this.config.module == 'ticket') ? USER_FILTER_NEW_LIMIT : USER_FILTER_LIMIT,
			}),
			 created_by: validator('custom-array-length-validator', {
				attributeName: 'created_by',
				maxLength: USER_FILTER_NEW_LIMIT,
			}),
			created_at_time_period: [
				validator('date-range-validator', {
					parentFieldName: 'created_at',
					parentFieldValue: 'created_at_time_period'
				})
			],
			status: [
				validator('custom-deleted-choice', {
					attributeName: 'status',
					choices: this.args.statusChoices
				})
			]

		});

		return validations;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	getSelectedWorkspace(id) {
		return id;
	}

	isAutoCompleteField(fieldName) {
		// check if field supports autocomplete
		if(!AUTOCOMPLETE_FIELDS.includes(fieldName)) return false;
		// feature check handling for department field
		if(DEPARTMENT_FIELD_NAMES.includes(fieldName) && !this.currentAccount.hasFeature('department_search')) return false;
		return true;
	}

	/**
	* Function: getIndexQueryModel
	* Returns a clean model for generating the queryHash
	*
	* Reason: As validations are added, jsonStringify stringifies all properties of the validation class in applyQueries.
	*/
	getIndexQueryModel(model) {
		let queryHash = {};

		let dateAttributes = ['created_at', 'planned_start_date', 'planned_end_date'];

		// Adds additional date range fields to the `dateAttributes` array if they are defined in `this.config`.
		if (this.config.additionalDateRangeFields) {
			dateAttributes.push(...this.config.additionalDateRangeFields);
		}

		// for task list page, due_date should be a single select
		if(this.config.module === 'task') {
			dateAttributes.push('due_date')
		}

		let fieldsHash = this.moduleFormFieldNames;
		let fieldNames = ['responder_id', 'status', 'group_id', 'owner_id', 'agent_id', 'parent_owner_id', 'parent_group_id'];

		/**
		 * ticket uses fieldName, fieldType
		 * task custom fields uses name, type
		**/

		fieldsHash.forEach((field) => {
			let fieldName = field.fieldName || field.name;
			let fieldType = field.fieldType || field.type;
			let nestedFields = field.nestedFields;

			// to follow conventions of form-serv addon, we have to use alias name for certain fields to work
			const fieldNameAlias = getFieldNameAlias(this.args.restrictOverrideFieldNameAlias ? undefined : this.config.module);
			fieldName = this.args.restrictFieldNameAlias ? fieldName : fieldNameAlias?.[fieldName] || fieldName;

			// form-serv addon expects all values of dependent fields to be present even if undefined, otherwise it hides the field
			if((fieldName in model) && typeof model[fieldName] !== 'undefined' && !isEmpty(model[fieldName])) {

				queryHash[fieldName] = model[fieldName];

				if((fieldType === DEFAULT_CATEGORY || fieldType === 'nested_field') && nestedFields.length) {

					queryHash[nestedFields[0]] = model[nestedFields[0]];
					queryHash[nestedFields[1]] = model[nestedFields[1]];

				}
			}

			if(fieldType === 'custom_number_filter_field') {
				const operatorField = `${fieldName}_operator`;
				queryHash[operatorField] = model[operatorField];
			}

			if(fieldNames.includes(fieldName) && typeof model[fieldName] !== 'undefined') {
				const shouldKeepNumeric = this.config.numericFields?.includes(fieldName);

				if (shouldKeepNumeric) {
					queryHash[fieldName] = model[fieldName].map(v => +v);
				} else {
					queryHash[fieldName] = model[fieldName].map(v => v.toString());
				}
			}

			//	Custom Date - Nested fields (Last, Next and Time Period)
			if ((fieldType === 'custom_date' || (!field.default && TASK_CUSTOM_FIELDS_MAP[fieldType]?.type === 'date_field')) && typeof model[model[fieldName]] !== 'undefined') {
				let dependentFieldName = model[fieldName];
				if (model[dependentFieldName].from) {
					//	Time Range
					queryHash[fieldName] = model[dependentFieldName];
				} else {
					//	In the Last or In the Next
					let operator = model[fieldName].replace(fieldName + '_', '');	//	Pick out "in_the_last"/"in_the_next" from the name
					queryHash[fieldName] = operator + model[dependentFieldName];
				}
			}

			// common for TPCR date range picker
			if (dateAttributes.includes(fieldName) && typeof model[model[fieldName]] !== 'undefined') {
				let rangeFieldName = model[fieldName];
				let { from, to } = model[rangeFieldName];
				queryHash[fieldName] = { from, to };
			}

			if(fieldName === 'tags' && typeof model[fieldName] !== 'undefined') {
				queryHash[fieldName] = model[fieldName].map(tag => tag.value.trim(''));
			}

			if(WORKSPACE_AUTOCOMPLETE_FIELDS.includes(fieldName) && this.isWorkspaceMultiSelectField && typeof model[fieldName] !== 'undefined') {
				queryHash[fieldName] = model[fieldName].map(withWorkspaceId(id => ({id})));
			}

			if (
				this.isAutoCompleteField(fieldName) &&
				typeof model[fieldName] !== 'undefined') {
				queryHash[fieldName] = model[fieldName].map(field => {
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

	/**
	* Function: handleApplyFilterBtn
	* Adds or removes the "disabled" css class for the apply filter button
	*
	*/
	handleApplyFilterBtn({ disabled }) {
		let applyFilterBtn = document.querySelector('.module-view-query-form-submit');
		applyFilterBtn.classList.toggle('disabled', disabled);
	}

	handleWatcherFilterBtn({ hide }){
		let parentElementClass, watcherFilterBtn = document.querySelector('.module-view-query-form-monitored-by');
		watcherFilterBtn.classList.toggle('hide', hide);
		parentElementClass = watcherFilterBtn.parentElement.classList;
		hide ? parentElementClass.remove('watcher-filter') : parentElementClass.add('watcher-filter');
	}

	/**
	 * Updates the selected workspace id for the agents groups service
	 * @returns {void}
	 */
	handleSelectedWorkspaceUpdate(allowedWorkspaceIds) {
		// to filter agents and groups in formCallback
		let selectedWsId = this.modelSchema.workspace_id;
		const workspaceId = +getProcessedWorkspaceId(selectedWsId, this.currentAccount, this.config.module, this.renderSingleSelectWorkspaceField);
		if(workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) { // all workspaces is selected
			if(this.canAgentFilterByWorkspace) {
				selectedWsId = selectedWsId.map(withWorkspaceId(id => +id));
				this.agentsGroups.selectedWorkspaceId = allowedWorkspaceIds.filter(wsId => selectedWsId.includes(wsId));
			}
			else {
				this.agentsGroups.selectedWorkspaceId = allowedWorkspaceIds;
			}
		}
		else {
			this.agentsGroups.selectedWorkspaceId = workspaceId;
		}
	}

	// To sort and rename workspace choices
	handleWorkspaceField(fields){
		if (this.isWorkspaceApplicable) {
			const workspacePrivilege = this.config.workspacePrivilege;
			let workspaceField = fields.findBy('name', 'workspace_id'),
				allowedWorkspaceIds = this.currentUser.userData.privileged_workspaces[workspacePrivilege],
				workspaceChoices = workspaceField?.choices?.filter(obj => (allowedWorkspaceIds.includes(obj.id) && obj.state !== WORKSPACE_STATES.ARCHIVED) ||
																		(obj.id === GLOBAL_WORKSPACE_DISPLAY_ID)) || [],
				choiceIndex = workspaceChoices?.findIndex(obj => obj.id === GLOBAL_WORKSPACE_DISPLAY_ID); // global choice

				if (workspaceField && !workspaceField.isDestroyed) {
				// move global workspace choice to first position
				if(workspaceChoices && choiceIndex !== -1){
					if(this.isWorkspaceMultiSelectField) {// remove global workspace choice
						workspaceChoices = workspaceChoices.filter(obj => +obj.id !== GLOBAL_WORKSPACE_DISPLAY_ID);
					} else {
						workspaceChoices[choiceIndex].name = this.allWorkspace.name; // rename global workspace
						workspaceChoices[choiceIndex].workspace_logo = this.allWorkspace.workspaceLogo;
						[workspaceChoices[choiceIndex], workspaceChoices[0]] = [workspaceChoices[0], workspaceChoices[choiceIndex]];
					}
					set(workspaceField, 'choices', workspaceChoices);
				}

				this.handleSelectedWorkspaceUpdate(allowedWorkspaceIds);
			}
		} else {
			this.agentsGroups.selectedWorkspaceId = PRIMARY_WORKSPACE_DISPLAY_ID;
		}

		this.fieldActions = this.setFieldActions();

		// enable apply button when workspace fields are fetched
		if(this.fieldsChanged){
			run.next(() => {
				this.handleApplyFilterBtn({ disabled: false });
			});
		}
	}

	fetchWorkspaceFormFields(){
		if (this.isWorkspaceApplicable) {
			const changeWorkspace = this.selectedView.queryHash?.find(obj => obj.condition === 'workspace_id')?.value;
			let changedWorkspaceId = getProcessedWorkspaceId(changeWorkspace, this.currentAccount, this.config.module, this.renderSingleSelectWorkspaceField);
			if(+this.workspaceId != +changedWorkspaceId){
				this.workspaceId = changedWorkspaceId;
				if(!this.args.skipWsModuleFetchFields) {
					this.fetchWorkspaceFormFieldsTask.perform(changedWorkspaceId);
				}
			}
		}
	}

	@(task(function* (workspaceId, value) {
		yield this.moduleFields.fetchModuleFields.perform(this.config.module, null, workspaceId);
		value && this.handleWorkspaceRelatedUpdates(value);
	}).restartable())
	fetchWorkspaceFormFieldsTask;

	trackAppliedFilterForSW(){
		if(this.isWorkspaceApplicable){
			this.moduleFields.setMostRecentWSData(this.config.module, this.workspaceId, true);
		}
	}

	constructor() {
		super(...arguments);

		// initialize fetch locations
		this.locationsService.fetch();

		this.isWorkspaceMultiSelectField = !this.renderSingleSelectWorkspaceField && isWorkspaceMultiSelect(this.currentAccount, this.config.module);

		// Initialize workspaceId based on current modelSchema
		if (this.isWorkspaceApplicable) {
			this.workspaceId = getProcessedWorkspaceId(this.modelSchema.workspace_id, this.currentAccount, this.config.module, this.renderSingleSelectWorkspaceField);
		}

		//While switching from adv to basic filter, fetch basic filter's WS form fields if needed
		if(this.args.hasAdvFilterEnhancements && this.isWorkspaceApplicable) {
			//case ex : If user has changed WS in advanced form(applied or not applied), then switching back to basic filter needs to fetch the basic's WS form fields
			//case ex : If a view is loaded with adv filter - WS 3, then on view change to a view with basic filter - WS 4, the form needs to be updated
			if(+this.moduleFields.mostRecentWSForModule[this.config.module] != +this.workspaceId){
				this.fetchWorkspaceFormFieldsTask.perform(this.workspaceId);
			}
		}

	}

	@action
	onFormInsert() {
		run.next(() => {
			const headerEl = document.getElementById('mvqf-header');
			const searchEl = document.getElementById('mvqf-search');
			let headerElDependencies = [];
			let searchElDependencies = [];
			let dependentElements = [];
			let additionalTopSpacing = 0;

			// Only add header as dependency if it exists (not in modern UI)
			if (headerEl) {
				searchElDependencies.push({ el: headerEl });
			}

			if(this.args.hasAdvFilterEnhancements) {
				const filterTypeTogglerEl = document.getElementById('basic-advanced-filter-combo');
				// Only add the toggler as dependency if it exists and has a height
				/* istanbul ignore next */
				if (filterTypeTogglerEl && filterTypeTogglerEl.offsetHeight > 0) {
					headerElDependencies.push({ el: filterTypeTogglerEl });
					searchElDependencies.push({ el: filterTypeTogglerEl });
				} else {
					// If toggler not ready, retry after a short delay
					/* istanbul ignore next */
					setTimeout(() => {
						const retryTogglerEl = document.getElementById('basic-advanced-filter-combo');
						if (retryTogglerEl && retryTogglerEl.offsetHeight > 0) {
							headerElDependencies.push({ el: retryTogglerEl });
							searchElDependencies.push({ el: retryTogglerEl });
							// Recalculate with the toggler height included
							hookDynamicBannerBasedCalc([
								{ el: headerEl, dependencies: [...headerElDependencies, ...dependentElements], additionalTopSpacing: additionalTopSpacing },
								{ el: searchEl, dependencies: [...searchElDependencies, ...dependentElements], additionalTopSpacing: additionalTopSpacing }
							]);
						}
					}, 100);
				}
			}

			if(this.args.sidebarFilterTopCalcInfo) {
				const sidebarFilterTopCalcInfo = this.args.sidebarFilterTopCalcInfo;
				dependentElements = sidebarFilterTopCalcInfo.dependentElements;
				additionalTopSpacing = sidebarFilterTopCalcInfo.additionalTopSpacing;
			}

			hookDynamicBannerBasedCalc([
				{ el: headerEl, dependencies: [...headerElDependencies, ...dependentElements], additionalTopSpacing: additionalTopSpacing },
				{ el: searchEl, dependencies: [...searchElDependencies, ...dependentElements], additionalTopSpacing: additionalTopSpacing }
			]);

			// Update field links after form is inserted and schema is available
			if(this.isWorkspaceMultiSelectField && this.modelSchema.workspace_id?.length > 0) {
				this.updateLinksForWorkspaceChange(this.modelSchema.workspace_id);
			}
		});
	}

	@action
	onFieldChange(model, property, value) {
		//	Custom date field handling
		let customDateFields = getCustomDateFields(this.moduleFormFieldNames), isDateOnly, defaultValue;
		if (customDateFields.includes(property) && typeof value === 'string' &&
			(value.endsWith(CUSTOM_DATE_OPERATORS.last) || value.endsWith(CUSTOM_DATE_OPERATORS.next))) {
			//	Handle default value for "In the next", "In the last" dependent dropdowns
			if(this.customFilteredFieldNames) {
				isDateOnly = this.customFilteredFieldNames.findBy('name', property)?.fieldOptions.date_only;
			} else {
				isDateOnly = this.moduleFields[`${this.config.module}FormFields`].findBy('name', property).dateOnly;
			}
			defaultValue = isDateOnly ? CUSTOM_DATE_ONLY_TIME_FIELDS[0] : CUSTOM_DATE_TIME_FIELDS[0];
			set(model, value, defaultValue.id);
		}
		this.handleApplyFilterBtn({ disabled: false });
		this.fieldsChanged = true;

		this.args.onFieldChange?.(model, property, value);

		// Pass updates to external components
		if (this.args.updateCallback) {
			const queryModel = this.getIndexQueryModel(this.modelSchema);
			this.args.updateCallback(viewHashGenerator(queryModel, this.config.module, null, this.currentAccount, this.renderSingleSelectWorkspaceField));
		}
	}

	setValueInModel(model, property, value, dateAttributes) {
		let timePeriod = `${property}_time_period`;
		if (dateAttributes.includes(property) && value !== timePeriod) {
			set(model, timePeriod, null);
		}
		set(model, property, value);
	}

	/*
	 * Recompute workspace-aware field links on workspace change.
	 * selectedWorkspaces: array for multi-select; id/display id for single-select
	 */
	updateLinksForWorkspaceChange(selectedWorkspaces) {
		const fieldsDefinition = this.getFormFieldsForModule() || [];
		const fieldNameAlias = getFieldNameAlias(this.args.restrictOverrideFieldNameAlias ? undefined : this.config.module);
		const reverseFieldNameAlias = {};
		if (fieldNameAlias) {
			Object.keys(fieldNameAlias).forEach(key => {
				if (key === 'requester' || key === 'requesterId') {
					reverseFieldNameAlias[fieldNameAlias[key]] = 'requester';
				} else {
					reverseFieldNameAlias[fieldNameAlias[key]] = key;
				}
			});
		}
		this.formSchema?.fields.forEach(fieldConfig => {
			const fieldName = this.args.restrictFieldNameAlias
				? fieldConfig.name
				: reverseFieldNameAlias[fieldConfig.name] || fieldConfig.name;

			const originalField = fieldsDefinition.find(({ name }) => fieldName === name);
			if (!originalField || !FILTER_FIELDS_TO_SHOW_WORKSPACE_NAME.includes(originalField.fieldType)) {
				return;
			}
			const isLookupField = originalField.fieldType === 'custom_lookup' || originalField.fieldType === 'custom_multi_lookup';
			const configToUpdate = isLookupField ? originalField.lookupConfig : { link: fieldConfig.link };
			const searchStrategyForEntity = isLookupField ? null : window.WorkspaceStrategiesUtils?.getsearchVisiblityStrategy({
				strategy: this.currentAccount?.mode,
				basePath: fieldConfig.link,
			});
			const newLink = updateUrlsWithWorkspaceIds(
				selectedWorkspaces,
				configToUpdate,
				this.currentAccount,
				searchStrategyForEntity
			);

			set(fieldConfig, 'link', newLink);
		});
	}

	/**
	 * Creates field actions for form fields that require workspace-specific name display.
	 *
	 * @returns {Object} actions - Object mapping field property names to their action handlers
	 * @returns {Function} actions[propertyName].overrideSearchResults - Custom search filter function
	 */
	setFieldActions() {
		const fields = this.getFormFieldsForModule() || [];
		const fieldNameAlias = getFieldNameAlias(this.args.restrictOverrideFieldNameAlias ? undefined : this.config.module);
		return createFieldActions(fields, fieldNameAlias, this.currentAccount, this.args.restrictFieldNameAlias);
	}

	/**
	 * Updates field links and resets dependent field values when the workspace selection changes.
	 *
	 * - Recomputes links for fields that are workspace-aware so search requests are scoped
	 *   to the selected workspaces.
	 * - Resets values for fields whose options depend on workspace to prevent stale selections.
	 *
	 * @param {Array|number|string} selectedWorkspaces - Current workspace selection from the model.
	 *   For multi-select this will be an array; for single-select it will be a single id/display id.
	 */
	handleWorkspaceRelatedUpdates(selectedWorkspaces) {
		if(!this.isWorkspaceMultiSelectField) return;
		this.updateLinksForWorkspaceChange(selectedWorkspaces);
		resetFieldValuesByWorkspace(
			selectedWorkspaces,
			this.modelSchema,
			this.getFormFieldsForModule(),
			this.currentAccount,
			this.onFieldChange.bind(this)
		);
	}

	/**
	 * Updates the agents list for the selected workspace
	 * @returns {void}
	 */
	handleAgentsListUpdate() {
		this.formSchema.fields?.forEach(fieldConfig => {
			if(fieldConfig.name === 'responder_id') {
				this.handleSelectedWorkspaceUpdate(this.currentUser.userData.privileged_workspaces[this.config.workspacePrivilege]);
				let workspaceAgents = this.agentsGroups.getMappedAllAgentsByWorkspace(this.agentsGroups.selectedWorkspaceId, true, false, true, null, true, this.canAgentFilterByWorkspace || this.includePrivilegedWorkspacesForAgents);
				if(workspaceAgents.length) {
					set(fieldConfig, 'getChoices', A([...translatePaths(DEFAULT_AGENT_CHOICES, this.intl), ...workspaceAgents]));
				} else {
					set(fieldConfig, 'getChoices', A([...translatePaths(DEFAULT_AGENT_CHOICES, this.intl)]));
				}
				if(fieldConfig.getChoices.length) {
					fieldConfig.getChoices.map((choice) => {
						if(choice.id === +this.currentUser.userId) {
							choice.value = `${choice.value} (${this.intl.t('fs.common.me')})`;
						}
						if(choice.deleted) {
							choice.value = `${choice.value} (${this.intl.t('fs.common.deactivated')})`;
						}
					});
				}
			}
		});
	}

	@action
	update(model, property, value) {
		let attributes = ['created_at', 'planned_start_date', 'planned_end_date'];
		if (this.config.additionalDateRangeFields) {
			attributes.push(...this.config.additionalDateRangeFields);
		}
		let changeFormAttributes = this.args.changeFormAttributes || ['maintenance_window', 'cab_meeting', 'blackout_window', 'itil_changes'];
		let isValueChanged = get(model, property) !== value;
		if(property === 'workspace_id' && this.isWorkspaceMultiSelectField) {
			const currentValue = getProcessedWorkspaceId(value, this.currentAccount, this.config.module, this.renderSingleSelectWorkspaceField);
			isValueChanged = +this.workspaceId !== +currentValue;
		}

		/**
		 *  power select field extends mixin DependentSelectField which triggers update call for any changes in field
		 *  if we change choices for already polluted field internally, it will cause multiple computation and throws infinite revalidation bugs
		 **/
		if(this.updateModelInNextRunLoop) {
			run.next(() => {
				this.setValueInModel(model, property, value, attributes);
			})
		} else {
			this.setValueInModel(model, property, value, attributes);
		}

		if (property === 'workspace_id' && isValueChanged) { // fetch workspace related form fields
			// Update workspaceId based on new modelSchema.workspace_id value
			this.workspaceId = getProcessedWorkspaceId(value, this.currentAccount, this.config.module, this.renderSingleSelectWorkspaceField);
			if (!this.args.skipWsModuleFetchFields) {
				this.fetchWorkspaceFormFieldsTask.perform(this.workspaceId, value);
			}
		}

		if (property === 'workspace_id' && !isValueChanged) {
			this.handleWorkspaceRelatedUpdates(value);
			if(this.isWorkspaceMultiSelectField) {
				this.handleAgentsListUpdate();
			}
		}

		if(changeFormAttributes.includes(property) && isValueChanged){
			this.onFieldChange(model, property, value);
		}
	}

	@action
	onViewChange(viewId) {
		this.fieldsChanged = false;
		// this method gets invoked on applying filter as well, should refresh form schema only on view change.
		if(this.selectedView?.id !== viewId) {
			this.refreshFormSchema = !this.refreshFormSchema;
		}

		this.selectedView = this.store.peekRecord(this.config.moduleViewModel, viewId);

		//If advanced filters is enabled - view needs to have queryHash(view could be an advanced view) to find the WSId and fetch the new fields.
		if (!this.args.hasAdvFilterEnhancements || this.selectedView.queryHash) {
			this.fetchWorkspaceFormFields();
			this.trackAppliedFilterForSW();
		}

		// Update field links after view changes (including after view save) to ensure they reflect current workspace selection
		if(this.isWorkspaceMultiSelectField && this.modelSchema.workspace_id?.length > 0) {
			this.updateLinksForWorkspaceChange(this.modelSchema.workspace_id);
		}

	}

	@action
	discardViewChanges() {
		if (this.fieldsChanged && !this.isFilterQueryDirty) {
			this.handleApplyFilterBtn({ disabled: true });
		} else {
			document.querySelector('#view-action-discard')?.click();
		}
		if (this.args.discardCallback) {
			if (!this.args.customFormSchema) {
				this.reset = !this.reset;
			}
			this.args.discardCallback();
		}
		else {
			this.reset = !this.reset;
			if (document.querySelector('.module-view-query-form-monitored-by')?.classList?.contains('hide')) {
				this.handleWatcherFilterBtn({ hide: false });
			}
		}
		this.fieldsChanged = false;
		if (document.querySelector('.module-view-query-form-monitored-by')?.classList?.contains('hide')){
			this.handleWatcherFilterBtn({ hide: false });
		}
		this.fetchWorkspaceFormFields();
		this.trackAppliedFilterForSW();
	}

	@action
	discardWatcherChanges() {
		this.handleApplyFilterBtn({ disabled: false });
		this.handleWatcherFilterBtn({ hide: true });
		this.modelSchema.share_type = null;
		this.modelSchema.watcher_ids =  null;
		this.fieldsChanged = true;
	}

	/**
	* Function: applyQueries
	* On submit, generates a query conditions which is sent to backend for querying data.
	* queryHash is sharable to others (through URL)
	* The generated queryHash is exposed via a callback to parent
	*/
	@action
	async applyQueries() {
		let { validations } = await this.modelSchema.validate();

		if (validations.isValid) {
			if(this.isWorkspaceMultiSelectField && this.isMultiWorkspaceMode) {
				if(!this.modelSchema.workspace_id?.length) {
					this.modelSchema.set('workspace_id', [GLOBAL_WORKSPACE_DISPLAY_ID]);
				}
				if(this.config.module === 'task' && !this.modelSchema.parent_workspace_id?.length) {
					this.modelSchema.set('parent_workspace_id', [GLOBAL_WORKSPACE_DISPLAY_ID])
				}
			}
			// will make selectedView dirty (show star, create view)
			// eslint-disable-next-line
			this.selectedView.queryHash = viewHashGenerator(this.getIndexQueryModel(this.modelSchema), this.config.module, getCustomDateFields(this.moduleFormFieldNames), this.currentAccount, this.renderSingleSelectWorkspaceField);

			// transition to route from parent component, to fetch new module entity data
			this.args.callback(this.selectedView.queryHash);

			this.handleApplyFilterBtn({ disabled: true });

			this.trackAppliedFilterForSW();

			AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.view_filters_applied'));
		}
	}
}
