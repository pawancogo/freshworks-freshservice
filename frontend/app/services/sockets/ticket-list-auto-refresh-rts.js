import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { sendEvent } from '@ember/object/events';
import { A, isArray } from '@ember/array';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';

//utils
import { deepCloneNestedObject, OBJECT_UTILS } from 'freshservice/utils/common';

// Constants
import {
	DEFAULT_FILTERS_WITHOUT_ALTERATION,
	DEFAULT_FILTERS } from 'freshservice/constants/ticket';

import {
	TICKET_NOTIFICATION_TYPES,
	FIELD_TYPES,
	AGENT_SCOPES,
	TICKET_CHANNELS,
	NO_FILTER_VIEWS,
	SECRET_GROUP_FEATURE,
	ALL_UNRESOLVED_STATUS,
	DEFAULT_DD_FIELDS,
	DEFAULT_NESTED_FIELDS,
	ASSOCIATION_TYPE_FIELDS,
	AGENT_FIELDS_IN_ASSOCIATION_SEC,
	GROUP_FIELDS_IN_ASSOCIATION_SEC,
	ASSOCIATION_CHECK_BOX_FIELDS,
	FIELDS_TO_MAP_TO_STRING
} from 'freshservice/constants/tickets/auto-refresh';
import { FILTER_DATE_OPTIONS, FILTER_IN_THE_NEXT_OPTIONS, OPERATOR_MAPPING } from 'freshservice/constants/tcpr/list/auto-refresh';

import { ADV_FILTER_DEFAULT_DATE_FIELDS_TO_KEY_MAP } from 'freshservice/constants/advanced-view-query-form';


/**
 * @class SocketsTicketAutoRefreshRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Tickets List Autorefresh
 */

export default class SocketsTicketAutoRefreshRtsService extends Service {

	/**
	 * Unique channel name for the tickets
	 */
	activeFilters;
	queryHash;
	isAdvancedFilterView;
	advancedQueryHash;
	matchedFilterCount;
	filterFailed = false;
	filterFailedInAllGroup = false;
	hasSortFilterEnhancements = false;
	maxGroups       = 10;
	maxWorkspaces   = 10;
	userWorkspaces  = [];

	@service moment;
	@service currentUser;
	@service currentAccount;
	@service('tickets') ticketsService;

	@tracked createdTickets = A([]);
	@tracked updatedTickets = A([]);
	@tracked ticketIds		= A([]);

	_socketActionsRts = null;

	get _rtsChannels() {
		let channels = [];
		let channelOption = {
			channelName: '',
			options: {
				opt: 0, // subscribe to main channel only
				messageHandler: this._autoRefreshMessageHandler.bind(this),
			}
		};

		if (this.currentAccount.isMultiWorkspaceMode) {
			this.userWorkspaces = this.currentUser.userData.privileged_workspaces['manage_tickets'] || [];
			if(this.userWorkspaces.length >= this.maxWorkspaces) {
				channelOption.channelName = TICKET_CHANNELS.globalWorkspaceScope;
				channels.push(channelOption);
			} else {
				this.userWorkspaces.map( workspaceId => {
					channels.push({
						channelName: `${TICKET_CHANNELS.workspaceScope}_${workspaceId}`,
						options: {
							opt: 0,
							messageHandler: this._autoRefreshMessageHandler.bind(this),
						}
					});
				});
			}
		} else if(this.currentUser.hasScope(AGENT_SCOPES.groupTickets) || this.currentUser.hasScope(AGENT_SCOPES.aclGroupTickets)){
			let groups = this.currentUser.groupsWithManageTicketPrivilege;
			if(groups.length >= this.maxGroups) {
				channelOption.channelName = TICKET_CHANNELS.globalGroupScope;
				channels.push(channelOption);
			} else {
				groups.map( groupId => {
					channels.push({
						channelName: `${TICKET_CHANNELS.groupScope}_${groupId}`,
						options: {
							opt: 0,
							messageHandler: this._autoRefreshMessageHandler.bind(this),
						}
					});
				});
			}
		} else if(this.currentUser.hasScope(AGENT_SCOPES.allTickets)) {
			channelOption.channelName = TICKET_CHANNELS.globalScope;
			channels.push(channelOption);
		} else if(this.currentUser.hasScope(AGENT_SCOPES.assignedTickets)){
			channelOption.channelName = `${TICKET_CHANNELS.restrictedScope}_${this.currentUser.userId}`;
			channels.push(channelOption);
		}

		return channels;
	}

	get isDepartmentSearchEnabled() {
		return this.currentAccount.hasFeature('department_search');
	}

	get isWorkspaceMultiSelectEnabled() {
		return this.currentAccount.hasTempFeature('msp_ws_multi_select');
	}

	get isSecretGroupsFeatureEnabled() {
		return this.currentAccount.hasFeature(SECRET_GROUP_FEATURE);
	}

	_getQueryHash() {
		this.isAdvancedFilterView = false;

		if (this.ticketsService.viewAdvancedQueryHash) {
			this.isAdvancedFilterView = true;
			return this.ticketsService.viewAdvancedQueryHash;
		}

		if (this.ticketsService.viewQueryHash) return this.ticketsService.viewQueryHash;

		if (this.activeFilters?.advancedQueryHash) {
			this.isAdvancedFilterView = true;
			return this.activeFilters.advancedQueryHash;
		}

		return this.activeFilters?.queryHash;
	}

	initializeRTSConnection() {
		let options = this._rtsChannels;

		this._socketActionsRts = new SocketActionsRts(this, 'ticket_list');
		this._socketActionsRts.fetchRTSAccountInfo(options);
	}

	// For updating filter values on filter changes in the Ticket list page
	updateFilters(appliedFilters, hasSortFilterEnhancements) {
		this.activeFilters = appliedFilters;
		this.hasSortFilterEnhancements =  hasSortFilterEnhancements;
		this._handleQueryHashDataTypes();
	}

	/**
	 * Unsubscribes from all channels and terminates the socket
	 *
	 * @public
	 * @method closeRTSConnection
	 */
	closeRTSConnection(shouldCloseSocket=true) {
		this._resetAndUnsubscribeChannels(shouldCloseSocket);
	}

	/**
	 * Resets existing ticket notifications (used when refreshing via icon)
	 *
	 * @public
	 * @method resetTickets
	 */
	@action
	resetTickets() {
		this.createdTickets = A([]);
		this.updatedTickets = A([]);
		this.ticketIds		= A([]);
	}

	currentTickets(ids) {
		this.ticketIds = [...ids];
	}

	/**
	 * @private
	 * @method resetAndUnsubscribeChannels
	 */
	_resetAndUnsubscribeChannels(shouldCloseSocket) {
		this.resetTickets();
		this._socketActionsRts.unsubscribeChannels(shouldCloseSocket);
		delete this._socketActionsRts;
	}

	_autoRefreshMessageHandler(data) {
		let msg = JSON.parse(data.msg);
		let payload = JSON.parse(msg.payload);
		this._handleTicketNotification(payload);
	}

	/**
	 * For handling dueby filter values
	 * Pushing as array since 8 hours falls under Due today category as well similar cases for other ranges too.
	 * @private
	 * @method getDueByValue
	 */
	_getDueByValue(time) {
		if(time <= 0) {
			// Overdue
			return ['1','2','4'];
		} else if(time <= 8 && time > 0) {
			// Due in 8 Hours
			return ['4', '2', '3'];
		} else if(time <= 24 && time > 8) {
			// Due Today
			return ['2', '3'];
		} else if(time <= 48 && time > 24) {
			// Due Tomorrow
			return ['3'];
		} else {
			return [-1];
		}
	}

	_getFrDueByValue(time) {
		if(time <= 0) {
			// Overdue
			return ['1', '2'];
		} else if(time <= 24 && time > 0) {
			// Due Today
			return ['2'];
		} else {
			return [-1];
		}
	}

	_dueByHandling(filter, notificationData, isDueBy, checkIncludesOperator = true) {
		let rangeEnum = [];
		const ndate = new Date(notificationData);
		const dateRange = (ndate - Date.now()) / (60 * 60 * 1000);
	
		if (isDueBy) {
			rangeEnum = [...this._getDueByValue(dateRange)];
		} else {
			rangeEnum = [...this._getFrDueByValue(dateRange)];
		}
	
		const tktSatisfiesFilterCheck = rangeEnum.some(dueBy => filter.value.includes(dueBy));

		this._handleMatchedFilterCount(tktSatisfiesFilterCheck, checkIncludesOperator);
	}


	_statusFilterHandling(filter, notificationData, checkIncludesOperator = true) {
		let filterValue = filter.value;
	
		// If all-unresolved status selected in the filter, we have to handle open and pending
		if (filterValue.includes('0')) {
			filterValue = [...filterValue, ...ALL_UNRESOLVED_STATUS];
		}
	
		const tktSatisfiesFilterCheck = filterValue.includes(notificationData.status);

		this._handleMatchedFilterCount(tktSatisfiesFilterCheck, checkIncludesOperator);
	}

	_statusPageFilterHandling(filter, notificationData, checkIncludesOperator = true) {
		const isStatusIncident = !!notificationData.status_page_ref_id;

		const tktSatisfiesFilterCheck = (isStatusIncident && filter.value === 'is_provided') || (!isStatusIncident && filter.value === 'is_not_provided');

		this._handleMatchedFilterCount(tktSatisfiesFilterCheck, checkIncludesOperator);
	}

	_tagsFilterHandling(filter, notificationData, checkIncludesOperator = true) {
		const tagNames = notificationData.tag_names ? JSON.parse(notificationData.tag_names) : [];

		if (tagNames.length) {
			let selectedTags = filter.value || [];
			let notificationTags = [];
			// Splitting Tags name alone from tags object
			notificationTags.push(...tagNames.map((tag) => tag.name));
			// Checking if any tags are matching in the selected tags
			const hasTags = selectedTags.some(tag => notificationTags.includes(tag));

			this._handleMatchedFilterCount(hasTags, checkIncludesOperator);
		} else {
			//if the tagNames are empty, for exclude operator it will always true 
			if(checkIncludesOperator) {
				this.filterFailed = true;
			} else {
				this.matchedFilterCount++;
			}
		}
	}

	_requesterFilterHandling(filter, notificationData, checkIncludesOperator = true) {
		const requestersId = filter.value;
		let id = notificationData.requester_id;
		// JSON.parse converts string to number, but requestersId can contain either string or number. So have included checks for both.
		const hasRequester = requestersId.includes(JSON.parse(id)) || requestersId.includes(id); 

		this._handleMatchedFilterCount(hasRequester, checkIncludesOperator);
	}

	_createdByFilterHandling(filter, notificationData, checkIncludesOperator = true) {
		let createdById = filter.value;
		const hasCreatedUser = createdById.includes(notificationData.created_by);

		this._handleMatchedFilterCount(hasCreatedUser, checkIncludesOperator);
	}

	_groupFilterHandling(filter, notificationData, checkIncludesOperator = true) {
		let groupId = notificationData.group_id;
		let oldGroupId = notificationData.old_group_id;
	
		const isIncluded = filter.value.includes(groupId) || filter.value.includes(oldGroupId);
		const isUnassigned = filter.value.includes('-1') && groupId === '';
		const isMyGroup = filter.value.includes('0') &&
			(this.currentUser.groupsWithManageTicketPrivilege.includes(+groupId) || this.currentUser.groupsWithManageTicketPrivilege.includes(+oldGroupId));
		
		const tktSatisfiesFilterCheck = (isIncluded || isUnassigned || isMyGroup);
	
		this._handleMatchedFilterCount(tktSatisfiesFilterCheck, checkIncludesOperator);
	}

	_dropdownFilterCheck(filterData, notificationData, checkIncludesOperator = true) {
		if(notificationData) {
			//It will handle both 'is' and is_in'(includes)  operator
			this._checkFilterMatches(filterData, notificationData, checkIncludesOperator); 
		} else {
			this._handleDropdownEmptyOption(filterData.value, checkIncludesOperator);
		}
	}

	_departmentFilterHandling(filterData, notificationData, checkIncludesOperator = true) {
		if(notificationData) {
			if (this.isDepartmentSearchEnabled) {
				let departments = filterData.value;
				
				// Check if notificationData is in the departments array
				const isNotificationDataInDepartments = departments.includes(notificationData.toString());

				this._handleMatchedFilterCount(isNotificationDataInDepartments, checkIncludesOperator);
			} else {
				// If department search is not enabled, use the general filter matching function
				this._checkFilterMatches(filterData, notificationData, checkIncludesOperator);
			}
		} else {
			this._handleDropdownEmptyOption(filterData.value, checkIncludesOperator);
		}
	}

	_agentsFilterHandling(filterData, notificationData, checkIncludesOperator = true) {
		let agentId = notificationData.agent_id;
		let oldAgentId = notificationData.old_agent_id;
	
		const isUnassignedMatch = filterData.value.includes('-1') && agentId === '';
		const isMeMatch = filterData.value.includes('0') && (+agentId === this.currentUser.userId || +oldAgentId === this.currentUser.userId);
		const isAgentIdMatch = filterData.value.includes(agentId) || filterData.value.includes(oldAgentId);

		const tktSatisfiesFilterCheck = (isUnassignedMatch || isMeMatch || isAgentIdMatch);

		this._handleMatchedFilterCount(tktSatisfiesFilterCheck, checkIncludesOperator);
	}

	_workspaceFilterHandling(filterData, notificationData) {
		if (this.isWorkspaceMultiSelectEnabled && isArray(filterData.value)) {
			const workspaceIds = filterData.value.map(item => (typeof item === 'object' ? +item.id : +item));
			let id = +notificationData;

			const hasWorkspace = workspaceIds.includes(id) || (workspaceIds.includes(1) && this.userWorkspaces.includes(id));

			this._handleMatchedFilterCount(hasWorkspace, true);
		} else {
			if (filterData.value == notificationData || (filterData.value == 1 && this.userWorkspaces.includes(+notificationData))) {
				this.matchedFilterCount++;
			} else {
				this.filterFailed = true;
			}
		}
	}

	_dateFieldHandling(filter, notificationDateValue) {
		//Updated entity value
		const currentDate = this.moment.moment();
		const notificationDate = this.moment.moment(notificationDateValue);
		let diffInMins = currentDate.diff(notificationDate, 'minutes');

		//filter values
		const filterDate = filter.value;
		const filterDateTime = +filterDate; //if value is string convert it to integer (5mins, 1hour)

		if (filter.operator === 'in_the_next') {
			const nextDateTime = notificationDate.diff(currentDate, 'minutes');

			if (!isNaN(filterDate) && (nextDateTime > 0 && nextDateTime < filterDateTime)) { // eg: within 5 mins / 12hrs
				this.matchedFilterCount++;
			} else if (notificationDate >= currentDate && notificationDate <= new Date(FILTER_IN_THE_NEXT_OPTIONS[filterDate])) { // (1 day, 1month, 1 year)
				this.matchedFilterCount++;
			}

		} else if (filterDate == "-1") {
			//Handling 'any' filter in unsaved state
			this.matchedFilterCount++;
		} else if (!isNaN(filterDate) && (diffInMins < filterDateTime)) {
			this.matchedFilterCount++;
		} else if (filterDate === DEFAULT_FILTERS.yesterday || filterDate === DEFAULT_FILTERS.today || filterDate === DEFAULT_FILTERS.tomorrow) { // Handling Yesterday, Today, tomorrow
			if (notificationDate.isSame(FILTER_DATE_OPTIONS[filterDate], 'days')) {
				this.matchedFilterCount++;
			}
		} else if (filterDate === DEFAULT_FILTERS.week || filterDate === DEFAULT_FILTERS.month || filterDate === DEFAULT_FILTERS.year) { // Handling this week, this month this year
			const start = currentDate.clone().startOf(filterDate);
			const end = currentDate.clone().endOf(filterDate);
			if (notificationDate.isBetween(start, end)) {
				this.matchedFilterCount++;
			}
		} 
		else if (notificationDate <= currentDate.clone().endOf('day') &&  notificationDate >= new Date(FILTER_DATE_OPTIONS[filterDate])) { // Handling last week last month, last two months, last six months
			this.matchedFilterCount++;
		} else if (typeof filterDate === 'object') { // Handling Date range selector
			/*****  This have impact on date range picker once it is integrated with Tickets filter we have to check this  ******/
			let startDate = new Date(filterDate.from);
			let endDate = new Date(filterDate.to);
			endDate.setDate(endDate.getDate() + 1);
			if (notificationDate >= startDate && notificationDate < endDate) {
				this.matchedFilterCount++;
			}
		}
	}

	_handleCustomFieldFilter(filter, notificationData, checkIncludesOperator = true) {
		const { condition, operator, value } = filter;
		const customFields = JSON.parse(notificationData.custom_fields);
		const custField = customFields?.find(field => field.name == condition.replace('cf_', ''));

		if(!custField) return; //if there is no custom fields 

		let isMatch = false, notificationValue = custField.value;
		const isNullorUndefined = notificationValue === null || notificationValue === undefined;

		if (custField.field_type === 'nested_field' || custField.field_type === 'nested_child') {
			// nested fields
			
			if(custField.field_type === 'nested_field' && this.isAdvancedFilterView) {
				this.checkIfAdvNestedFieldFilterMatches(filter, notificationData, checkIncludesOperator, false, customFields);
			} else {
				this._dropdownFilterCheck(filter, notificationValue, checkIncludesOperator);
			}

		} else if (custField.type === 'checkbox' || custField.type === 'number' ||  custField.type === 'decimal') { // custom checkbox + decimal/number field
			const strOperator = OPERATOR_MAPPING[operator];
			const isCheckbox = custField.type === 'checkbox';

			if (isCheckbox) {
				notificationValue = notificationValue || false; //if it is null it will revert back to false value
				isMatch = eval(`${notificationValue} ${strOperator} ${value}`);
			} else if (isNullorUndefined) {
				isMatch = strOperator === '!=='; // null != 5 should be true
			} else {
				isMatch = eval(`${notificationValue} ${strOperator} ${value}`);
			}

			if (isMatch) {
				this.matchedFilterCount++;
			} else {
				this.filterFailed = true;
			}

		} else if (custField.type === 'date') { // custom date 
			this._dateFieldHandling(filter, notificationValue)
		} else {
			const isSingleLookUpField = custField.type === 'lookup';
			const hasAnyMatch = (value, notificationValue) => {
				const tktSatisfiesFilterCheck = value.some(id => notificationValue?.some(obj => obj?.id?.toString() === id?.toString()));

				this._handleMatchedFilterCount(tktSatisfiesFilterCheck, checkIncludesOperator);
			}

			let filterValue = [];
			filterValue = value?.map(item => (typeof item === 'object' ? item.id : item.toString()));
			
			if (isNullorUndefined || notificationValue?.length === 0) { // handle empty option null or []
				this._handleDropdownEmptyOption(filterValue, checkIncludesOperator);
			} else {
				if (custField.type === 'multi_lookup' || custField.type === 'multi_select_dropdown') { // multi custom lookup + multi custom dd choices
					hasAnyMatch(filterValue, notificationValue);
				} else { //single lookup + single custom dd
					isSingleLookUpField ? hasAnyMatch(filterValue, [notificationValue]) : this._checkFilterMatches(filter, notificationValue, checkIncludesOperator);
				}
			}
		}
	}

	checkIfAdvNestedFieldFilterMatches(filter, modelProperties, isIncludeOperator, defaultField, customFields) {
		const modelsParentFieldValue = this.getFieldValue(modelProperties, filter.condition, defaultField, customFields);
		const parentFieldFilterValue = filter.value;

		if (this.isFieldMatched(modelsParentFieldValue, parentFieldFilterValue, isIncludeOperator)) {
			const nestedLevelFieldsMatch = this.processNestedFields(filter, modelProperties, defaultField, customFields);
			this.updateFilterMatchStatus(nestedLevelFieldsMatch);
		} else {
			this.filterFailed = true;
		}
	}

	processNestedFields(filter, modelProperties, defaultField, customFields) {
		let nestedLevelFieldsMatch = true;
		filter.nested_fields?.forEach(nestedFilter => {
			if (nestedLevelFieldsMatch) {
				const nestedIsIncludeOperator = nestedFilter.operator !== "is_not_in";
				const modelsNestedFieldValue = this.getFieldValue(modelProperties, nestedFilter.condition, defaultField, customFields);
				const nestedFieldFilterValue = nestedFilter.value;

				nestedLevelFieldsMatch = this.isFieldMatched(modelsNestedFieldValue, nestedFieldFilterValue, nestedIsIncludeOperator);
			}
		});
		return nestedLevelFieldsMatch;
	}

	updateFilterMatchStatus(fieldMatches) {
		if (fieldMatches) {
			this.matchedFilterCount++;
		} else {
			this.filterFailed = true;
		}
	}

	getFieldValue(modelProperties, condition, defaultField, customFields) {
		if (defaultField) {
			return modelProperties[condition];
		} else {
			return customFields?.find(field => field.name == condition.replace('cf_', ''))?.value;
		}
	}

	isFieldMatched(modelsFieldValue, filterValue, isIncludeOperator) {
		if (modelsFieldValue) {
			return isIncludeOperator
					? filterValue.includes(modelsFieldValue)
					: !filterValue.includes(modelsFieldValue);
		} else {
			const isEmptyOptionSelected = filterValue.includes('-1') || filterValue.includes(-1);
			return isIncludeOperator ? isEmptyOptionSelected : !isEmptyOptionSelected;
		}
	}

	_handleAssociationFieldFilter(filter, notificationData, checkIncludesOperator = true) {
		if (isArray(notificationData) && notificationData.length || typeof notificationData === 'number') {
			if (filter.condition === 'requester_location_id') {
				const isLocationPresent = filter.value.includes(notificationData.toString());
				this._handleMatchedFilterCount(isLocationPresent, true);
			} else if (AGENT_FIELDS_IN_ASSOCIATION_SEC.includes(filter.condition)) {
				const agentId = notificationData?.[0]?.toString();
				this._agentsFilterHandling(filter, { agent_id: agentId }, checkIncludesOperator)
			} else if (GROUP_FIELDS_IN_ASSOCIATION_SEC.includes(filter.condition)) {
				const groupId = notificationData?.[0]?.toString();
				this._groupFilterHandling(filter, { group_id: groupId }, checkIncludesOperator)
			} else {
				const tktSatisfiesFilterCheck = notificationData?.some(item => filter.value.includes(item.toString()));
				this._handleMatchedFilterCount(tktSatisfiesFilterCheck, checkIncludesOperator);
			}
		} else {
			this._handleDropdownEmptyOption(filter.value, checkIncludesOperator);
		}
	}
	/**
	 * Common method to check value is present in the applied filters
	 *
	 * @private
	 * @method checkFilterMatches
	 */

	_checkFilterMatches(filterData, notificationData, checkIncludesOperator = true) {
		const tktSatisfiesFilterCheck = filterData.value.includes(notificationData);

		this._handleMatchedFilterCount(tktSatisfiesFilterCheck, checkIncludesOperator);
	}

	_mapFieldValuesToString(field) {
		if (FIELDS_TO_MAP_TO_STRING.includes(field.condition)) {
			field.value = field.value?.map?.(item => (OBJECT_UTILS.isObject(item)? item.id?.toString() : `${item}`));
		}
	}

	_handleDropdownEmptyOption(filterValue, checkIncludesOperator) {
		const filterValueData = OBJECT_UTILS.isObject(filterValue) ? filterValue.map(obj => obj?.id) : filterValue; //Empty option values  might be {id: -1, value: empty} or [-1]
		const isEmptyOptionSelected = filterValueData.includes("-1") || filterValueData.includes(-1);

		if (isEmptyOptionSelected) {
			checkIncludesOperator ? this.matchedFilterCount++ : this.filterFailed = true;
		} else {
			checkIncludesOperator ? this.filterFailed = true : this.matchedFilterCount++;
		}
	}

	_handleMatchedFilterCount(tktSatisfiedFilterCheck, checkIncludesOperator) {
		if ((tktSatisfiedFilterCheck && checkIncludesOperator) || (!tktSatisfiedFilterCheck && !checkIncludesOperator)) {
			this.matchedFilterCount++;
		} else {
			this.filterFailed = true;
		}
	}

	_handleQueryHashDataTypes() {
		let viewAppliedFilters = this._getQueryHash();

		// when using Spread Operator or Object assign it makes changes to reference object itself as deep cloning problem
		if (!NO_FILTER_VIEWS.includes(this.activeFilters.id)) {
			viewAppliedFilters  = deepCloneNestedObject(viewAppliedFilters);

			if(this.isAdvancedFilterView) {
				this.advancedQueryHash = viewAppliedFilters;
				this.queryHash = [];

				['all', 'any'].forEach(key => {
					this.advancedQueryHash[key]?.forEach(this._mapFieldValuesToString)
				});
			} else {
				this.queryHash = viewAppliedFilters;
				this.advancedQueryHash = {};

				this.queryHash?.forEach(this._mapFieldValuesToString);
			}
		} else {
			this.queryHash = viewAppliedFilters;
			this.advancedQueryHash = undefined;
		}
	}

	_validateFiltersMatch(notificationData, queryHash, shouldCheckAllCondition = true) {
		let filters = queryHash;			

		filters.forEach(filter => {
			let isIncludeOperator = filter.operator !== "is_not_in";

			if (filter.type === FIELD_TYPES.default && (!shouldCheckAllCondition || !this.filterFailed)) {
				if (filter.condition === DEFAULT_FILTERS.dueBy) {

					this._dueByHandling(filter, notificationData.due_by, true, isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.frDueBy) {

					this._dueByHandling(filter, notificationData.fr_due_by, false, isIncludeOperator);

				} else if (Object.prototype.hasOwnProperty.call(ADV_FILTER_DEFAULT_DATE_FIELDS_TO_KEY_MAP, filter.condition)) {

					this._dateFieldHandling(filter, notificationData[ADV_FILTER_DEFAULT_DATE_FIELDS_TO_KEY_MAP[filter.condition]]);

				} else if (filter.condition === DEFAULT_FILTERS.status) {

					this._statusFilterHandling(filter, notificationData, isIncludeOperator);

				} else if(filter.condition === DEFAULT_FILTERS.statusPageRefId) {

					this._statusPageFilterHandling(filter, notificationData);

				} else if (filter.condition === DEFAULT_FILTERS.tags) {

					this._tagsFilterHandling(filter, notificationData, isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.requesterId) {

					this._requesterFilterHandling(filter, notificationData, isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.groupId) {

					this._groupFilterHandling(filter, notificationData, isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.responderId) {

					this._agentsFilterHandling(filter, notificationData, isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.departmentId) {

					this._departmentFilterHandling(filter, notificationData['department_id_value'], isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.workspaceId) {

					this._workspaceFilterHandling(filter, notificationData[filter.condition]);

				} else if (filter.condition === DEFAULT_FILTERS.createdBy) {

					this._createdByFilterHandling(filter, notificationData, isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.plannedStartDate || filter.condition === DEFAULT_FILTERS.plannedEndDate) {
					
					this._dateFieldHandling(filter, notificationData[filter.condition]);

				} else if (DEFAULT_DD_FIELDS.includes(filter.condition)) {

					this._dropdownFilterCheck(filter, notificationData[filter.condition], isIncludeOperator);

				} else if(DEFAULT_NESTED_FIELDS.includes(filter.condition)) {

					if(this.isAdvancedFilterView) {
						this.checkIfAdvNestedFieldFilterMatches(filter, notificationData, isIncludeOperator, true);
					} else {
						this._dropdownFilterCheck(filter, notificationData[filter.condition], isIncludeOperator);
					}

				} else if (DEFAULT_FILTERS_WITHOUT_ALTERATION.includes(filter.condition)) {

					// Handling filters check for Priority, Urgency, Impact, Source, Department, Association Type etc,
					// as these filters we can check directly without any data modification
					this._checkFilterMatches(filter, notificationData[filter.condition], isIncludeOperator);
				} else if (ASSOCIATION_TYPE_FIELDS.includes(filter.condition)) {
					const associationTypeData = JSON.parse(notificationData.ticket_association_fields)[filter.condition];

					if (ASSOCIATION_CHECK_BOX_FIELDS.includes(filter.condition)) {
						let notificationValue = associationTypeData || false; //if it is null it will revert back to false value
						this._handleMatchedFilterCount(notificationValue === filter.value, true);
					} else {
						this._handleAssociationFieldFilter(filter, associationTypeData, isIncludeOperator);
					}
				}
			} else if (filter.type === FIELD_TYPES.custom && (!shouldCheckAllCondition || !this.filterFailed)) {
				this._handleCustomFieldFilter(filter, notificationData, isIncludeOperator);
			}
		});

		if (shouldCheckAllCondition) {
			// Verifying filters count with notification data matched filters
			// Additionally, the boolean `filterFailedInAllGroup` is used to identify if any filter failed in all group sections. The `filterFailed` boolean
			// indicates the presence of at least one failed filter without specifying the section in which it failed.
			if (this.matchedFilterCount != filters.length) {
				this.filterFailed = true;
				this.filterFailedInAllGroup = true;
			} else {
				this.filterFailedInAllGroup = false;
			}
		} else {
			if (this.matchedFilterCount >= 1 && !this.filterFailedInAllGroup) {
				this.filterFailed = false;
			} else {
				this.filterFailed = true;
			}
		}
	}

	/**
	 * Handling notification data based on filters applied on tickets list page
	 * and updating `createdTickets` and `updatedTickets` count
	 *
	 * @private
	 * @method updateTicketNotification
	 */
	_handleTicketNotification({ notification_type, extra }) {
		let notificationData = JSON.parse(extra);

		if (!this._checkScopePrivilege(notificationData)) {
			return;
		}

		// Skipping notification for task properties updates except Delete
		if (notificationData.model_changes?.length
			&& notification_type === TICKET_NOTIFICATION_TYPES.ticketUpdated[3]) {
			let taskData = JSON.parse(notificationData.model_changes);
			if(!taskData.deleted) {
				return;
			}
		}

		// If notification is for deleted ticket, we are checking for current ticket list view is deleted
		if (JSON.parse(notificationData.deleted)
			&& NO_FILTER_VIEWS[0] != this.activeFilters.id && !this.ticketIds.includes(notificationData.display_id)) {
			return;
		}

		// If notification is for spam ticket, we are checking for current ticket list view is spam
		if (JSON.parse(notificationData.spam)
			&& NO_FILTER_VIEWS[1] != this.activeFilters.id && !this.ticketIds.includes(notificationData.display_id)) {
			return;
		}

		if(this.ticketIds.includes(notificationData.display_id)) {

			this.filterFailed = false;
		} else if(this.queryHash || this.advancedQueryHash) {
			this.filterFailed = false;
			this.matchedFilterCount = 0;

			// Applying ticket filters to notification data to ignore if the notification is not present in the current ticket list view
			if (this.isAdvancedFilterView) {
				if (this.advancedQueryHash?.all) {
					this._validateFiltersMatch(notificationData, this.advancedQueryHash.all);
				}

				if (this.advancedQueryHash?.any) {
					this.matchedFilterCount = 0;
					this._validateFiltersMatch(notificationData, this.advancedQueryHash.any, false);
				}

			} else {
				this._validateFiltersMatch(notificationData, this.queryHash);
			}

			if (NO_FILTER_VIEWS.includes(this.activeFilters.id)) {
				this.filterFailed = !this.ticketIds.includes(notificationData.display_id);
			}

		} else {
			this.filterFailed = true;
			if(	NO_FILTER_VIEWS.includes(this.activeFilters.id)
				&& ( ( TICKET_NOTIFICATION_TYPES.ticketUpdated.includes(notification_type) && this.ticketIds.includes(notificationData.display_id) )
				|| ( notification_type === TICKET_NOTIFICATION_TYPES.ticketCreated && JSON.parse(notificationData.spam)) )
				) {
				this.filterFailed = false;
			}
		}

		// created tickets notification
		if(notification_type === TICKET_NOTIFICATION_TYPES.ticketCreated && !this.filterFailed ) {
			this._updateNotificationList(this.createdTickets, notificationData, true);
		} else if(TICKET_NOTIFICATION_TYPES.ticketUpdated.includes(notification_type) && !this.filterFailed) {
			this._updateNotificationList(this.updatedTickets, notificationData, false);
		}
	}

	_checkScopePrivilege(notificationData) {
		const groupId = notificationData?.group_id;
		const oldGroupId = notificationData?.old_group_id;

		if (this.currentUser.hasGlobalAbilities('manage_tickets', { workspaceId: notificationData.workspace_id })) {
			if (this.isSecretGroupsFeatureEnabled) {
				const hasCurrentGroupAccess = groupId && !this.currentUser.unaccessibleSecretGroups.includes(Number(groupId));
				// old_group_id will be undefined for new ticket creation scenario
				const hasOldGroupAccess = oldGroupId && !this.currentUser.unaccessibleSecretGroups.includes(Number(oldGroupId));
				return (!groupId || hasCurrentGroupAccess || hasOldGroupAccess);
			}
			return true;
		}

		const groupIdPrivilege = groupId && this.currentUser.groupsWithManageTicketPrivilege.includes(Number(groupId));
		const oldGroupIdPrivilege = oldGroupId && this.currentUser.groupsWithManageTicketPrivilege.includes(Number(oldGroupId));
		if ((this.currentUser.hasScope(AGENT_SCOPES.groupTickets) || this.currentUser.hasScope(AGENT_SCOPES.aclGroupTickets)) && (groupIdPrivilege || oldGroupIdPrivilege)) {
			return true;
		}

		const currentUserId = this.currentUser.userId.toString();
		const agentIdPrivilege = notificationData?.agent_id && notificationData.agent_id.includes(currentUserId)
		const oldAgentIdPrivilege = notificationData?.old_agent_id && notificationData.old_agent_id.includes(currentUserId)
		if (this.currentUser.hasScope(AGENT_SCOPES.assignedTickets) && (agentIdPrivilege || oldAgentIdPrivilege)) {
			return true;
		}
	}

	_updateNotificationList(ticketsArray, notificationData, isCreateNotification) {
		const _updateTicketsArrayAndSendEvent = (ticketsArray, notificationData, isCreateNotification) => {
			const ticketDisplayId = notificationData?.display_id;

			if (isCreateNotification) {
				ticketsArray.pushObject(ticketDisplayId);
				sendEvent(this, 'tickets::updated');
			} else {
				if (ticketDisplayId && !ticketsArray.includes(ticketDisplayId) && !this.createdTickets.includes(ticketDisplayId)) {
					ticketsArray.pushObject(ticketDisplayId);
					sendEvent(this, 'tickets::updated');
				}
			}
		}

		if (this.hasSortFilterEnhancements) {
			/*
				Even though we will get the notification data, the ticket will not be available with the updated data in search service real time,
				since reindexing the updated data has some delay. Concern is already raised to the search service team to reduce the delay.

				Hence adding an approx delay of 7secs to show the auto refresh icon. 
			*/
			run.later(() => {
				_updateTicketsArrayAndSendEvent(ticketsArray, notificationData, isCreateNotification);
			}, this.currentAccount.listAutoRefreshDelay);
		} else {
			_updateTicketsArrayAndSendEvent(ticketsArray, notificationData, isCreateNotification);
		}
	}

}
