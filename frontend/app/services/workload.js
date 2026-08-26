import moment from 'moment';
import Service from '@ember/service';
import ArrayProxy from '@ember/array/proxy';
import WorkloadAssignment from 'freshservice/Class/WorkloadAssignment';

import { A } from '@ember/array';
import { get } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { storageFor } from 'ember-local-storage';
import { isEmpty, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';
import { underscore, camelize } from '@ember/string';
import { singularize, pluralize } from 'ember-inflector';
import { SR_TYPES } from 'freshservice/constants/ticket';
import { jsonStringify } from 'freshservice/utils/common';
import { MAJOR_INCIDENT, INCIDENT } from 'freshservice/constants/tickets/details';
import { API_TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import { serializeQueryParams } from 'ember-fetch/utils/serialize-query-params';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { MANAGE_ASSIGNMENT, ENTITY_TYPE, FILTER_NAME, GANTT_API_URLS, EFFORT_PER_DAY_QUERY, FILTER_OPERATORS, FILTER_UNIQUE_KEY, STATE_FILTER_QUERY, PROJECT_FILTER_KEYS, DEFAULT_MULTI_SORT_OPTIONS, WLM_UPDATE_ISSUE_MAPPING, WLM_UPDATE_ISSUE_FIXED_MAPPING, entityLabelTranslation, WLM_DATE_FORMATS, HOURS_PER_DAY, WLM_UPDATE_ISSUE_MAPPING_WITHOUT_TRANSFORM } from 'freshservice/constants/workload';

export default class WorkloadService extends Service {
	@service intl;
	@service fetch;
	@service store;
	@service moment;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service moduleFields;
	@service flashMessages;
	@service dhtmlxScheduler;
	@storageFor('workload') workloadLocalStorage;

	entityTracker = {};
	sliderTotalData = A([]);
	fetchedPagesList = A([]);
	entityBucket = A([]);
	sliderItemsList = A([]);
	sliderItemsBucket = A([]);
	selectedEntityTypes = A([]);

	@tracked _isWorkloadEnabled = false;

	get isWorkloadEnabled() {
		return this._isWorkloadEnabled;
	}

	get canFetchMoreEntityData() {
		let canFetch = false;
		/* eslint-disable no-unused-vars */
		for (let entity in this.entityTracker) {
			if (this.entityTracker[entity]['hasNext']) {
				canFetch = true;
				break;
			}
		}
		return canFetch;
	}

	get chunkFromBucket() {
		// retrieve 30 entity data per page
		return this.entityBucket.splice(0, 30);
	}

	get chunkFromAssignmentSlidersBucket() {
		// retrieve 30 entity data per page
		return this.sliderItemsBucket.splice(0, 30);
	}

	get selectedEntityTypesHash() {
		return this.getAllowedEntityTypes().filter((type) => {
			if (this.selectedEntityTypes.includes(type.value)) {
				return type;
			}
		});
	}

	get allowedEntities() {
		return this.getAllowedEntityTypes().map(entity => entity.value);
	}

	get canAccessProjectsTask() {
		return this.currentAccount.hasFeature('fr_project') && !this.currentUser.isAssumedUser &&
			this.currentUser.hasAbilities(['view_projects', 'manage_all_projects', 'work_on_projects', 'manage_own_projects'])
	}

	get hasEntities() {
		return !(this.currentUser.isAssumedUser && (this.allowedEntities && !this.allowedEntities.length));
	}

	get canAccessItTask() {
		let hasItilModules = this.currentAccount.hasFeature('itil_modules');
		return (hasItilModules && this.currentUser.hasAbility('view_changes')) ||
			(hasItilModules && this.currentUser.hasAbility('view_problems')) ||
			(hasItilModules && this.currentUser.hasAbility('view_releases')) ||
			this.currentUser.hasAbility('manage_tickets')
	}

	/**
	 * Get list of allowed entity type for current logged in user
	 * @returns { Array }
	 */
	getAllowedEntityTypes(showAllEntityTypeOption) {
		let hasItilModules = this.currentAccount.hasFeature('itil_modules');
		let allTypes = [{
			label: this.intl.t('fs.common.all'),
			value: 'all',
			hasAccess: showAllEntityTypeOption
		},
		{
			label: this.intl.t('fs.modules.tasks'),
			value: ENTITY_TYPE.IT_TASK,
			hasAccess: this.canAccessItTask,
		},
		{
			label: this.intl.t('fs.workload.entity_types.project_tasks'),
			value: ENTITY_TYPE.PROJECT_TASK,
			hasAccess: this.canAccessProjectsTask,
		},
		{
			label: this.intl.t('fs.modules.changes'),
			value: ENTITY_TYPE.CHANGE,
			hasAccess: hasItilModules && this.currentUser.hasAbility('view_changes'),
		},
		{
			label: this.intl.t('fs.modules.problems'),
			value: ENTITY_TYPE.PROBLEM,
			hasAccess: hasItilModules && this.currentUser.hasAbility('view_problems'),
		},
		{
			label: this.intl.t('fs.modules.releases'),
			value: ENTITY_TYPE.RELEASE,
			hasAccess: hasItilModules && this.currentUser.hasAbility('view_releases'),
		},
		{
			label: this.intl.t('fs.modules.Tickets'),
			value: ENTITY_TYPE.TICKET,
			hasAccess: this.currentUser.hasAbility('manage_tickets'),
		}];
		return allTypes.filter((type, index) => {
			if (type.hasAccess) {
				type.id = index;
				return type;
			}
		});
	}
	/**
	 * method to fetch workload assignemnt metrics for a user
	 * @param {string} userId
	 * @returns { Promise } api response
	 */
	getAssignmentsMetrics(userId) {
		let apiPath = this.intl.formatMessage(MANAGE_ASSIGNMENT.API_PATH.METRICS, { userId });
		return this.fetch.request(apiPath + `?entity_type=${this.selectedEntityTypes.join(',')}`, {
			method: 'GET'
		});
	}

	/**
	 * method to enable/disable workload management
	 * @param {boolean} enabledState
	 * @returns { Promise } api response
	*/
	toggleWorkloadManagementFeature(enabledState, deleteDefaultWorkflow = false) {
		return this.fetch.request('workload/settings', {
			method: 'PUT',
			body: { enabled: enabledState, delete_default_workflows: deleteDefaultWorkflow }
		});
	}

	/**
	 * method to fetch the assgiment for a user based on entity type
	 * @param {string} modelName - ticket | project-task | change | problem | release | it-task
	 * @param {object} infinityModelOptions - ember-infinity modelOption
	 * @returns {ArrayProxy} => Paginated response
	*/
	async fetchAssignments(modelName, infinityModelOptions) {
		let modelOptions = Object.assign({}, infinityModelOptions);
		let entityData = await Promise.all(this.getSliderModules(modelOptions))
		this._transformAndAddToBucket(entityData, modelOptions);
		return ArrayProxy.create({ content: this.chunkFromAssignmentSlidersBucket, meta: { has_next: this.sliderItemsList.length } });
	}

	/**
	 * Fetches the response for count=only Filtered Index API's for pagination
	 * @param {object} infinityModelOptions - ember-infinity modelOption
	 * @return {Array} Returns array of resolved promises for count=only API's
	*/
	async fetchCountInfo(infinityModelOptions) {
		let modelOptions = Object.assign({}, infinityModelOptions);
		let entityData = await Promise.all(this.getSliderModules(modelOptions));
		return entityData;
	}

	/**
	 * Fetches the response for count=only Gantt API's for pagination
	 * @param {object} infinityModelOptions - ember-infinity modelOption
	 * @return {Array} Returns array of resolved promises for count=only Gantt API's
	*/
	async fetchDayCountInfo(infinityModelOptions) {
		if (infinityModelOptions.currentEntity.includes(ENTITY_TYPE.IT_TASK)) {
			infinityModelOptions.queryHash = this.removeWorkspaceQueryOnTasks(infinityModelOptions);
		}
		let queryParams = { user_ids: infinityModelOptions.userId, period: infinityModelOptions.period, only: 'count' };
		let concurrentData = await Promise.all(this.loadConcurrentEntities({ ...queryParams, ...EFFORT_PER_DAY_QUERY[infinityModelOptions.planType] }, infinityModelOptions));
		return concurrentData;
	}

	/**
	 * method to construct query hash for all entity types
	 * @param {string} modelName - ticket | project-task | change | problem | release | it-task
	 * @param {object} infinityModelOptions - ember-infinity modelOption
	 * @returns
	*/
	fetchQueryParams(modelName, infinityModelOptions) {
		switch (modelName) {
			case ENTITY_TYPE.TICKET:
				return `query_hash=${this.getTicketQueryHash(infinityModelOptions)}`;
			case ENTITY_TYPE.PROJECT_TASK:
				return this.getProjectQueryHash(infinityModelOptions, true);
			case ENTITY_TYPE.CHANGE:
			case ENTITY_TYPE.PROBLEM:
			case ENTITY_TYPE.RELEASE:
			case ENTITY_TYPE.IT_TASK:
				return `query_hash=${this.getPCRqueryHash(infinityModelOptions)}`;
		}
	}


	/**
	 * method to fetch the day level data for a user based on the filter applied
	 * @param {string} modelName - ticket | project-task | change | problem | release | it-task
	 * @param {object} infinityModelOptions - ember-infinity modelOption
	 * @returns
	*/
	async fetchDayLevelInfo(modelName, infinityModelOptions) {
		this.fetchedPagesList.push(infinityModelOptions.page);
		if (infinityModelOptions.currentEntity.includes(ENTITY_TYPE.IT_TASK)) {
			infinityModelOptions.queryHash = this.removeWorkspaceQueryOnTasks(infinityModelOptions);
		}
		let queryParams = { user_ids: infinityModelOptions.userId, period: infinityModelOptions.period };
		let concurrentData = await Promise.all(this.loadConcurrentEntities({ ...queryParams, ...EFFORT_PER_DAY_QUERY[infinityModelOptions.planType] }, infinityModelOptions));
		this.updateBucket(concurrentData, false);
		let currentChunk = this.chunkFromBucket;
		this.pushDayInfoToStore(currentChunk);
		if (!this.canFetchMoreEntityData && this.entityBucket.length) {
			this.pushDayInfoToStore(this.entityBucket);
			currentChunk = [...currentChunk, ...this.entityBucket];
		}
		let content = this.transformToWorkloadAssignment(currentChunk);
		this.sliderTotalData.push(...content);
		return ArrayProxy.create({ content, meta: { has_next: this.canFetchMoreEntityData } });
	}

	/**
	 * method to push day level information to store
	 * @param {array} chunkPayload
	 * @returns {}
	*/
	pushDayInfoToStore(chunkPayload) {
		chunkPayload.forEach(chunk => {
			chunk.id = chunk.display_id ? chunk.display_id : chunk.id;
			let type = chunk.type === 'project_task' ? 'issue' : chunk.type;
			let normalizedPayload = this.store.normalize(type, chunk);
			delete normalizedPayload.data.relationships;
			this.store.push(normalizedPayload)
		});
	}
	/**
	 * method to check whether the current user can access the workload settings page
	 * @returns {boolean} boolean which indicates whether the user has access or not
	*/
	hasWorkloadAdminAccess() {
		const WORKLOAD_ACCESSIBLE_PLANS = ['Enterprise', 'Pro'];
		return (this.currentUser.isPlayGod && (WORKLOAD_ACCESSIBLE_PLANS.includes(this.currentAccount.subscription.subscription_plan)))
	}

	/**
	 * method to check whether the current account has workload configured
	 * @returns {boolean} boolean which indicates whether the workload feature is enabled or not
	*/
	async hasWorkloadConfigEnabled() {
		try {
			let workloadSettingsConfig = await this.fetch.request('workload/settings');
			this.setWorkloadEnabledState(workloadSettingsConfig.enabled);
			return workloadSettingsConfig;
		}
		catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			return { enabled: false };
		}

	}

	/**
	 * Sets the workload enabled state
	 * @param {boolean} isEnabled - Indicates whether workload enabled or disabled
	*/
	setWorkloadEnabledState(isEnabled) {
		this._isWorkloadEnabled = isEnabled;
	}

	/**
	 * method to construct FR query params to filter
	 * query_params[query_hash][0][condition]=id&query_params[query_hash][0][operator]=is_in&query_params[query_hash][0][value]=11,2,3
	 * @param {object} FILTER_PROJECT_HASH
	 * @param {object} VALUE_OPTIONS
	 * @returns {string} queryString
	*/
	constructFRQuery(FILTER_PROJECT_HASH, VALUE_OPTIONS) {
		let queryString = '';
		Object.keys(FILTER_PROJECT_HASH).forEach((key, index) => {
			queryString += `query_params[query_hash][${index}][condition]=${FILTER_PROJECT_HASH[key].condition}&`;
			queryString += `query_params[query_hash][${index}][operator]=${FILTER_PROJECT_HASH[key].operator}&`;
			queryString += `query_params[query_hash][${index}][value]=${VALUE_OPTIONS[key]}&`;
		})
		return queryString;
	}


	/**
	 * Generates the payload for PCR
	 * @param {String} entityName => Can be Problem, Change, Release
	 * @param {Object} infinityModelOptions => Infinity model Options with query hash, sort parameters
	 * @return {} => Request
	*/
	_makePCRLists(entityName, infinityModelOptions) {
		if (entityName === (ENTITY_TYPE.IT_TASK)) {
			infinityModelOptions.queryHash = this.removeWorkspaceQueryOnTasks(infinityModelOptions);
		}
		infinityModelOptions.queryHash.push({ condition: 'status', operator: 'is_in', type: 'default', value: ['0'] });
		let body = {
				filter_name: FILTER_NAME,
				wf_order: infinityModelOptions.sortBy,
				wf_order_type: infinityModelOptions.sortOrder,
				page: infinityModelOptions.page,
				per_page: infinityModelOptions.per_page,
				list_headers: false,
				data_hash: this.getPCRqueryHash(infinityModelOptions)
		}
		if ('only' in infinityModelOptions) body['only'] = 'count';
		return this.fetch.request(MANAGE_ASSIGNMENT.API_PATH[`${entityName}_list`], {
			method: 'POST',
			body
		}).then(function (response) {
			'data' in response && response.data.forEach(data => delete data.workspace);
			return { entityName, response }
		})
	}

	/**
	 * Constructs the payload and makes transformations
	 * @param {String} entityName => Can be Problem, Change, Release
	 * @param {*} response => Response received from the call
	 * @return {ArrayProxy} => response converted to Array Proxy
	*/
	_constructPCRPayload(entityName, response) {
		let pushPayloadHash = {};
		response.data.forEach(data => {
			data.id = data.display_id || data.id;
			data.subject = data.subject || data.ticket_subject;
			data.status = data.status || data.status_id;
		})
		pushPayloadHash[pluralize(entityName)] = response.data;
		this.store.pushPayload(entityName, pushPayloadHash);
		response.data = this.transformToWorkloadAssignment(response.data, entityName);
		return this._resolveResponseWithArrayProxy(response, 'data');
	}

	/**
	 * method to extract queryHash logic
	 * @param {object} infinityModelOptions - ember-infinity modelOption
	 * @returns queryString
	*/
	getPCRqueryHash(infinityModelOptions) {
		return jsonStringify(this.getFilterQueryHash(infinityModelOptions.queryHash, infinityModelOptions.userId, 'PCR'))
	}

	/**
	 * Generates the payload for Tickets
	 * @param {Object} infinityModelOptions => Infinity model Options with query hash, sort parameters
	 * @return {} => Request
	*/
	_makeTicketList(infinityModelOptions) {
		infinityModelOptions.queryHash.push({ condition: 'status', operator: 'is_in', type: 'default', value: ['0'] });
		let queryParams = this.getTicketQueryHash(infinityModelOptions);
			//since the wlm planned fields are not indexed in search service we need to resort to db, need to remove this once the fields are indexed
			queryParams = queryParams + '&fallback=db';
		let apiPath = `${MANAGE_ASSIGNMENT.API_PATH.ember_ticket_list}?${queryParams}`;
		return this.fetch.request(apiPath, {
			method: 'GET'
		}).then(function (response) {
			return {
				entityName: ENTITY_TYPE.TICKET,
				response
			}
		})
	}

	/**
	 * Constructs the payload and makes transformations
	 * @param {*} response => Response received from the call
	 * @return {ArrayProxy} => response converted to Array Proxy
	*/
	_constructTicketPayload(response) {
		let pushPayloadHash = {}
		response.tickets.forEach(data => data.id = data.display_id ? data.display_id : data.id);
		pushPayloadHash[pluralize(ENTITY_TYPE.TICKET)] = response.tickets;
		this.store.pushPayload(ENTITY_TYPE.TICKET, pushPayloadHash);
		response.tickets = this.transformToWorkloadAssignment(response.tickets, ENTITY_TYPE.TICKET);
		return this._resolveResponseWithArrayProxy(response, 'tickets');
	}

	/**
	 * Constructs the error notification messages that will open up the slider to show the consolidated failures
	 * @param {Object} bulkAssignPayload - response -> Bulk Assign/Pick up Action response - selectedRows -> Entity Model of selected rows - failureHandler - Callback  to notify the errors to the user - moules -> Module Name
	 * @return {Array} MessagesList - Consolidated Error Messages
	*/
	constructBulkAssignFailureMessages(bulkAssignPayload) {
		let { response, selectedRows, failureHandler, modules } = bulkAssignPayload;
		let messagesList = [];
		let failedEntityIds = [];
		if (response) {
			let failedEntitiesLength = 0;
			response.errors.forEach(item => {
				failedEntityIds = failedEntityIds.concat(item.ids)
			})
			failedEntitiesLength = failedEntityIds.length

			if (failedEntitiesLength === 1) {
				let failedEntity = selectedRows.find((entity) =>
					failedEntityIds.includes(entity.displayId ? +entity.displayId : +entity.id));

				let failMsg = this.intl.t(`fs.bulk_actions.error_heading.${response.errors[0].code}`);
				messagesList = [
					{
						link: {
							text: `#${'humanDisplayId' in failedEntity ? failedEntity.humanDisplayId : failedEntity.key}`,
							action: () => failureHandler(response, failedEntityIds)
						}
					},
					{
						text: failMsg
					}]
			} else {
				let failMsg = this.intl.t('fs.tickets.assign_failure_message');
				messagesList = [
					{
						link: {
							text: `${failedEntityIds.length} ${this.intl.t(`fs.modules.${modules}`)}`,
							action: () => failureHandler(response, failedEntityIds)
						}
					},
					{
						text: failMsg
					}
				]
			}
		}
		return messagesList;
	}

	/**
	 * method to extract queryHash logic
	 * @param {object} infinityModelOptions - ember-infinity modelOption
	 * @returns queryString
	*/
	getTicketQueryHash(infinityModelOptions) {
		let params = {
			order_by: infinityModelOptions.sortBy,
			order_type: infinityModelOptions.sortOrder,
			page: infinityModelOptions.page,
			per_page: infinityModelOptions.per_page
		};
		if ('only' in infinityModelOptions) params['only'] = 'count';
		let filterQueryHash = `query_hash=${jsonStringify(this.getFilterQueryHash(infinityModelOptions.queryHash, infinityModelOptions.userId, 'ticket'))}`;
		return `${serializeQueryParams(params)}&${filterQueryHash}`;
	}

	/**
	 * Combine calls for the available entities to get data
	 * @param {Object} modelOptions => Infinity Model options
	 * @return {[]} Array of promises
	*/
	getSliderModules(modelOptions) {
		// Adding Object.assign({}, modelOptions); in every module type so that one module types' options will not be set in another. For example if tickets, projects tasks is selected, status may be set in project task but project task expects status_id.
		return this.sliderItemsList.map(module => {
			let response;
			if (module === ENTITY_TYPE.TICKET) {
				response = this._makeTicketList(Object.assign({}, modelOptions));
			}
			else if (module === ENTITY_TYPE.PROJECT_TASK) {
				response = this._makeProjectTaskList(Object.assign({}, modelOptions));
			}
			else {
				response = this._makePCRLists(module, Object.assign({}, modelOptions));
			}
			return response;
		})
	}

	/**
	 * Transform the response payload and sort them accordingly
	 * @param {[]} sliderData => Payload of all the selected entities
	 * @param {Object} modelOptions => Infinity Model options
	*/
	_transformAndAddToBucket(sliderData, modelOptions) {
		this.fetchedPagesList.push(modelOptions.page);
		sliderData.forEach(payload => {
			let { entityName, response } = payload;
			let transformedPayload;
			switch (entityName) {
				case ENTITY_TYPE.TICKET:
					transformedPayload = this._constructTicketPayload(response);
					break;
				case ENTITY_TYPE.PROJECT_TASK:
					transformedPayload = this._constructProjectTaskPayload(response);
					break;
				case ENTITY_TYPE.CHANGE:
				case ENTITY_TYPE.PROBLEM:
				case ENTITY_TYPE.RELEASE:
				case ENTITY_TYPE.IT_TASK:
					transformedPayload = this._constructPCRPayload(entityName, response);
					break;
				default:
					throw new Error(`could not find the index api impl for ${entityName}`);
			}
			this.updateSliderItemsListTracker(transformedPayload.meta, entityName);
			this.sliderItemsBucket.push(...transformedPayload.content);
			this.sliderTotalData.push(...transformedPayload.content);
		})
		if (modelOptions.shouldSort && DEFAULT_MULTI_SORT_OPTIONS.includes(modelOptions.sortBy)) {
			this.sliderItemsBucket = this.sortSliderData(modelOptions, this.sliderItemsBucket);
			this.sliderTotalData = this.sortSliderData(modelOptions, this.sliderTotalData);
		}
	}

	/**
	 * Performs sort based on four date type fields => updated_at, created_at, planned_start_date, planned_end_date
	 * @param {Object} modelOptions => Infinity Model Options
	 * @return {Array} Sorted data in asc or desc order
	 */
	sortSliderData(modelOptions, bucket) {
		return bucket.sort((entityA, entityB) => {
			if (modelOptions.sortOrder === 'asc') {
				return moment(entityA[camelize(modelOptions.sortBy)]) - moment(entityB[camelize(modelOptions.sortBy)]);
			}
			else {
				return moment(entityB[camelize(modelOptions.sortBy)]) - moment(entityA[camelize(modelOptions.sortBy)]);
			}
		});
	}

	/**
	 * Generates the payload for Project Tasks
	 * @param {Object} infinityModelOptions => Infinity model Options with query hash, sort parameters
	 * @return {} => Request
	*/
	_makeProjectTaskList(infinityModelOptions) {
		let params = {};
		let queryParams = {
			sort: infinityModelOptions.sortBy,
			sort_type: infinityModelOptions.sortOrder,
			page: infinityModelOptions.page,
			per_page: infinityModelOptions.per_page
		};
		infinityModelOptions.queryHash.push({ condition: 'status_id', operator: 'is_in', type: 'default', value: ['-101'] });
		queryParams.query_hash = this.getProjectQueryHash(infinityModelOptions)
		params.query_params = queryParams;
		let apiPath = `${MANAGE_ASSIGNMENT.API_PATH.project_task_list}?${serializeQueryParams(params)}`
		return this.fetch.request(apiPath, {
			method: 'GET'
		}).then(function (response) {
			return {
				entityName: ENTITY_TYPE.PROJECT_TASK,
				response
			}
		})
	}
	/**
	 * Constructs the payload and makes transformations
	 * @param {*} response => Response received from the call
	 * @return {ArrayProxy} => response converted to Array Proxy
	*/
	_constructProjectTaskPayload(response) {
		let responseBody = response.body;
		this.store.pushPayload('issue', responseBody);
		responseBody.issues = this.transformToWorkloadAssignment(responseBody.issues, ENTITY_TYPE.PROJECT_TASK, true);
		return this._resolveResponseWithArrayProxy(responseBody, 'issues');
	}

	/**
	 * method to extract queryHash logic
	 * @param {object} infinityModelOptions - ember-infinity modelOption
	 * @returns serialized params
	*/
	getProjectQueryHash(infinityModelOptions, shouldSerialize = false) {
		let params = this.getFilterQueryHash([...this.buildFilterQuery({ modelName: ENTITY_TYPE.PROJECT_TASK, modelOptions: infinityModelOptions, filterOptions: WorkloadAssignment.getFilterOptions(ENTITY_TYPE.PROJECT_TASK) }), ...infinityModelOptions.queryHash], null, ENTITY_TYPE.PROJECT_TASK);

		if (shouldSerialize) {
			let hash = { query_hash: params };
			return serializeQueryParams(hash);
		}
		return params;
	}

	/**
	 * constructs the payload for project task event callback
	 * @param {*} response - Project task update responsne
	 * @param {*} issueTypeLevel - Issue type level
	 * @param {boolean} [shouldTransform=false]
	 * @return {Object} payload for event callback
	*/
	constructEventCallbackPayload(response, issueTypeLevel, shouldTransform = false) {
		let payload = {};
		/* eslint-disable no-unused-vars */
		for (let key in WLM_UPDATE_ISSUE_MAPPING) {
			if (shouldTransform) {
				payload[key] = get(response, WLM_UPDATE_ISSUE_MAPPING_WITHOUT_TRANSFORM[key]);
			}
			else {
				payload[key] = get(response, WLM_UPDATE_ISSUE_MAPPING[key]);
			}
		}
		payload = { ...payload, ...WLM_UPDATE_ISSUE_FIXED_MAPPING }
		payload['issue_type_level'] = issueTypeLevel ? issueTypeLevel : this.store.peekRecord('issueType', response.get('issueTypeId'))?.level;
		return { workload: payload };
	}

	/**
	 * method to push payload to ember store
	 * @param {String} entityName - name of entity for transforming
	 * @param {Array} data - list of data to be pushed
	 * @returns {Array} - list of transformed WorkloadAssignment type
	 */
	pushToStore(entityName, data) {
		let pushPayloadHash = {};
		data.forEach(data => data.id = data.display_id ? data.display_id : data.id);
		pushPayloadHash[pluralize(entityName)] = data;
		this.store.pushPayload(entityName, pushPayloadHash);
	}

	/**
	 * Returns status, priority, due_date from all entity type
	 * @param {object} data - Single entity response
	 * @returns {object} -> {status, priority, due_date}
	*/
	getUnassignedInfoFields(data, entityName) {
		let fields = {};
		let fieldsHash = this.moduleFields[`${entityName}FormFieldHash`];
		const getValuefromChoice = (choices, id) => choices.find(choice => choice.id === id);
		if (fieldsHash) {
			let status = getValuefromChoice(fieldsHash.status.choices, data.status ? data.status : data.status_id);
			let priority = getValuefromChoice(fieldsHash.priority.choices, data.priority ? data.priority : data.priority_id);
			fields['status'] = status ? status.value : null;
			fields['priority'] = priority ? priority.value : null;
			fields['dueBy'] = data.due_by;
		}
		if (entityName === 'task') {
			let taskableType = API_TASK_TYPE_MAPPING[data.taskable_type];
			if(taskableType) {
				let statusChoices = this.store.peekAll(`${taskableType}-task-field`).findBy('name', 'status').choices;
				fields['hasDeletedStatus'] = statusChoices.find(status => status.id == data.status)?.choice_options?.deleted === 'true';
			}
			fields['status'] = data.status_name;
			fields['dueBy'] = data.due_date;
		}
		else if (entityName === 'project_task') {
			fields['status'] = data.status;
			fields['priority'] = data.priority === '-' ? this.intl.t('fs.common.not_set') : data.priority;
		}
		return fields;
	}

	/**
	 * method to transform response to a unified object WorkloadAssignment type
	 * @param {Array} datas - list of data to be transformed
	 * @param {String} entityName - name of entity for transforming
	 * @returns {Array} - list of transformed WorkloadAssignment type
	*/
	transformToWorkloadAssignment(datas, entityName) {
		let mappingKeys = WorkloadAssignment.deserilizedMappingKeys(entityName) || {};
		return datas.map((data) => {
			mappingKeys = ('type' in data && ![ENTITY_TYPE.IT_TASK, INCIDENT, MAJOR_INCIDENT, ...SR_TYPES].includes(data['type'])) ? WorkloadAssignment.workItemDeserilizedMappingKeys(data['type']) : mappingKeys;
			let entity = entityName ? entityName : data['type'];
			const { status, priority, dueBy, hasDeletedStatus } = this.getUnassignedInfoFields(data, entity);
			return new WorkloadAssignment({
				entityName: entity,
				type: entity,
				id: data[this.normalizeKey('id', mappingKeys)],
				title: data[this.normalizeKey('title', mappingKeys)],
				humanDisplayId: data[this.normalizeKey('humanDisplayId', mappingKeys)],
				plannedStartDate: data[this.normalizeKey('plannedStartDate', mappingKeys)],
				plannedEndDate: data[this.normalizeKey('plannedEndDate', mappingKeys)],
				plannedEffort: data[this.normalizeKey('plannedEffort', mappingKeys)],
				displayId: data[this.normalizeKey('displayId', mappingKeys)],
				isEditable: data[this.normalizeKey('isEditable', mappingKeys)],
				statusCategory: data[this.normalizeKey('statusCategory', mappingKeys)],
				effortPerDay: data[this.normalizeKey('effortPerDay', mappingKeys)],
				createdAt: this.normalizeKey('createdAt', mappingKeys) in data ? data[this.normalizeKey('createdAt', mappingKeys)] : data[this.normalizeKey('createdAtDate', mappingKeys)],
				updatedAt: data[this.normalizeKey('updatedAt', mappingKeys)],
				workspaceId: data[this.normalizeKey('workspaceId', mappingKeys)],
				status,
				priority,
				dueBy,
				hasDeletedStatus
			})
		});
	}

	/**
	 * Based on the browser's time and current user timezone this method will calculate the difference between them
	 * @return {Integer} Difference in minutes
	*/
	getZoneDifferenceInMinutes() {
		return moment(moment().format(WLM_DATE_FORMATS.fullDateTime)).diff(moment(this.moment.moment().format(WLM_DATE_FORMATS.fullDateTime)), 'minutes');
	}

	/**
	 * Handles gantt bar extension for move scenario, ideally the bar will be extended for one more day during move
	 * This will handle the update payload and the plotting payload to prevent the gantt bar from extending
	 * @param {Object} updatedPayload - API payload
	 * @param {Object} updatedEvent - Plotting payload
	*/
	handleMoveExtension(updatedPayload, updatedEvent) {
		let endDateKey = updatedEvent.type === ENTITY_TYPE.PROJECT_TASK ? 'due_by' : 'planned_end_date';
		let startDateKey = updatedEvent.type === ENTITY_TYPE.PROJECT_TASK ? 'start_date' : 'planned_start_date';
		updatedPayload[endDateKey] = updatedPayload[endDateKey].subtract(1, 'day');

		if (updatedPayload[endDateKey].isSame(updatedPayload[startDateKey])) {
			updatedPayload[startDateKey] = moment(updatedPayload[startDateKey]).startOf('day');
			updatedPayload[endDateKey] = moment(updatedPayload[startDateKey]).endOf('day').add(this.getZoneDifferenceInMinutes(), 'minutes');
			let difference = moment(updatedPayload[startDateKey]).endOf('day').add(this.getZoneDifferenceInMinutes(), 'minutes').diff(moment(updatedPayload[startDateKey]).startOf('day'), 'hours');
			if (difference > HOURS_PER_DAY) {
				difference = difference - HOURS_PER_DAY;
				updatedPayload[endDateKey] = updatedPayload[endDateKey].subtract(HOURS_PER_DAY, 'hours');
			}
		}
		updatedEvent.end_date = this.dhtmlxScheduler.schedulerInstance.date.add(updatedEvent.end_date, -1, 'day');
	}

	/**
	 * Handles success scenario
	 * @param {Object} response - Drag/move update response
	 * @param {Object} updatedEvent - Event information
	*/
	handleSuccessDragUpdate(response, updatedEvent) {
		if (updatedEvent.type === ENTITY_TYPE.PROJECT_TASK) {
			this.store.pushPayload('issue-type', { issue_types: response.issue_types });
			response.issue.entity_id = response.issue.id;
			response.issue.end_date = response.issue.due_by;
			this.fetch.request(`workload/event-callback`, { method: 'POST', body: this.constructEventCallbackPayload(response.issue, this.store.peekRecord('issueType', response.issue['issue_type_id']).level, true) }, false);
		}
	}

	/**
	 * Rollbacks to previous state where gantt was present
	 * @param {Object} updatedEvent - Event information
	 * @param {Object} latestDragEvent - Data on the latest drag event
	 * @param {String} initialPosition - Previous section from where gantt was dragged
	*/
	ganttEventFailureFallback(updatedEvent, latestDragEvent, initialPosition) {
		updatedEvent.start_date = latestDragEvent.start_date;
		updatedEvent.end_date = latestDragEvent.end_date;
		if (initialPosition) updatedEvent.section_id = initialPosition;
		this.dhtmlxScheduler.plotEvents([updatedEvent]);
		let prevUser = updatedEvent.section_id.replace('_count', '');
		document.querySelector(`[data-row-id="${prevUser}"]`).scrollIntoView({ behaviour: 'smooth', block: 'center', inline: 'nearest' });
	}

	/**
	 * Shows the flash message for failure scenario
	 * @param {Object} updatedEvent - Event information
	 * @param {String} userName - User to which event couldn't be assigned.
	*/
	showReassignmentFailureMessage(updatedEvent, userName) {
		this.flashMessages.danger(this.intl.t('fs.workload.gantt.reassign_failure', { entity: `${entityLabelTranslation(updatedEvent.type, this.intl).fs_capitalize()}`, userName }));
	}

	/**
	 * Update the events post gantt drag
	 * @param {*} url - Entity specific URL
	 * @param {*} payload - update payload with dates
	 * @param {*} type - entity type ['change','release','project_task','task','problem','ticket']
	*/
	handleDraggedEventUpdates(draggedEventUpdatePayload) {
		let { url, updatedPayload, updatedEvent, latestDragEvent, initialPosition, userName, mode } = draggedEventUpdatePayload;
		let didReassign = initialPosition && initialPosition !== updatedEvent.section_id;
		if (mode === 'move') this.handleMoveExtension(updatedPayload, updatedEvent, latestDragEvent);
		this.fetch.request(url, {
			method: 'PUT',
			body: updatedPayload
		}).then((response) => {
			this.flashMessages.clearMessages();
			this.handleSuccessDragUpdate(response, updatedEvent);
			didReassign ? this.flashMessages.success(this.intl.t('fs.workload.gantt.reassign_success', { userName })) : this.flashMessages.success(this.intl.t('fs.workload.gantt.drag_success'));
		}, (err) => {
			this.ganttEventFailureFallback(updatedEvent, latestDragEvent, initialPosition);
			if ('errors' in err) {
				let hasOtherFieldsIssue = true;
				err.errors.forEach(error => {
					if (error.field === 'planned_start_date' || error.field === 'planned_end_date') {
						hasOtherFieldsIssue = false;
						this.flashMessages.clearMessages();
						didReassign ? this.showReassignmentFailureMessage(updatedEvent, userName) : this.flashMessages.danger(`${this.intl.t(`fs.common.${error['field']}`)} - ${error['message']}`)
					}
				});
				if (hasOtherFieldsIssue) {
					didReassign ? this.showReassignmentFailureMessage(updatedEvent, userName) : this.flashMessages.danger(this.intl.t('fs.workload.assignment.mandatory_field_missing', {
						entity: `${entityLabelTranslation(updatedEvent.type, this.intl)}`
					}));
				}
			}
			else if (didReassign) {
				// Project task failure scenario
				this.showReassignmentFailureMessage(updatedEvent, userName);
			}
		});
	}

	/**
	 * method to build the list of filter query hash for an entity
	 * @param {object} options - { modelName, modelOptions, filterOptions}
	 * @returns {Array}
	*/
	buildFilterQuery(options) {
		let filterHash = [];
		options.filterOptions.reduce((filterHash, filterItem) => {
			let value = filterItem.value || options.modelOptions[filterItem.valuePath];
			if (typeof value === 'function') {
				value = value(options.modelOptions);
			}
			if (isPresent(value)) {
				let condition = (typeof filterItem.condition === 'function') ? filterItem.condition(options.modelOptions) : filterItem.condition;
				let filterParams = {
					condition,
					operator: filterItem.operator,
					value
				}
				if (options.modelName !== ENTITY_TYPE.PROJECT_TASK) {
					filterParams.ff_name = 'default';
				}
				filterHash.push(filterParams);
			}
			return filterHash;
		}, filterHash);
		return filterHash;
	}

	/**
	 * constructs query hash for state field in wlm filters
	 * @param {object} query - Holds the query for the state field
	 * @param {object} stateQueryHash -> Existing query hash to which the new query should be pushed
	 * @param {string} type -> Module -> TCPR,IT_TASK,PROJECT_TASK
	 * @returns {Array}
	*/
	buildStateQuery(query, stateQueryHash, type) {
		if (query.value.includes('overdue') && type !== 'project_task') {
			stateQueryHash.push(STATE_FILTER_QUERY, { 'condition': 'planned_end_date', 'operator': FILTER_OPERATORS.IS_GREATER_THAN, 'value': 'overdue' });
		}
		else if (query.value.includes('overdue') && type === 'project_task') {
			stateQueryHash.push({ 'condition': 'due_by', 'operator': FILTER_OPERATORS.IS_IN_THE_RANGE, 'value': '-9999' });
		}

		if (query.value.includes('today') && type !== 'project_task') {
			stateQueryHash.push(STATE_FILTER_QUERY, { 'condition': 'planned_end_date', 'operator': FILTER_OPERATORS.IS_GREATER_THAN, 'value': 'today' });
		}
		else if (query.value.includes('today') && type === 'project_task') {
			stateQueryHash.push({ 'condition': 'due_by', 'operator': FILTER_OPERATORS.IS_IN_THE_RANGE, 'value': '1' });
		}
	}

	/**
	 * Converts the planned values accordingly, TCPR expects as true, false while Project task expects 1, 0
	 * @param {Object} query -> Query for planned
	 */
	handlePlannedQuery(query, type) {
		if (type === ENTITY_TYPE.PROJECT_TASK) {
			query.value = query.value.map(plan => {
				if (plan === 'true') {
					return '1';
				}
				return '0';
			})
		}
		return query;
	}

	/**
	 * constructs query hash for wlm filters
	 * @param {object} queryHash - Holds the queryHash
	 * @param {string} UserId -> User info which has to be passed in query call
	 * @param {string} type -> Module -> TCPR,IT_TASK,PROJECT_TASK
	*/
	getFilterQueryHash(queryHash, userId, type) {
		let filterQueryHash = JSON.parse(jsonStringify(queryHash));
		let stateQueryHash = [];
		filterQueryHash = filterQueryHash.filter(query => {
			if (PROJECT_FILTER_KEYS.includes(query.condition)) {
				query.value = query.value.map(value => value.id).toString();
			}
			if (query.condition in FILTER_UNIQUE_KEY) {
				query.condition = FILTER_UNIQUE_KEY[query.condition];
			}
			if (query.condition === 'state') {
				this.buildStateQuery(query, stateQueryHash, type);
			}
			if (query.condition === 'planned') {
				query = this.handlePlannedQuery(query, type);
			}
			if ((query.condition !== 'work_type' && query.condition !== 'state')) {
				if (!(query.condition === 'planned' && query.value.length !== 1)) {
					return query;
				}
			}
		});

		if (userId) {
			filterQueryHash.push({
				operator: FILTER_OPERATORS.IS_IN,
				condition: WorkloadAssignment.getOwnerMapping()[type],
				value: userId
			});
		}
		filterQueryHash = [...filterQueryHash, ...stateQueryHash];
		return filterQueryHash;
	}

	/**
	 * method to normalize the key for object
	 * @param {string} key - key to be normalize
	 * @param {string} mappingKeys - mapping keys for the
	 * @returns { string }
	*/
	normalizeKey(key, mappingKeys) {
		return underscore(mappingKeys[key] || key);
	}

	/**
	 * method to resolve the respose as array proxy
	 * @param {object} response - api response
	 * @param {*} dataKey - key where the list data
	 * @returns { ArrayProxy }
	*/
	_resolveResponseWithArrayProxy(response, dataKey) {
		let meta = {};
		if (isEmpty(response?.meta)) {
			Object.keys(response).forEach((key) => {
				if (key !== dataKey) {
					meta[key] = response[key]
				}
			});
		} else {
			meta = response.meta;
		}
		return ArrayProxy.create({
			content: A(response[dataKey]),
			meta
		});
	}

	/**
	 * update the list of active entities
	 * @param {[]} entities - list of entities
	 * @returns {}
	*/
	updateAppliedEntities(entities) {
		entities.forEach(entity => this.entityTracker[entity] = {
			offset: 0,
			hasNext: true
		})
	}

	/**
	 * update the current bucket data
	 * @param {[]} resolvedEntityList - list of resolved entity data
	 * @returns {}
	*/
	updateBucket(resolvedEntityList, doCleanUp = true) {
		let unfilteredEntities = A([]);
		resolvedEntityList.forEach(entity => {
			let currentEntity = Object.keys(entity).find(key => key !== 'meta');
			let type = currentEntity === 'issues' ? ENTITY_TYPE.PROJECT_TASK : singularize(currentEntity);
			entity[currentEntity].forEach(item => item.type = type);
			this.entityTracker[type] = {
				hasNext: entity.meta?.['has_next'],
				offset: entity.meta?.['offset']
			}
			unfilteredEntities.push(...entity[currentEntity]);
		})
		this.cleanEntityData(unfilteredEntities, doCleanUp);
	}

	/**
	 * update the current bucket data
	 * @param {[]} unfilteredEntities - list of unfilteredEntities entity data
	 * @returns {}
	*/
	cleanEntityData(unfilteredEntities, doCleanUp) {
		let filteredEntities = unfilteredEntities;
		if (doCleanUp) {
			filteredEntities = unfilteredEntities.filter(entity => {
				if ('start_date' in entity) {
					entity.actualPlanStart = entity['start_date'];
					entity.actualPlanEnd = entity['due_by'];
					entity = this.handleSingleDates('start_date', 'due_by', entity);
					entity['planned_start_date'] = entity['start_date'];
					entity['planned_end_date'] = entity['due_by'];
				}
				else if (entity['planned_start_date'] || entity['planned_end_date']) {
					entity.actualPlanStart = entity['planned_start_date'];
					entity.actualPlanEnd = entity['planned_end_date'];
					entity = this.handleSingleDates('planned_start_date', 'planned_end_date', entity);
				}
				return entity
			});
		}
		this.sortAndAddToBucket(filteredEntities);
	}

	/**
	 * sorts entity data based on start date
	 * @param {[]} entities - list of entities
	 * @returns {}
	*/
	sortAndAddToBucket(entities) {
		this.entityBucket.push(...entities);
		this.entityBucket = this.entityBucket.sort((entityA, entityB) => moment(entityA.planned_start_date) - moment(entityB.planned_start_date));
	}

	/**
	 * handles entities with single dates while filtering
	 * @param {string} plannedStartDate - key for planned start date
	 * @param {string} plannedEndDate - key for planned end date
	 * @param {object} entity - entity details
	 * @returns {object} entity - updated entity data
	*/
	handleSingleDates(plannedStartDate, plannedEndDate, entity) {
		!entity[plannedStartDate] && (entity[plannedStartDate] = entity[plannedEndDate]);
		!entity[plannedEndDate] && (entity[plannedEndDate] = entity[plannedStartDate]);
		return entity;
	}

	/**
	 * make parallel calls to load data
	 * @param {string} currentUser - current user to whom entity data should be fetched
	 * @param {string} startDate - start date of the entity
	 * @param {string} endDate - end date of the entity
	 * @returns {[Promise]} concurrentEntities - Promises of entities
	*/
	loadConcurrentEntities(options, infinityModelOptions) {
		let concurrentEntities = A([]);
		/* eslint-disable no-unused-vars */
		for (let entity in this.entityTracker) {
			let queryParams = serializeQueryParams(options);
			if (this.entityTracker[entity]['hasNext']) {
				let params = infinityModelOptions ? this.fetchQueryParams(entity, infinityModelOptions) : null;
				// request 30 entity data per page
				let entityGanttUrl = `workload/${GANTT_API_URLS[entity]}?${queryParams}&offset=${this.entityTracker[entity].offset}&per_page=30`;
				if (params) {
					entityGanttUrl += `&${params}`;
				}
				concurrentEntities.push(this.fetch.request(entityGanttUrl, {
					method: 'GET'
				}));
			}
		}
		return concurrentEntities;
	}

	/**
	 * Clears entity bucket when a section is closed or navigated to different view
	 * @param {}
	 * @returns {}
	*/
	clearEntityPaginatedLoadTracker = () => {
		this.entityBucket.clear?.();
	}

	/**
	 * Clears entity bucket when a section is closed or navigated to different view
	 * @param {}
	 * @returns {}
	*/
	clearEntityTracker = () => {
		this.entityTracker = {};
	}

	/**
	 * Reverses and slices the array in order to maintain recent selected choices order
	 * @param {[]} selectedOptions
	 * @return {[]} reverse of selected options
	*/
	reverseChoices(selectedOptions) {
		return [...selectedOptions].reverse().slice(0, 30);
	}

	/**
	 * Store in localStore for a specific user
	 * @param {[]} existingCache -> Existing data in the localStore
	 * @param {[]} currentView -> Selected view in the filter
	 * @param {[]} choices -> Choice list
	 * @return {}
	*/
	storeToLocalStore(existingCache, currentView, choices) {
		let cacheData;
		if (existingCache && this.currentUser.userId in existingCache) {
			existingCache[this.currentUser.userId][currentView] = choices;
			cacheData = existingCache;
		}
		else {
			existingCache[currentView] = choices;
			cacheData = { [this.currentUser.userId]: existingCache };
		}
		this.workloadLocalStorage.set(`recentFilters`, cacheData);
	}

	/**
	 * Holds the items for the subsequent calls, if an item has no next page this will be removed from this list
	 * @param {[]} list
	*/
	updateSliderItemsList(list) {
		this.sliderItemsList = A([...list]);
	}

	/**
	 * Filters out the entities if they do not have the next page
	 * @param {Object} meta => Holds the information for next page availability
	 * @param {String} entityName => problem | change | release | it_task | project_task | ticket
	*/
	updateSliderItemsListTracker(meta, entityName) {
		if (('has_next' in meta && meta.has_next === false) || ('page' in meta && (+meta.page === meta.total_pages || +meta.page > meta.total_pages))) {
			this.sliderItemsList = A(this.sliderItemsList.filter(item => item !== entityName));
		}
	}

	/**
	 * Clears the sliderItemsBucket, this bucket holds the data in sorted order, this has to be cleared when new filters are applied, or new sorting is applied and when the slider is being closed or opened
	*/
	clearSliderItems() {
		this.sliderItemsBucket.clear();
	}

	/**
	 * Clears the sliderItemsList, this sliderItemsList holds the entites that are available for next page call, this has to be cleared when new filters are applied, or new sorting is applied and when the slider is being closed or opened
	*/
	clearSliderList() {
		this.sliderItemsList.clear();
	}

	/**
	 * Clears the paginated data stored in sliderTotalData and also clears fetchedPagesList which tracks the list of fetched Pages.
	*/
	clearSliderPaginatedData() {
		this.sliderTotalData.clear();
		this.fetchedPagesList.clear();
	}

	/**
	 * Removes query hash contains workspaceId with value global workspaceId
	 * @param {object} infinityModelOptions - ember-infinity modelOption
	 * @returns updatedInfinityModel
	*/
	removeWorkspaceQueryOnTasks(infinityModelOptions) {
		return infinityModelOptions.queryHash.filter(query => !(query.condition === 'workspace_id' && query.value === GLOBAL_WORKSPACE_DISPLAY_ID.toString()));
	}

	updateSelectedEntityTypes(list) {
		this.selectedEntityTypes = A([...list]);
	}

	/**
	 * check if selected view is available hours releated view
	 * @param {string} currentView current selected view
	 * @returns boolean
	 */
	isAvailableHoursViewSelected(currentView) {
		return ['available_hours', 'available_hours_percent'].includes(currentView);
	}
}
