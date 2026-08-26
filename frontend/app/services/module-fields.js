import Service from '@ember/service';

import { A } from '@ember/array';
import { set } from '@ember/object';
import { run } from '@ember/runloop';
import { isEmpty } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { task, waitForProperty } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { underscore } from '@ember/string';

import { DEFAULT_FIELDS, WATCHER_FILTER_FIELDS, STATUS_PAGE_INCIDENT_FILTER_FIELD, CREATED_BY_FIELD, TICKET_XLA_SCORE_LEVEL_DEFAULT_FIELD, LOOKUP_FIELDS_DATA_SOURCE_SUPPORTED_MODULES } from 'freshservice/constants/module-view';
import { GLOBAL_WORKSPACE_TEMPLATE_TYPE } from 'freshservice/constants/workspace/common';
import { ADVANCED_FILTER_FIELDS } from 'freshservice/constants/advanced-view-query-form';
import FieldUtils from 'freshservice/utils/field-utils';
import { isITWorkspaceType } from 'freshservice/utils/workspace';
import { updateLookupFieldsDatasourceMap, moduleListPageFeatures } from 'freshservice/utils/module-view';
import translatePaths from 'freshservice/utils/translate-path-value';

class moduleFieldsLoadedTracker {
	@tracked ticketFieldsLoaded = false;
	@tracked problemFieldsLoaded = false;
	@tracked changeFieldsLoaded = false;
	@tracked releaseFieldsLoaded = false;
}

const swCachedModules = ['ticket', 'problem', 'change', 'release'];

export default class ModuleFieldsService extends Service {
	@service intl;
	@service fetch;
	@service store;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service agentsGroups;
	@service reloadModels;
	@service workspaces;
	@service('request-header') requestHeaderService;
	@service('service-worker') serviceWorkerService;
	@service('pjax-service-worker-interceptor') pjaxSWInterceptor;

	@tracked _isSecFetchRunning = false; // secondary fetch, involving sw interceptor and callback flows, outside ec-task context

	//contains info on if a module's form fields have been loaded atleast once or not
	@tracked moduleFieldsLoadTracker = new moduleFieldsLoadedTracker();

	/* moduleFieldsUpdated
		- Used to refresh the formSchema -> used for SW usecase specifically(background)
		- will be used as a computed property to update formSchema/getters which are dependent on the form fields
		- Having a common tracker variable for all forms
			- because it is not possible to give a dynamic tracker as a computed property for a getter
	*/
	@tracked moduleFieldsUpdated = false;

	mostRecentWSForModule = { ticket : 1, problem : 1, change: 1, release: 1 } //Holds recently visited WS info for each module - used in SW to refresh
	mostRecentWSForFilter = { ticket : 1, problem : 1, change: 1, release: 1 } //Used in view-query-form component to handle SW - used in SW to refresh
	recentlyVisitedSWCachedModule = 'ticket'; //used in sw to prioritse the recently visited module for refill strategy

	/*
	****** DO NOT USE *****
	This is unreliable since it indicates running of the form fields call for 'any' module at 'any' time.
	Currently used in work-calendar - need to be deleted : https://freshworks.freshrelease.com/ws/FS/tasks/FS-128146
	*/
	get isRunning() {
		return this.fetchModuleFields.isRunning;
	}

	/**
	 * public
	 */
	getModuleFieldLabel(fieldName, module) { //getTicketFieldLabel - used currently to retrieve status/priority modified labels
		let field = this[`${module}FormFields`].find((ele) => {
				return ele.name === fieldName;
		})
		return field.label;
	}

	/**
	 * public
	 */
	getModuleFieldByType(fieldType, module) {
		return this[`${module}FormFields`].filter((ele) => {
				return ele.fieldType === fieldType;
		})
	}

	setActiveStatusChoices(module) {
		let statusChoices = this[`${module}FormFieldHash`]?.status?.choices;
		let statusActiveChoices = statusChoices.filter(({ stop_sla_timer }) => stop_sla_timer);

		this.ticketStatusActiveChoicesIds = statusActiveChoices.map((choice) => choice.id);
	}

	setModuleFormFieldsMeta(moduleName, meta) {
		this[`${moduleName}FormFieldsMeta`] = meta || {};
	}

	filterSourceFieldChoices(module) {
		const source = this[`${module}FormFieldHash`].source;

		if (source?.choices) {
			const allSources = new Map();
			const allChoices = source.choices;

			source.choices.forEach(source => {
				allSources.set(source.id, source.value);
			});

			this.ticketSourceFieldValuesMap = allSources;
			this.ticketSourceAllChoices = allChoices;
		}
	}

	setWorkspaceChoices(module) {
		this[`workspaceChoices`] = this[`${module}FormFieldHash`].workspace_id?.choices;
	}

	setFormFields(fields, module) {
		/**
		 * @public
		 */
		this[`${module}FormFields`] = A(fields);
	}

	getFormField(fieldName, module) {
		return this[`${module}FormFields`].findBy('name', fieldName);
	}

	getStatusFieldLabel(module, statusId) {
		let field = this[`${module}FormFields`].findBy('name', 'status');
		return field && A(field.choices).findBy('id', statusId);
	}

	/**
	 * Returns true if module's recent workspace is ITWorkspaceType or Global(All workspaces)
	*/
	isRecentModuleWorkspaceITOrAll(module) {
		let workspace = this.workspaces.getWorkspaceObjectById(this.mostRecentWSForModule[module])
		return workspace && (isITWorkspaceType(workspace) || workspace.templateType === GLOBAL_WORKSPACE_TEMPLATE_TYPE);
	}

	setFormFieldsNames(fields, module) {
		let formFieldHash = {};

		const formFieldNames = fields.map(field => {
			let nestedFields;

			if('nestedFields' in field) {
				nestedFields = field.nestedFields?.map(nestedField => nestedField.name);
			}

			formFieldHash[field.name] = field;

			return { fieldName: field.name, fieldType: field.fieldType, nestedFields };
		});

		// safe set - since delayed set can also happen via reloadModels service on data-version change detection
		set(this, `${module}FormFieldHash`, formFieldHash);
		set(this, `${module}FormFieldNames`, formFieldNames);
	}

	setMostRecentWSData(module, wsId, filterView = false) {
		if(filterView) {
			this.mostRecentWSForFilter[module] = wsId;
		} else {
			this.mostRecentWSForModule[module] = wsId;
		}
	}

	getModuleSpecificDefaultFields(module, defaultFields) {
		if(!defaultFields) {
			translatePaths(DEFAULT_FIELDS[module], this.intl);
			defaultFields = [...DEFAULT_FIELDS[module]];
		}

		// support filters in monitored_by tcpr list view
		if (module === 'ticket') {
				defaultFields.push(...WATCHER_FILTER_FIELDS);
			if (this.currentAccount.hasTempFeature('created_by_field')) {
				defaultFields.push({...CREATED_BY_FIELD(this.intl)});
			}
			if (this.currentAccount.hasFeature('status_page') && this.isRecentModuleWorkspaceITOrAll(module)) {
				defaultFields.push({...STATUS_PAGE_INCIDENT_FILTER_FIELD(this.intl)});
			}
			if (this.currentAccount.hasTempFeature('itsm_ticket_xla_policy')) {
				defaultFields.push(TICKET_XLA_SCORE_LEVEL_DEFAULT_FIELD(this.intl));
			}
		} else if (['problem', 'change', 'release'].includes(module)) {
			// only `watcher_ids` filter needed here, `share_type` filter is not required for problem change and release modules
			defaultFields.push(WATCHER_FILTER_FIELDS[0]);
		}
		let moduleListFeatures = moduleListPageFeatures(module, this.currentAccount);

		if(moduleListFeatures?.hasSearchPlatformSupport && moduleListFeatures?.hasAdvancedFiltersFeature) {
			defaultFields = [...defaultFields, ...ADVANCED_FILTER_FIELDS(module, this.intl, moduleListFeatures.showUnassignedInFilters, this.currentAccount)];
		}

		return defaultFields;
	}

	/**
	 * public
	 *
	 * Currently invoked additionally from `reloadModels` service
	 */
	onFetchFieldsSuccess(fields, module, defaultFields) {
		if (fields) {
			//appending default fields as well to the peeked fields
			fields = [...fields.toArray(), ...this.getModuleSpecificDefaultFields(module, defaultFields)];
			// to be consumed by module model
			set(this, `${module}FormFields`, A(fields));
			// to be consumed by view-query-form sidebar for generating model from queryHash
			this.setFormFieldsNames(fields, module);

			// Applicable only for ticket module
			if (module === 'ticket') {
				this.setActiveStatusChoices(module);
				this.filterSourceFieldChoices(module);
				if (this.currentAccount.isMultiWorkspaceMode) {
					this.setWorkspaceChoices(module);
				}
			}

			if (LOOKUP_FIELDS_DATA_SOURCE_SUPPORTED_MODULES.includes(module)) {
				updateLookupFieldsDatasourceMap(fields, module, this.currentAccount);
			}

			if (module === 'problem' || module === 'change' || module === 'release') {
				this.currentAccount.isMultiWorkspaceMode && this.setWorkspaceChoices(module);
			}
		}
	}

	/**
	 * public
	 */
	@(task(function* (module, defaultFields, workspace, options = {}) {

		const formFieldModel = `${module}-form-field`; // model name
		if(swCachedModules.includes(module)){
			this.recentlyVisitedSWCachedModule = module;
		}
		let urlPath = options.moduleFieldsUrlPath || `${module}_form_fields`;
		let fields;

		if (workspace) {
			urlPath = `ws/${workspace}/${urlPath}`;
		} else {
			fields = yield this.store.peekAll(formFieldModel);
		}
		
		if(options.moduleFieldsUrlPrefix) {
			urlPath = `${options.moduleFieldsUrlPrefix}/${urlPath}`;
		}

		const pushToStoreAndPeekData = (payload, options) => {
			// Manual push is necessary to update the store, since store call was not involved
			run(() => {
				this.store.unloadAll(`${module}FormField`);
			});
			const key = options.moduleFieldsPayloadKey || `${underscore(module)}_fields`;
			this.store.pushPayload({ [`${module}FormFields`]: payload[key] });
			return this.store.peekAll(`${module}FormField`);
		};

		if (isEmpty(fields)) {
			fields = A([]);

			let swReg = yield this.serviceWorkerService.currentSWRegistration;

			// Manual interventions needed because of PJAX !!
			// To handle sw boot-up delay on very first load times
			if (swCachedModules.includes(module) && swReg?.active && this.pjaxSWInterceptor.canIntercept) {

				this._isSecFetchRunning = true;

				let callback = (payload) => {
					fields = payload[`${underscore(module)}_fields`];

					if (module === 'ticket') this.setModuleFormFieldsMeta(module, payload.meta);

					// Form fields specific processing
					FieldUtils.handlePrefixPreProcessing(fields);

					fields = pushToStoreAndPeekData(payload, options);

					this.onFetchFieldsSuccess(fields, module, defaultFields);

					this._isSecFetchRunning = false;

					this.moduleFieldsUpdated = true;
					this.moduleFieldsLoadTracker[`${module}FieldsLoaded`] = true;
				}

				let options = { urlPath, headers: this.requestHeaderService.headers, callback: callback.bind(this) };
				this.pjaxSWInterceptor.addInterceptor.perform(options);
				if(workspace){
					this.setMostRecentWSData(module, workspace);
				}

				// wait until the interception op is done !
				yield waitForProperty(this, '_isSecFetchRunning', false);
			} else {
				// incase SW is not active, we are clearing off the flags which was set in legacy to ember transition
				localStorage.removeItem('pjax-to-ember-with-sw-cache');
				localStorage.removeItem('pjax-to-ember-without-sw-cache');
				if (workspace) {
					fields = yield this.fetch.request(urlPath).then((payload) => {
						if (module === 'ticket') this.setModuleFormFieldsMeta(module, payload.meta);
						FieldUtils.handlePrefixPreProcessing(payload[`${underscore(module)}_fields`]);
						return pushToStoreAndPeekData(payload, options);
					}).catch(() => {
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					});
					this.setMostRecentWSData(module, workspace);
					this.onFetchFieldsSuccess(fields, module, defaultFields);
				} else {
					//'If' check to avoid duplicate API calls - If SW is in the process of refilling the module's form fields(non esm)
					if (!this.reloadModels.moduleFetchTracker[`${module}FieldsFetchPending`]) {
						fields = yield this.store.findAll(formFieldModel).catch(() => {
							this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
						});
						this.onFetchFieldsSuccess(fields, module, defaultFields);
					} else {
						yield waitForProperty(this.reloadModels, `moduleFetchTracker[${module}FieldsFetchPending]`, false);
					}
				}
				this.moduleFieldsUpdated = true;
				this.moduleFieldsLoadTracker[`${module}FieldsLoaded`] = true;
			}
		}
		else {
			this.onFetchFieldsSuccess(fields, module, defaultFields);
		}
	})) _fetchModuleFieldsInternal;

	/*
		This method will make the module fields call 'restartable' at module level
		info : at any point only one WS's {module} form fields will be there in the ember store
	*/
	@(task(function* (module, defaultFields, workspace, options = {}) {
		if(this[`${module}FieldsFetchTaskInstance`]?.isRunning) {
			this[`${module}FieldsFetchTaskInstance`].cancel();
		}

		this[`${module}FieldsFetchTaskInstance`] = this._fetchModuleFieldsInternal.perform(module, defaultFields, workspace, options);
		yield this[`${module}FieldsFetchTaskInstance`];

	})) fetchModuleFields;
}
