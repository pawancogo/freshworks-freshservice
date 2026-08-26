import Service from '@ember/service';
import svgJar from 'freshservice/helpers/svg-jar';
import hashCode from 'freshservice/utils/hash-code';
import FieldUtils from 'freshservice/utils/field-utils';
import htmlEscape from 'freshservice/utils/html-escape';

import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { camelize } from '@ember/string';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';
import { getCustomDateFields } from 'freshservice/utils/module-view';
import { deepCloneNestedObject, isObjectEmpty, conditionalLogger, jsonStringify } from 'freshservice/utils/common';
import { ENTITY_TYPE, ENTITY_TYPE_ICON } from 'freshservice/constants/workload';
import { serializeQueryParams } from 'ember-fetch/utils/serialize-query-params';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { createMulitdayEvents, isEventDurationMoreThan24hr } from 'freshservice/utils/full-calendar'
import { transformToWorkloadAssignment, resolveResponseWithArrayProxy } from 'freshservice/utils/workload'
import { API_TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import { DUE_DATE_MODULES, ITIL_CHANGE_FILTERS, MAX_LIMIT, ENTITY_AGENT_RELATIONSHIP_MAPPING, ENTITY_RECORD_AGENT_MAPPING, ENTITIES_IGNORE_RESPONSE_MAPPING, TIME_GRID_WEEK, ME_USER_ID, UNASSIGNED_USER_ID, DEFAULT_CHANGE_VIEW_QUERY_HASH } from 'freshservice/constants/work-calender';
import { moduleListPageFeatures } from 'freshservice/utils/module-view';

const ADDITIONAL_USER_IDS = [ME_USER_ID, UNASSIGNED_USER_ID];

const WORK_CALENDAR_API_PATH = {
	ticket: 'workload/tickets',
	problem: 'workload/problems',
	change: 'workload/changes',
	release: 'workload/releases',
	task: 'workload/tasks',
	project_task: 'workload/project-tasks'
}

const QuickInfoFieldMap = {
	problem: ['planned_start_date', 'planned_end_date', 'due_by', 'priority', 'status'],
	change: ['planned_start_date', 'planned_end_date', 'priority', 'status'],
	release: ['planned_start_date', 'planned_end_date', 'priority', 'status'],
	ticket: ['planned_start_date', 'planned_end_date', 'due_by', 'priority', 'status'],
	task: ['planned_start_date', 'planned_end_date', 'due_by', 'status'],
	project_task: ['planned_start_date', 'planned_end_date', 'priority', 'status'],
	cab_meeting: ['planned_start_date', 'planned_end_date'],
	maintenance_window: ['planned_start_date', 'planned_end_date'],
	blackout_window: ['planned_start_date', 'planned_end_date']
}

const ENTITY_TYPE_HAS_FORM = {
	ticket: true,
	problem: true,
	change: true,
	release: true,
	task: false,
	project_task: false
}
const DEFAULT_AVATAR_URL = '/a/assets/images/profile_blank.gif';
const COLOR_COUNT = 5;
const PROPERTY_DATE_FORMAT = 'MMMM DD, hh:mma';
const DEFAULT_DURATION_FOR_EVENT = 30; // in minute

const TICKET_MAPPING_KEYS = {
	title: 'subject'
}

const IT_TASK_MAPPING_KEYS = {
	dueBy: 'due_date'
}

const GENERIC_ERROR = 'fs.errors.something_went_wrong';

const PROJECT_TASK_MAPPING_KEYS = {
	humanDisplayId: 'key',
	plannedStartDate: 'startDate',
	plannedEndDate: 'endDate'
}

// change calendar maintenance_window response is not serialzed as maintenance-window ember model, so use this skip to load the store lookup while rendering the quick info
const SKIP_STORE_LOOKUP = ['maintenance_window']

export default class WorkCalendarService extends Service {
	@service intl;
	@service fetch;
	@service store;
	@service moment;
	@service router;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service('workload') workloadService;
	@service('module-fields') moduleFieldsService;
	@service('tasks') tasksService;

	changeQueryParams = [];
	changeAdvancedQueryParams = {};
	plotType = 'planned_end_date';
	limitCount = 0;

	@tracked changeModuleRelatedEntitiesSchema = {};
	@tracked _isSearchServiceDown = false;

	set isSearchServiceDown(value) {
		this._isSearchServiceDown = value;
	}

	get changeListPageFeatures() {	
		return moduleListPageFeatures('change', this.currentAccount);	
	}

	get isSearchServiceDown() {
		return this._isSearchServiceDown;
	}

	set changeModuleRelatedEntity({ entity, value }) {
		this.changeModuleRelatedEntitiesSchema = {
			...this.changeModuleRelatedEntitiesSchema,
			[entity]: value,
		};
	}

	/**
	 * Method to fetch the calendar assignemnts
	 * @param {String} modelName ticket | task | problem | change | release | project-task
	 * @param {Object} params query params for the request
	 * @returns { ArrayProxy } response return as array
	 */

	get isMultiWorkspaceMode() {
		return this.currentAccount.isMultiWorkspaceMode;
	}

	get workspaceId(){
		if(!isObjectEmpty(this.changeAdvancedQueryParams)) {
			const workspaceValueFromAdvQuery = this.changeAdvancedQueryParams?.all?.find(obj => obj.condition === 'workspace_id')?.value;
			return workspaceValueFromAdvQuery ? +workspaceValueFromAdvQuery : GLOBAL_WORKSPACE_DISPLAY_ID;
		}
		return +this.changeQueryParams?.find(obj => obj['condition'] === 'workspace_id')?.value || GLOBAL_WORKSPACE_DISPLAY_ID;
	}

	async fetchAssignments(modelName, params, page) {
		let url = `${WORK_CALENDAR_API_PATH[modelName]}`;
		let response = {};

		if (modelName === 'change') {
			this.processUserIds(params, modelName);
			response = await this.handleChangeModelRequests(url, params, page);
		} else {
			response = await this.handleOtherModelRequests(url, params);
		}

		let moduleName = pluralize(this.getEntityName(modelName));
		this.handleResponseMapping(modelName, response, this.getEntityName(modelName));
		const isChangeNewAPI = (modelName === 'change' && !this._isSearchServiceDown);
		if(!isChangeNewAPI) {
			this.store.pushPayload(this.getEntityName(modelName), response);
		}
		let resolvedNames = moduleName;
		response[resolvedNames] = transformToWorkloadAssignment(response[resolvedNames], modelName, this._deserilizedMappingKeys(modelName), isChangeNewAPI);
		return resolveResponseWithArrayProxy(response, resolvedNames);
	}

	processUserIds(params, modelName) {
		let userIds = params.user_ids ? A(params.user_ids.toString().split(',')) : A([]);
		if (userIds.includes('0') && modelName === 'change') {
			userIds = userIds.without('0');
			userIds.push(this.currentUser.userId);
			params.user_ids = userIds.toString();
		}
	}

	async handleChangeModelRequests(url, params, page) {
		let response = {};
		response = await this.fetchChangeDataWithAdvancedFilters(url, params, page);
		return response;
	}

	async fetchChangeDataWithAdvancedFilters(url, params, page) {
		const selectedChangeRelatedEntities = this.getSelectedChangeRelatedEntities();
		const isItilChangesSelected = this.changeModuleRelatedEntitiesSchema['itil_changes'];

		if (!selectedChangeRelatedEntities.length && !isItilChangesSelected) {
			return { changes: [], meta: {has_next: false, offset: -1} };
		}

		//Make the call for related entities only one time
		let response = (page === 1 && selectedChangeRelatedEntities.length) 
			? await this.fetchChangeRelatedEntities(url, params, selectedChangeRelatedEntities) 
			: {};

		//With this feature we need to fetch changes from search service supported endpoint
		if (isItilChangesSelected) {
			let changeResponse;
			if(this._isSearchServiceDown) {//Case : Search service is already down and user is navigating to next page in the calendar
				changeResponse = await this.fetchFallbackChangeData(url, params);
			} else {
				changeResponse = await this.fetchChanges(params, page);
			}
			if(changeResponse.isSearchServiceDown) {//Case : We get search service is down error from fetchChanges API call
				changeResponse = await this.fetchFallbackChangeData(url, params);
			}

			response = { ...response, changes: changeResponse.changes, meta: changeResponse.meta };
		}

		return response;
	}

	//Get the list of selected related entities(cab_meeting, maintenance_window, blackout_window) from the filter pane apart from itil_changes checkbox(this has separate API call)
	getSelectedChangeRelatedEntities() {
		return Object.entries(this.changeModuleRelatedEntitiesSchema)
				.filter(([key, value]) => value && key !== 'itil_changes')
				.map(([key]) => key);
	}

	async fetchChangeRelatedEntities(url, params, selectedChangeRelatedEntities) {
		let tempUrl = `${url}?${serializeQueryParams(params)}&filter=${selectedChangeRelatedEntities.join(',')}`;//Hit the existing API for related entities
		if (!this.getChangeQueryValue('agent_id')) {
				tempUrl += `&user_ids=${this.currentUser.userId}`;
		}
		return await this.fetch.request(tempUrl, { method: 'GET' });
	}

	async fetchChanges(params, page) {
		let queryParams = this.prepareQueryParamsForSearchAPI(params, page);
		let response = {};

		await this.store.query('change', {...queryParams})
				.then((resp) => {
					response.meta = resp.meta;
					response.changes = resp.toArray();
				}).catch((e) => {
					console.log('error while retrieving change records', e);
					let error = e?.errors?.[0];

					if (error?.field === 'search_service' ) {
						this.isSearchServiceDown = true;
						response.isSearchServiceDown = true;
					} else {
						this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
					}
				});
		return response;
	}

	prepareQueryParamsForSearchAPI(params, page) {
		let queryParams = { ...params, page };

		//compute the date period selected in the work-calendar and convert them into planned_start_date and planned_end_date conditions to be sent in the query hash
		const periodDates = queryParams.period.split(',');
		const plannedStartDateCondition = { condition: 'planned_start_date', operator:'is_before', value:periodDates[1], type: 'default'};
		const plannedEndDateCondition = { condition: 'planned_end_date', operator:'is_after', value:periodDates[0], type: 'default'};

		if (!isObjectEmpty(this.changeAdvancedQueryParams)) {
			queryParams = this.processAdvancedQueryParams(queryParams, plannedStartDateCondition, plannedEndDateCondition);
		} else {
			queryParams = this.processBasicQueryParams(queryParams, plannedStartDateCondition, plannedEndDateCondition);
		}

		if (this.isMultiWorkspaceMode) {
			queryParams.workspace_id = this.workspaceId;
		}

		queryParams.include = 'agent'

		return this.cleanUpQueryParamsForSearchAPI(queryParams);
	}

	processAdvancedQueryParams(queryParams, plannedStartDateCondition, plannedEndDateCondition) {
		//When advanced filter is applied, process the adv filter and send null in query_hash param
		let advancedQueryParamsTemp = deepCloneNestedObject(this.changeAdvancedQueryParams);
		advancedQueryParamsTemp['all'].push(plannedStartDateCondition, plannedEndDateCondition);
		queryParams['advanced_query_hash'] = FieldUtils.processAdvancedQueryHashForAPI(jsonStringify(advancedQueryParamsTemp), this.moment, getCustomDateFields(this.moduleFieldsService['changeFormFieldNames']), false, 'change');
		queryParams['query_hash'] = null;
		return queryParams;
	}

	processBasicQueryParams(queryParams, plannedStartDateCondition, plannedEndDateCondition) {
		//When basic filter is applied, process the basic filter and send null in advanced_query_hash param
		let queryHashTemp = this.changeQueryParams.length > 0 ? [...this.changeQueryParams] : [];
		queryHashTemp.push(plannedStartDateCondition, plannedEndDateCondition);
		queryParams['query_hash'] = FieldUtils.processQueryHashForAPI(jsonStringify(queryHashTemp), this.moment, getCustomDateFields(this.moduleFieldsService['changeFormFieldNames']), false, 'change');
		queryParams['advanced_query_hash'] = null;
		return queryParams;
	}

	cleanUpQueryParamsForSearchAPI(queryParams) {
		//Remove unnecessary params for search supported API
		const paramsToDelete = ['period', 'scope', 'user_ids', 'offset', 'group_ids'];
		paramsToDelete.forEach(param => delete queryParams[param]);
		return queryParams;
	}

	/*
		Fallback case when search service is down. 
		Hit the existing API for changes also in case of search service downtime
	*/
	async fetchFallbackChangeData(url, params) {
		delete params.scope; //we will show new_and_my_open changes hence scope param are not needed
		params.user_ids = DEFAULT_CHANGE_VIEW_QUERY_HASH.find((item) => item.condition === 'owner_id').value.toString() || this.currentUser.userId;

		let tempUrl = `${url}?${serializeQueryParams(params)}`;
		tempUrl += `&data_hash=${jsonStringify(this._transformChangeParams(DEFAULT_CHANGE_VIEW_QUERY_HASH))}`;
		tempUrl += '&filter=itil_changes';

		let response = await this.fetch.request(tempUrl, { method: 'GET' });
		return { changes: response.changes, meta: response.meta };
	}

	async handleOtherModelRequests(url, params) {
		url += `?${serializeQueryParams(params)}`;
		return await this.fetch.request(url, { method: 'GET' });
	}

	/**
	 * Removes the fs_owner and adds the user association
	 * @param {String} entityName - Contains the entity name [ticket, change, project_task,...]
	 * @param {*} response  - Gantt API paginated response
	*/
	handleResponseMapping(entityName, response, modelName) {
		let userKey = entityName in ENTITY_AGENT_RELATIONSHIP_MAPPING ? ENTITY_AGENT_RELATIONSHIP_MAPPING[entityName]['userKey'] : 'agents';
		response[userKey] = [];
		let responseKey = entityName in ENTITY_AGENT_RELATIONSHIP_MAPPING ? ENTITY_AGENT_RELATIONSHIP_MAPPING[entityName]['responseKey'] : 'agent';
		if (!ENTITIES_IGNORE_RESPONSE_MAPPING.includes(entityName)) {
			response[pluralize(modelName)] && response[pluralize(modelName)].forEach(entity => {
				entity[responseKey] && response[userKey].push(entity[responseKey]);
				delete entity[responseKey];
			});
		}
	}

	getChangeQueryValue(fieldName) {
		if(!isObjectEmpty(this.changeAdvancedQueryParams)) {
			return this.changeAdvancedQueryParams?.all?.find(field => field.condition === fieldName);
		}
		return this.changeQueryParams.find(field => field.condition === fieldName);
	}

	setLimitCount(count) {
		this.limitCount = count;
	}

	dueDateModulesWithDisabled() {
		return DUE_DATE_MODULES.filter(item => item !== ENTITY_TYPE.PROJECT_TASK);
	}

	getChangeFilters(FILTERS) {
		let filter = [];
		this.changeQueryParams.forEach(query => {
			if (FILTERS.includes(query.condition) && query.value) {
				filter.push(query.condition);
			}
		})
		return filter.toString();
	}

	/**
	 * Render tooltip content for the fullcalendar
	 * @param {Tootip} tooltip instance of tooltip
	 * @param {*} calendarEvent each event of the calendar, where the tooltip show
	 */
	async renderTooltipContent(tooltip, calendarEvent) {
		let { extendedProps: { entityName, id } } = calendarEvent;
		tooltip.updateTitleContent(this.quickInfoTemplate(calendarEvent, this.quickInfoLoaderTemplate));
		await this.loadEntityForm(entityName);
		let entityRecord = null;
		if (!SKIP_STORE_LOOKUP.includes(entityName)) {
			entityRecord = this.store.peekRecord(this.getEntityName(entityName), id);
		}
		if(entityName === ENTITY_TYPE.IT_TASK) {
			await this.tasksService.loadTaskFormFields(entityRecord.taskableType)
		}
		let user = entityRecord && await entityRecord.get(ENTITY_RECORD_AGENT_MAPPING[entityName])
		entityRecord = entityRecord ? entityRecord : calendarEvent.extendedProps;
		let propertiesTemplates = this.resolvePropertiesTemplate(entityName, entityRecord);
		if (user) {
			propertiesTemplates.push(this._getPropertyTemplate(this.intl.t('fs.modules.Agent'), user.name));
		}
		// remove empty/null property template
		propertiesTemplates = propertiesTemplates.filter((property) => property);
		// Convert programmatically created DOM elements to strings for insertion
		const propertiesTooltipHTML = propertiesTemplates.map((property) =>
			property instanceof HTMLElement ? property.outerHTML : property
		).join('');

		tooltip.updateTitleContent(this.quickInfoTemplate(calendarEvent, () => {
			return {
				body: `
					${this._getAvatarTemplate(user)}
					<div class="calendar-tooltip-properties">
						${propertiesTooltipHTML}
					</div>`,
				footer: this.getFooterTemplate(calendarEvent)
			}
		}));
	}

	getFooterTemplate(calendarEvent) {
		if (ITIL_CHANGE_FILTERS.includes(calendarEvent.extendedProps.entityName)) {
			return `<a rel='noopener noreferrer' target="_blank" href='/itil/${pluralize(calendarEvent.extendedProps.entityName)}/${calendarEvent.id}'  class="btn-link btn-bold" data-quick-info-view-action = "${calendarEvent.id}"> ${this.intl.t('fs.assets.relationship_map.node_actions.view_details')}</a>`;
		}
		return `<a type="button" class="btn-link btn-bold" data-quick-info-view-action = "${calendarEvent.id}"> ${this.intl.t('fs.assets.relationship_map.node_actions.view_details')}</a>`
	}

	/**
	 * Get the ember data store entity name
	 * @param {String} modelName entity model name.
	 * @returns { String } ember data model name
	 */
	getEntityName(modelName) {
		return modelName === ENTITY_TYPE.PROJECT_TASK ? 'issue' : modelName;
	}

	/**
	 * Get quick info template for the QuickInfoFieldMap of each entity type
	 * @param {String} entityName  entity name
	 * @param {Record} entityRecord  ember data record
	 * @returns { Array } array of HTML template string for all the field property
	 */
	resolvePropertiesTemplate(entityName, entityRecord) {
		let quickInfoFieldsList = A(QuickInfoFieldMap[entityName]);

		quickInfoFieldsList = !this.workloadService.isWorkloadEnabled && this.dueDateModulesWithDisabled().includes(entityName) ? quickInfoFieldsList.without('planned_end_date') : quickInfoFieldsList;
		quickInfoFieldsList = this.handleQuickInfoFieldsWithoutWLM(quickInfoFieldsList, entityName);
		return quickInfoFieldsList.map((fieldName) => {
			return this.resolvedFormFieldValue(fieldName, entityName, entityRecord);
		})
	}


	/**
	 * Removes Planning fields from entities if wlm is turned off 
	 * @param {[]} quickInfoFieldsList - Array of fields list
	 * @param {string} entityName - module name
	*/
	handleQuickInfoFieldsWithoutWLM(quickInfoFieldsList, entityName) {
		if (!this.workloadService.isWorkloadEnabled && entityName === ENTITY_TYPE.IT_TASK) {
			quickInfoFieldsList = quickInfoFieldsList.without('planned_start_date');
		}
		return quickInfoFieldsList;
	}

	/**
	 * Resolve and get template for each field type
	 * @param {String} fieldName  form field name
	 * @param {String} entityName  entity type name
	 * @param {Model} entityRecord  ember data record of entity type
	 * @returns { String } HTML template string for field property
	 */
	resolvedFormFieldValue(fieldName, entityName, entityRecord) {
		switch (fieldName) {
			case 'due_by':
			case 'due_date':
			case 'planned_end_date':
			case 'planned_start_date':
				return this.getDatesTemplate(fieldName, entityName, entityRecord);
			case 'priority':
				return this.getPriorityTemplate(entityName, entityRecord);
			case 'status':
				return this.getStatusTemplate(entityName, entityRecord);
		}
	}

	/**
	 * Identifies the valid group/agent ids when navigated from other tabs.
	 * @param {Object} groupService - Agent group service.
	 * @param {String} idsList - Ids string from the previous selection.
	 * @param {*} type -[agent/group] Type can be anyone from the list.
	 * @return {String} valids ids joined by (,).
	 */
	getValidAgentGroupsFromParams(groupService, idsList, type) {
		let validIds = [];
		idsList = idsList ? idsList.split(',') : [];
		groupService[type].length && idsList.forEach(id => {
			if (groupService[type].findBy('id', id) || ADDITIONAL_USER_IDS.includes(id)) {
				validIds.push(id);
			}
		});
		validIds = validIds.join();
		if (type === 'agents' && !validIds) {
			validIds = this.currentUser.userId.toString();
		}
		return validIds;
	}

	/**
	 * Transformed the array of data to fullcalendar object, extra properties added in extendPros
	 * @param {Array} datas  list of data to be transformed
	 * @returns { Array<Object> }  transformed data for the fullcalendar
	 */
	transformToFullCalendarObject(datas, isMonthView) {
		return datas.flatMap((data) => {
			let { id, title, plannedStartDate, plannedEndDate, dueBy } = data;
			if (data.entityName === ENTITY_TYPE.PROJECT_TASK) {
				plannedEndDate = dueBy;
			}
			let endDate = this.plotType === 'due_by' ? dueBy : plannedEndDate;
			let { start, end } = this.getEventStartAndEndDate(plannedStartDate, endDate);

			if ((!this.workloadService.isWorkloadEnabled && this.dueDateModulesWithDisabled().includes(data.type)) || this.plotType === 'due_by') {
				let updatedEventData = this.getEventStartAndEndDate(dueBy, dueBy);
				start = updatedEventData.start;
				end = updatedEventData.end;
			}
			let eventHash = { id, title, extendedProps: data };
			if (!isMonthView && isEventDurationMoreThan24hr(start, end)) {
				return createMulitdayEvents(start, end).map((multidayEventData) => {
					return { ...eventHash, ...multidayEventData }
				});
			} else {
				return { ...eventHash, start: start && start.toISOString(), end: end && end.toISOString(), allDay: false };
			}
		});
	}

	/**
	 * get event start and end to plot inside the calendar,
	 * if startDate (plannedStartDate) is defined and endDate (plannedEndDate or dueBy) is null, endDate is start date + 30 min
	 * if startDate is null, startDate is endDate(plannedEndDate or dueBy), and endDate is endDate(plannedEndDate or dueBy) + 30 min
	 * else null
	 * @param {String} startDate planned start date of the assignment
	 * @param {String} endDate  either planned end date or due by
	 * @returns { Object } start and end date
	 */
	getEventStartAndEndDate(startDate, endDate) {
		let eventDate = {};
		if (startDate) {
			eventDate.start = this.moment.moment(startDate);
			eventDate.end = endDate ? this.moment.moment(endDate) : this.moment.moment(startDate).add(DEFAULT_DURATION_FOR_EVENT, 'minutes');
		} else if (endDate) {
			eventDate.start = this.moment.moment(endDate);
			eventDate.end = this.moment.moment(endDate).add(DEFAULT_DURATION_FOR_EVENT, 'minutes');
		} else {
			eventDate.start = null;
			eventDate.end = null;
		}
		return eventDate;
	}

	getFieldsFromModule(fieldName, entityName) {
		return this.moduleFieldsService.getFormField(fieldName, entityName);
	}

	/**
	 * Get dates template for the quick info
	 * @param {String} fieldName field name of the entity type
	 * @param {String} entityName entity type of name
	 * @param {Model} entityRecord ember data record
	 * @returns {String}  html template string for the dates
	 */
	getDatesTemplate(fieldName, entityName, entityRecord) {
		let rawValue = entityRecord[camelize(fieldName)];
		let field = null;
		let templateValue;
		if (!rawValue) {
			templateValue = '--';
		}
		else {
			templateValue = this.moment.moment(rawValue).format(PROPERTY_DATE_FORMAT);
		}
		switch (entityName) {
			case ENTITY_TYPE.CHANGE:
			case ENTITY_TYPE.PROBLEM:
			case ENTITY_TYPE.RELEASE:
				field = this.getFieldsFromModule(fieldName, entityName);
				return field && this._getPropertyTemplate(field.label, templateValue);
			case 'maintenance_window':
			case 'blackout_window':
			case 'cab_meeting':
				return this._getPropertyTemplate(this.intl.t(`fs.common.${fieldName}`), templateValue);
			case ENTITY_TYPE.TICKET:
				field = this.getFieldsFromModule(fieldName, entityName);
				if (field && field.name === 'due_by') {
					// due_by field is maintained in local fields, as DEFAULT_FIELDS in frontend/app/constants/module-view.js
					let dueByLabel = field.label === 'fs.common.due_by' ? this.intl.t(field.label) : field.label;
					return this._getPropertyTemplate(dueByLabel, templateValue)
				}
				return field && this._getPropertyTemplate(field.label, templateValue);
			case ENTITY_TYPE.IT_TASK:
			case ENTITY_TYPE.PROJECT_TASK:
				return this._getPropertyTemplate(this.intl.t(`fs.common.${fieldName}`), templateValue);
		}
	}

	/**
	 * Get status template for the quick info
	 * @param {String} entityName entity type of name
	 * @param {Model} entityRecord ember data record
	 * @returns {String} html template string for the status
	 */
	getStatusTemplate(entityName, entityRecord) {
		let attrValue = entityRecord[camelize('status')];
		let field = null;
		let deletedChoiceOption, taskableType;

		if (!attrValue) {
			return null;
		}
		switch (entityName) {
			case ENTITY_TYPE.CHANGE:
			case ENTITY_TYPE.PROBLEM:
			case ENTITY_TYPE.RELEASE:
			case ENTITY_TYPE.TICKET:
				field = this.moduleFieldsService.getFormField('status', entityName);
				if (field) {
					let choices = A(field.choices);
					choices.sortBy('id');
					// status choice delete but entity record still has deleted choice
					return this._getPropertyTemplate(field.label, (choices.findBy('id', attrValue) || choices.firstObject).value);
				} else {
					return null;
				}
			case ENTITY_TYPE.IT_TASK:
				taskableType = API_TASK_TYPE_MAPPING[entityRecord.taskableType];
				if(taskableType) {
					let statusChoices = this.store.peekAll(`${taskableType}-task-field`).findBy('name', 'status').choices;
					deletedChoiceOption = statusChoices.find(status => status.id == entityRecord.status)?.choice_options?.deleted === 'true';
				}
				return this._getPropertyTemplate(this.intl.t('fs.common.status'), entityRecord.statusName, deletedChoiceOption);
			case ENTITY_TYPE.PROJECT_TASK:
				return this._getPropertyTemplate(this.intl.t('fs.common.status'), attrValue.get('label'));
		}
	}

	/**
	 * Get priority template for the quick info
	 * @param {String} entityName entity type of name
	 * @param {Model} entityRecord ember data record
	 * @returns {String} html template for the priority
	 */
	getPriorityTemplate(entityName, entityRecord) {
		let attrValue = entityRecord[camelize('priority')];
		let field = null;
		if (!attrValue) {
			return null;
		}
		switch (entityName) {
			case ENTITY_TYPE.CHANGE:
			case ENTITY_TYPE.PROBLEM:
			case ENTITY_TYPE.RELEASE:
			case ENTITY_TYPE.TICKET:
				field = this.moduleFieldsService.getFormField('priority', entityName);
				return field && `<p class="calendar-tooltip-property">
					<label class="calendar-tooltip-property-label">${field.label}:</label>
					<span class="calendar-tooltip-property-priority priority-${attrValue}"> </span>
					<span class="calendar-tooltip-property-value">${A(field.choices).findBy('id', attrValue).value}</span>
					</p>`;
			case ENTITY_TYPE.PROJECT_TASK:
				return attrValue && `<p class="calendar-tooltip-property">
					<label class="calendar-tooltip-property-label">${this.intl.t('freshrelease.priority')}:</label>
					<span class="calendar-tooltip-property-priority" style="background-color:${attrValue.get('color')}"> </span>
					<span class="calendar-tooltip-property-value">${attrValue.get('label')}</span>
					</p>`
		}
	}

	/**
	 * Html template wrapper for quick info
	 * @param {Object} calendarEvent: fullcalendar event
	 * @param {function} lazyTemplate: callback for body and footer lazy loaded template
	 * @returns { String } Html template render for quick info
	 */
	quickInfoTemplate(calendarEvent, lazyTemplate) {

		let template = lazyTemplate();
		let header = this.getQuickInfoHeader(calendarEvent);
		let partials = `<div class="calendar-tooltip-content-work calendar-tooltip-content-${calendarEvent.extendedProps.entityName}">
			<header class="calendar-tooltip-header">
				${header}
			</header>
			<div class="calendar-tooltip-body">
				${template.body}
			</div>
			<footer class="calendar-tooltip-footer">
				${template.footer}
			</footer>
		</div>`
		return partials;
	}


	getQuickInfoHeader(calendarEvent) {
		let icon = svgJar.compute([ENTITY_TYPE_ICON[calendarEvent.extendedProps.entityName]], { class: "ember-svg size-16" });
		if (ITIL_CHANGE_FILTERS.includes(calendarEvent.extendedProps.entityName)) {
			return `<div class="calendar-tooltip-header-title calendar-tooltip-header-title-change-module">${htmlEscape(calendarEvent.title)}</div>`
		}
		return `
			<div class="calendar-tooltip-header-icon">${icon}</div>
			<div class="calendar-tooltip-header-title">${calendarEvent.extendedProps.humanDisplayId} - ${htmlEscape(calendarEvent.title)} 
			</div>
		`
	}

	/**
	 * Get Loader template for the quick info
	 * @returns {String} HTML template for body and footer loader
	 */
	quickInfoLoaderTemplate() {
		return {
			body: `
				<div class="shimmer-loader flex">
					<div class="shimmer-img--medium shimmer-loader-item shimmer-loader-item--no-ml"></div>
					<div class="shimmer-80">
						<div class="shimmer-loader-item shimmer-loader-item--no-ml shimmer-loader-item--small"></div>
						<div class="shimmer-loader-item shimmer-loader-item--no-ml shimmer-loader-item--small"></div>
						<div class="shimmer-loader-item shimmer-loader-item--no-ml shimmer-loader-item--small"></div>
					</div>
				</div>
			`,
			footer: `<div class="shimmer-loader">
				<div class="shimmer-40 shimmer-loader-item shimmer-loader-item--no-margin"></div>
			</div>`
		}
	}

	handleChangeModules(events, response) {
		ITIL_CHANGE_FILTERS.forEach(changeModule => {
			if (changeModule in response) {
				events.push(...response[changeModule])
			}
		})
	}

	/**
	 * Get full calendar event template
	 * @param {Object} event full calendar event
	 * @returns { string } HTML template for the event render in the fullcalendar
	 */
	getEventTemplate(event) {
		if (ITIL_CHANGE_FILTERS.includes(event.extendedProps.entityName)) {
			return {
				html: `<div class="calendar-wrap-event-content" data-event-id="${event.id}">
								${htmlEscape(event.title)}</span>
							 </div>`
			}
		}
		let icon = svgJar.compute([ENTITY_TYPE_ICON[event.extendedProps.entityName]], { class: "ember-svg size-12" });
		return {
			html: `<div class="calendar-wrap-event-content" data-quick-info-view-action = "${event.id}" data-event-id="${event.id}">
							<span class="calendar-wrap-event-icon"> ${icon} </span> <span class="calendar-wrap-event-title"> <b>${event.extendedProps.humanDisplayId} -  </b> ${htmlEscape(event.title)}</span>
					</div>`
		}
	}

	/**
	 * deserilize mapping keys for each of the entity type
	 * @param {String} entityType entity type name
	 * @returns { Object } mapping keys for entity type to transform as WorkloadAssignement
	 */
	_deserilizedMappingKeys(entityType) {
		switch (entityType) {
			case ENTITY_TYPE.TICKET:
			case ENTITY_TYPE.CHANGE:
			case ENTITY_TYPE.PROBLEM:
			case ENTITY_TYPE.RELEASE:
				return TICKET_MAPPING_KEYS;
			case ENTITY_TYPE.PROJECT_TASK:
				return PROJECT_TASK_MAPPING_KEYS;
			case ENTITY_TYPE.IT_TASK:
				return IT_TASK_MAPPING_KEYS;
		}
	}


	_transformChangeParams(changeParams) {
		let updatedParams = JSON.parse(jsonStringify(changeParams));
		updatedParams = updatedParams.map(query => {
			if (query.condition === 'responder_id') {
				query.condition = 'owner_id';
				if (!query.value[0]) {
					query.value = [this.router.currentRoute.queryParams.user_id];
				}
			}
			return query;
		});
		updatedParams = JSON.parse(FieldUtils.processQueryHashForAPI(jsonStringify(updatedParams), this.moment, getCustomDateFields(this.moduleFieldsService[`changeFormFieldNames`])));
		return updatedParams;
	}

	_checkForClosedStatus() {//not modifying anything here since, scope is not needed for search platform, we will simply use status in query/advquery hash and it is set properly
		let hasClosedStatus = false;
		this.changeQueryParams.forEach(query => {
			if (query.condition === 'status' && query.value.includes('6')) {
				hasClosedStatus = true;
			}
		})
		return hasClosedStatus;
	}

	/**
	 * Get property template for each property of the entity type
	 * @param {String} label label for the property
	 * @param {String | number } value value for the property
	 * @param {Boolean} showDeletedLabel for the property to show deleted or not
	 * @returns { String } html template for the each property
	 */
	_getPropertyTemplate(label, value, showDeletedLabel) {
		const wrapperForTooltipProp = document.createElement('p');
		wrapperForTooltipProp.className = 'calendar-tooltip-property';

		// Create label element
		const labelElement = document.createElement('label');
		labelElement.className = 'calendar-tooltip-property-label';
		labelElement.textContent = `${label}:`;

		// Create value element
		const valueElement = document.createElement('span');
		valueElement.className = 'calendar-tooltip-property-value';

		valueElement.textContent = value; // Plain text

		// Handle deleted label
		if (showDeletedLabel) {
			const deletedElement = document.createElement('span');
			deletedElement.className = 'soft-deleted';
			deletedElement.textContent = `(${this.intl.t('fs.common.deleted')})`;
			valueElement.appendChild(deletedElement);
		}

		// Append label and value to htmlWrapper
		wrapperForTooltipProp.appendChild(labelElement);
		wrapperForTooltipProp.appendChild(valueElement);

		return wrapperForTooltipProp; // Return a safe DOM element
	}

	/**
	 * Get avatar image template for the user/agent
	 * @param {Model} user Ember data user record
	 * @returns { String} HTML template for avatar image
	 */
	_getAvatarTemplate(user) {
		let avatarTemplate = null
		if (user) {
			if (user.avatarUrl) {
				avatarTemplate = `<img src="${user.avatarUrl}" onerror="this.onerror=null;this.src='${DEFAULT_AVATAR_URL}';" class="avatar__icon__img"/>`
			} else {
				avatarTemplate = `<div class="avatar__initial avatar__initial--bg--${(hashCode(user.name) % COLOR_COUNT) + 1}">${user.name.charAt(0)}</div>`
			}
		}
		return avatarTemplate ? `<div class="calendar-tooltip-avatar avatar__icon--circle">${avatarTemplate}</div>` : ''
	}

	/**
	 * load the entity type form
	 * @param {string} entityName entity name
	 * @returns { Promise } ember concurrency performed task
	 * Todo revamp : https://freshworks.freshrelease.com/ws/FS/tasks/FS-128146
	 */
	async loadEntityForm(entityName) {
		if (!ENTITY_TYPE_HAS_FORM[entityName] || this.moduleFieldsService[`${entityName}FormFields`] || this.moduleFieldsService.fetchModuleFields.isRunning) {
			return true;
		}
		return this.moduleFieldsService.fetchModuleFields.perform(entityName, false, GLOBAL_WORKSPACE_DISPLAY_ID);
	}

	/**
	 * Task to schedule the fetch of calendar event of each type
	 * @param { Object } query params object
	 */
	@task(function* (params, viewType) {
		let calendarDatas = [];
		let limitExceeded = false;
		let { entityNames, eachEntityAssignmentCB } = params;

		delete params.entityNames;
		delete params.eachEntityAssignmentCB;

		/* eslint-disable no-unused-vars */
		for (const entityName of entityNames) {
			try {
				if (!this.moduleFieldsService.fetchModuleFields.isRunning) {
					yield this.loadEntityForm(entityName);
				}
				let assignments = yield eachEntityAssignmentCB(Object.assign({}, params, { entityName }), viewType);
				limitExceeded = assignments.limitExceeded;
				calendarDatas.push(...assignments.events);
				if (limitExceeded) {
					break;
				}
			} catch (e) {
				conditionalLogger.error(`Error while fetching calendar data for entity: ${entityName}`, e);
				return { calendarDatas, limitExceeded };
			}
		}
		return { calendarDatas, limitExceeded };
	}).restartable() fetchCalendarData;

	/**
	 * Schedule fetch, all the page for the entity type until the has_next false
	 * @param {Object} params query params
	 * @returns { Array } list of all assignment from all the pages.
	 */
	@action
	async scheduleEachEntityAssignement(params, viewType) {
		let entityName = params.entityName;
		delete params.entityName;

		if (this._checkForClosedStatus()) {
			delete params.scope;
		}

		let canLoadMore = true;
		// Per page is set to 50 because we have a hard limit for day(100), week(250) and month(500) views
		let defaultParams = {
			per_page: 50
		};
		if (this.plotType === 'due_by' || (!this.workloadService.isWorkloadEnabled && this.dueDateModulesWithDisabled().includes(entityName))) {
			defaultParams['due_by'] = true;
		}
		let events = [];
		let limitExceeded = false;
		try {
			let page = 0;
			do {
				page = ++page;
				params = Object.assign({}, defaultParams, params);
				let response = await this.fetchAssignments(entityName, params, page);
				canLoadMore = response.meta['has_next'];
				params.offset = response.meta['offset'];
				events.push(...response.toArray());
				this.handleChangeModules(events, response);
				this.limitCount += response.toArray().length;
				let currentViewType = viewType || TIME_GRID_WEEK;
				if (this.limitCount > MAX_LIMIT[currentViewType]) {
					canLoadMore = false;
					limitExceeded = true
				}
			} while (canLoadMore);
			return { events, limitExceeded };
		} catch (e) {
			conditionalLogger.error(`Error while fetching the assignment for entity: ${entityName}`, e);
			return { events, limitExceeded };
		}
	}

	@action
	setPlotType(type) {
		this.plotType = type;
	}

	@action
	updateChangeQueryParams(queryParams, isAdvancedQueryHash) {
		if (isAdvancedQueryHash) {
			this.changeAdvancedQueryParams = queryParams;
			this.changeQueryParams = [];
		}
		else {
			this.changeQueryParams = queryParams;
			this.changeAdvancedQueryParams = {};
		}
	}

	@action
	async fetchPMRequesters(searchTerm) {
		try {
			let results = await this.fetch.request(`search/autocomplete/pm-requesters?q=${searchTerm}`);
			results.requesters.forEach(requester => {
				requester.displayName = requester.name;
				requester.id = requester.id.toString();
				return requester;
			});
			return results;
		}
		catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			return { requesters: [] };
		}
	}
}
