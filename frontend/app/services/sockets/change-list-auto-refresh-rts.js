import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { sendEvent } from '@ember/object/events';
import { A, isArray } from '@ember/array';
import { action } from '@ember/object';
import { isPresent } from '@ember/utils';
import { run } from '@ember/runloop';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';

//utils
import { deepCloneNestedObject, OBJECT_UTILS } from 'freshservice/utils/common';
import { ADV_FILTER_DEFAULT_DATE_FIELDS_TO_KEY_MAP } from 'freshservice/constants/advanced-view-query-form';

// Constants
import {
	DEFAULT_FILTERS_WITHOUT_ALTERATION,
	DEFAULT_FILTERS
} from 'freshservice/constants/change';

import {
	CHANGE_NOTIFICATION_TYPES,
	FIELD_TYPES,
	CHANGE_CHANNELS,
	NO_FILTER_VIEWS,
	DATE_TYPE_FIELD_NAMES,
	DEFAULT_DD_FIELDS,
	DEFAULT_PARENT_NESTED_DD_FIELDS,
	FIELDS_TO_MAP_TO_STRING,
	ASSOCIATION_IN_CHANGE_UPDATE_EVENT,
	ASSOCIATION_TYPE_FIELDS,
	ASSOCIATION_CHECK_BOX_FIELDS,
	AGENT_FIELDS_IN_ASSOCIATION_SEC,
	GROUP_FIELDS_IN_ASSOCIATION_SEC
} from 'freshservice/constants/changes/auto-refresh';

import { FILTER_DATE_OPTIONS, FILTER_IN_THE_NEXT_OPTIONS, OPERATOR_MAPPING } from 'freshservice/constants/tcpr/list/auto-refresh';

/**
 * @class SocketsChangeAutoRefreshRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Changes List Auto refresh
 */

export default class SocketsChangeAutoRefreshRtsService extends Service {

	activeFilters;
	queryHash;
	advancedQueryHash;
	isAdvancedFilterView;
	matchedFilterCount;
	filterFailed = false;
	filterFailedInAllGroup = false;
	hasSearchPlatformEnhancements = false;
	maxChannels		= 10;

	@service moment;
	@service currentUser;
	@service currentAccount;
	@service('changes') changesService;

	@tracked createdChanges = A([]);
	@tracked updatedChanges = A([]);
	@tracked changeIds		= A([]);

	_socketActionsRts = null;

	get userPrivileges() {
		return this.currentUser.groupsAndScopeWithViewChangePrivilege || {};
	}

	get _rtsChannels() {
		const channels = [];
		const scope = this.userPrivileges.scope;
		const assigneeChannel = `${CHANGE_CHANNELS.userScope}_${this.currentUser.userId}`;


		const groupGp = scope?.group?.gp || [];
		const allScopeWS = scope?.all?.ws || [];

		if (isPresent(groupGp)) {
			if(groupGp.length > this.maxChannels) {
				scope?.group?.ws?.map(wsId => {
					channels.push(`${CHANGE_CHANNELS.workspaceScope}_${wsId}`);
				});
			} else {
				groupGp.map(groupId => {
					channels.push(`${CHANGE_CHANNELS.groupScope}_${groupId}`);
				});
				channels.push(assigneeChannel);
			}
		}

		if (isPresent(allScopeWS)) {
			const combinedLength = channels.length + allScopeWS.length;
			if (combinedLength > this.maxChannels) {
				channels.length = 0; // clearing all the existing channels
				channels.push(CHANGE_CHANNELS.globalScope);
			} else {
				allScopeWS.map(wsId => {
					channels.push(`${CHANGE_CHANNELS.workspaceScope}_${wsId}`);
				});
			}
		}

		if (isPresent(scope?.assigned?.ws) && !channels.includes(assigneeChannel)) {
			channels.push(assigneeChannel);
		}

		return channels.map((channelName) => ({
			channelName,
			options: {
				opt: 0,
				messageHandler: this._autoRefreshMessageHandler.bind(this),
			}
		}));
	}

	get isDepartmentSearchEnabled() {
		return this.currentAccount.hasFeature('department_search');
	}

	initializeRTSConnection() {
		let options = this._rtsChannels;

		this._socketActionsRts = new SocketActionsRts(this, 'change_list');
		this._socketActionsRts.fetchRTSAccountInfo(options);
	}

	// For updating filter values on filter changes in the Change list page
	updateFilters(appliedFilters, hasSearchPlatformEnhancements) {
		this.activeFilters = appliedFilters;
		this.hasSearchPlatformEnhancements = hasSearchPlatformEnhancements;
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
	 * Resets existing change notifications (used when refreshing via icon)
	 *
	 * @public
	 * @method resetEntities
	 */
	@action
	resetEntities() {
		this.createdChanges = A([]);
		this.updatedChanges = A([]);
		this.changeIds		= A([]);
	}

	currentEntities(ids) {
		this.changeIds = [...ids];
	}

	/**
	 * @private
	 * @method resetAndUnsubscribeChannels
	 */
	_resetAndUnsubscribeChannels(shouldCloseSocket) {
		this.resetEntities();
		this._socketActionsRts.unsubscribeChannels(shouldCloseSocket);
		delete this._socketActionsRts;
	}

	_autoRefreshMessageHandler(data) {
		try {
			let msg = JSON.parse(data.msg);
			let payload = JSON.parse(msg.payload);
			payload.extra = JSON.parse(payload.extra);
			payload.extra.model_properties = JSON.parse(payload.extra.model_properties);
			payload.extra.model_changes = JSON.parse(payload.extra.model_changes);
			this._handleChangeNotification(payload);
		} catch { /* 'Error while parsing notification' */ }
	}

	_dateTypeFilterHandling(filter, notificationDateValue) {
		// Updated entity value
		const currentDate = this.moment.moment();
		const notificationDate = this.moment.moment(notificationDateValue);
		let diffInMins = currentDate.diff(notificationDate, 'minutes');

		// filter values
		const filterDate = filter.value;
		const filterDateTime = +filterDate; //if value is string convert it to integer (5mins, 1hour)

		if (filter.operator === 'in_the_next') {
			const nextDateTime = notificationDate.diff(currentDate, 'minutes');

			if (!isNaN(filterDate) && (nextDateTime > 0 && nextDateTime < filterDateTime)) { // eg: within 5 mins / 12hrs
				this.matchedFilterCount++;
			} else if (notificationDate >= currentDate && notificationDate <= new Date(FILTER_IN_THE_NEXT_OPTIONS[filterDate])) { // (1 day, 1month, 1 year)
				this.matchedFilterCount++;
			}

		} else if (filterDate == '-1') {
			// Handling 'any' filter in unsaved state
			this.matchedFilterCount++;
		} else if (!isNaN(filterDate) && (diffInMins < filterDateTime)) {
			this.matchedFilterCount++;
		} else if (filterDate === DEFAULT_FILTERS.yesterday || filterDate === DEFAULT_FILTERS.today || filterDate === DEFAULT_FILTERS.tomorrow) { // Handling Yesterday, Today, tomorrow
			if (notificationDate.toDate().getDate() === new Date(FILTER_DATE_OPTIONS[filterDate]).getDate()) {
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
			let startDate = new Date(filterDate.from);
			let endDate = new Date(filterDate.to);
			endDate.setDate(endDate.getDate() + 1);
			if (notificationDate >= startDate && notificationDate < endDate) {
				this.matchedFilterCount++;
			}
		}
	}

	_groupFilterHandling(filter, groupId, checkIncludesOperator = true) {
		const isIncluded = groupId && filter.value.includes(groupId.toString());
		const isUnassigned = filter.value.includes('-1') && !groupId;
		const isMyGroup = filter.value.includes('0') && this.userPrivileges.groups.includes(+groupId);

		const entitySatisfiesFilterCheck = (isIncluded || isUnassigned || isMyGroup);
	
		this._handleMatchedFilterCount(entitySatisfiesFilterCheck, checkIncludesOperator);
	}

	_dropdownFilterCheck(filterData, notificationData, checkIncludesOperator = true) {
		if(notificationData) {
			//It will handle both 'is' and is_in'(includes)  operator
			this._checkFilterMatches(filterData.value, notificationData, checkIncludesOperator); 
		} else {
			this._handleDropdownEmptyOption(filterData.value, checkIncludesOperator);
		}
	}

	_departmentFilterHandling(filterData, departmentId, checkIncludesOperator = true) {
		if(departmentId) {
			if(this.isDepartmentSearchEnabled) {
				const departments = filterData.value;
				// Check if notificationData is in the departments array
				const isDepartmentIdInFilter = departments.includes(departmentId.toString());
				this._handleMatchedFilterCount(isDepartmentIdInFilter, checkIncludesOperator);
			} else {
				// If department search is not enabled, use the general filter matching function
				this._checkFilterMatches(filterData.value, departmentId, checkIncludesOperator)
			}
		} else {
			this._handleDropdownEmptyOption(filterData.value, checkIncludesOperator);
		}
	}

	_requesterFilterHandling(filter, requesterId, checkIncludesOperator = true) {
		let requesterIds = [];
		// Splitting requester ids alone from requester object
		requesterIds.push(...filter.value.map((req) => req.id));
		// JSON.parse converts string to number, but requesterIds can contain either string or number. So have included checks for both.

		const hasRequester = requesterIds.includes(JSON.parse(requesterId)) || requesterIds.includes(requesterId);
		this._handleMatchedFilterCount(hasRequester, checkIncludesOperator);
	}

	_agentsFilterHandling(filter, agentId, checkIncludesOperator = true) {
		const isUnassignedMatch = filter.value.includes('-1') && !agentId;
		const isMeMatch = filter.value.includes('0') && (agentId == this.currentUser.userId);
		const isAgentIdMatch = filter.value.includes(agentId?.toString());

		const entitySatisfiesFilterCheck = (isUnassignedMatch || isMeMatch || isAgentIdMatch);
		this._handleMatchedFilterCount(entitySatisfiesFilterCheck, checkIncludesOperator);
	}

	_workspaceFilterHandling(filterData, notificationData) {
		if(filterData.value == notificationData || filterData.value == 1) {
			this.matchedFilterCount++;
		} else {
			this.filterFailed = true;
		}
	}

	_handleCustomFieldFilter(filter, modelProperties, checkIncludesOperator = true) {
		const { condition, operator, value } = filter;
		const customFields = typeof modelProperties.custom_fields === 'string' ? JSON.parse(modelProperties.custom_fields) : modelProperties.custom_fields;
		const custField = customFields?.find(field => `cf_${field.name}` == `${condition}_${this.currentAccount.id}`);

		if(!custField) return; //if there is no custom fields 

		let isMatch = false, notificationValue = custField.value;
		const isNullorUndefined = notificationValue === null || notificationValue === undefined;

		if (custField.type === 'nested_field' || custField.type === 'nested_child') {
			// nested fields
			
			if(custField.type === 'nested_field' && this.isAdvancedFilterView) {
				this.checkIfAdvNestedFieldFilterMatches(filter, modelProperties, checkIncludesOperator, false, customFields);
			} else {
				this._dropdownFilterCheck(filter, notificationValue, checkIncludesOperator);
			}

		} else if (custField.type === 'checkbox' || custField.type === 'number' ||  custField.type === 'decimal') {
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

		} else if (custField.type === 'date') {
			// custom date 
			this._dateTypeFilterHandling(filter, notificationValue);

		} else {
			const isSingleLookUpField = custField.type === 'lookup';
			const hasAnyMatch = (value, notificationValue) => {
				const entitySatisfiesFilterCheck = value.some(id => notificationValue?.some(obj => obj?.id?.toString() === id?.toString()));

				this._handleMatchedFilterCount(entitySatisfiesFilterCheck, checkIncludesOperator);
			}

			let filterValue = [];
			filterValue = value?.map(item => (typeof item === 'object' ? item.id : item.toString()));
			
			if (isNullorUndefined || notificationValue?.length === 0) { // handle empty option null or []
				this._handleDropdownEmptyOption(filterValue, checkIncludesOperator);
			} else {
				if (custField.type === 'multi_lookup' || custField.type === 'multi_select_dropdown') { // multi custom lookup + multi custom dd choices
					hasAnyMatch(filterValue, notificationValue);
				} else { //single lookup + single custom dd
					isSingleLookUpField ? hasAnyMatch(filterValue, [notificationValue]) : this._checkFilterMatches(filterValue, notificationValue, checkIncludesOperator);
				}
			}
		}
	}

	_handleAssociationFieldFilter(filter, notificationData, checkIncludesOperator = true) {
		if (isArray(notificationData) && notificationData.length || typeof notificationData === 'number') {
			if (filter.condition === 'requester_location_id') {
				const isLocationPresent = filter.value.includes(notificationData.toString());
				this._handleMatchedFilterCount(isLocationPresent, true);
			} else if (AGENT_FIELDS_IN_ASSOCIATION_SEC.includes(filter.condition)) {
				const agentId = notificationData?.[0]?.toString();
				this._agentsFilterHandling(filter, agentId, checkIncludesOperator);
			} else if (GROUP_FIELDS_IN_ASSOCIATION_SEC.includes(filter.condition)) {
				const groupId = notificationData?.[0]?.toString();
				this._groupFilterHandling(filter, groupId , checkIncludesOperator);
			} else {
				const entitySatisfiesFilterCheck = notificationData?.some(item => filter.value.includes(item.toString()));
				this._handleMatchedFilterCount(entitySatisfiesFilterCheck, checkIncludesOperator);
			}
		} else {
			this._handleDropdownEmptyOption(filter.value, checkIncludesOperator);
		}
	}

	/** 
	 * Common method to check value is present in the applied filters
	 * @private
	 * @method checkFilterMatches
	 */
	_checkFilterMatches(filterValue, notificationData, checkIncludesOperator = true) {//preethi check if only filter Value is being sent
		const entitySatisfiesFilterCheck = filterValue.includes(notificationData.toString());
		this._handleMatchedFilterCount(entitySatisfiesFilterCheck, checkIncludesOperator);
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

	_getQueryHash() {
		this.isAdvancedFilterView = false;

		if (this.changesService.viewAdvancedQueryHash) {
			this.isAdvancedFilterView = true;
			return this.changesService.viewAdvancedQueryHash;
		}

		if (this.changesService.viewQueryHash) return this.changesService.viewQueryHash;

		if (this.activeFilters?.advancedQueryHash) {
			this.isAdvancedFilterView = true;
			return this.activeFilters.advancedQueryHash;
		}

		return this.activeFilters?.queryHash;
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

	_handleMatchedFilterCount(entitySatisfiesFilterCheck, checkIncludesOperator) {
		if ((entitySatisfiesFilterCheck && checkIncludesOperator) || (!entitySatisfiesFilterCheck && !checkIncludesOperator)) {
			this.matchedFilterCount++;
		} else {
			this.filterFailed = true;
		}
	}

	/** 
	 * Checking privileges 
	 */
	checkAgentPrivilege(modelProperties, modelChanges) {
		const scope = this.userPrivileges.scope;
		const wsId = modelProperties.workspace_id;
		if (scope?.all?.ws?.includes(wsId)) {
			return true;
		} else if (scope?.group?.ws?.includes(wsId)) {
			return this.checkGroupPrivilege(modelProperties, modelChanges);
		} else if (scope?.assigned?.ws?.includes(wsId)) {
			return this.checkAssignedPrivilege(modelProperties, modelChanges);
		}
		return false;
	}

	checkGroupPrivilege(modelProperties, modelChanges) {
		const groupId = modelProperties?.group_id;
		const groupIdModelChanges = modelChanges?.group_id;
		if (groupId && this.userPrivileges.groups.includes(+groupId)) {
			return true;
		} else if (groupIdModelChanges && this.userPrivileges.groups.includes(+groupIdModelChanges)) {
			return true;
		}
		return this.checkAssignedPrivilege(modelProperties, modelChanges) || this.checkRequesterPrivilege(modelProperties, modelChanges);
	}

	checkAssignedPrivilege(modelProperties, modelChanges) {
		const ownerId = modelProperties?.owner_id;
		const ownerIdModelChanges = modelChanges?.owner_id;
		const userId = this.currentUser.userId.toString();
		return !!((ownerId && ownerId == userId) || (ownerIdModelChanges && ownerIdModelChanges.includes(+userId)));
	}

	checkRequesterPrivilege(modelProperties, modelChanges) {
		const requesterId = modelProperties?.requester_id;
		const requesterIdModelChanges = modelChanges.requester_id;
		const userId = this.currentUser.userId.toString();
		return !!((requesterId && requesterId == userId) || (requesterIdModelChanges && requesterIdModelChanges.includes(+userId)));
	}
	/** / Checking privileges */

	hasChangeModelUpdate(notification_type, modelChanges) {
		// return true if non association model changes are there. Discard changes to association or changes to notes
		if (CHANGE_NOTIFICATION_TYPES.associationEvents.includes(notification_type)) {
			return false;
		} else {
			return Object.keys(modelChanges).some((model_change) => {
				return ASSOCIATION_IN_CHANGE_UPDATE_EVENT.indexOf(model_change) === -1; // if another event present other than association payload. 
			});
		}
	}

	/**
	 *  match the query filters
	 */
	_validateFiltersMatch( modelProperties = {}, queryHash, shouldCheckAllCondition = true) {
		let filters = queryHash;

		filters.forEach(filter => {
			let isIncludeOperator = filter.operator !== "is_not_in";

			if(filter.type === FIELD_TYPES.default && (!shouldCheckAllCondition || !this.filterFailed)) {
				if (DATE_TYPE_FIELD_NAMES.includes(filter.condition)) {
					// planned_start_date, planned_end_date 
					this._dateTypeFilterHandling(filter, modelProperties[filter.condition]);

				} else if (Object.prototype.hasOwnProperty.call(ADV_FILTER_DEFAULT_DATE_FIELDS_TO_KEY_MAP, filter.condition)) {
					//created_at, updated_at, due_by
					this._dateTypeFilterHandling(filter, modelProperties[ADV_FILTER_DEFAULT_DATE_FIELDS_TO_KEY_MAP[filter.condition]]);

				} else if(filter.condition === DEFAULT_FILTERS.groupId) {

					this._groupFilterHandling(filter, modelProperties[filter.condition], isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.responderId) {

					this._agentsFilterHandling(filter, modelProperties['owner_id'], isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.requesterId) {

					this._requesterFilterHandling(filter, modelProperties[filter.condition], isIncludeOperator);

				} else if(filter.condition === DEFAULT_FILTERS.departmentId) {

					this._departmentFilterHandling(filter, modelProperties[filter.condition], isIncludeOperator);

				} else if (filter.condition === DEFAULT_FILTERS.workspaceId) {

					this._workspaceFilterHandling(filter, modelProperties[filter.condition]);

				} else if (DEFAULT_DD_FIELDS.includes(filter.condition)) {

					this._dropdownFilterCheck(filter, modelProperties[filter.condition], isIncludeOperator);

				} else if(DEFAULT_PARENT_NESTED_DD_FIELDS.includes(filter.condition)) {

					if(this.isAdvancedFilterView) {
						this.checkIfAdvNestedFieldFilterMatches(filter, modelProperties, isIncludeOperator, true);
					} else {
						this._dropdownFilterCheck(filter, modelProperties[filter.condition], isIncludeOperator);
					}

				} else if (DEFAULT_FILTERS_WITHOUT_ALTERATION.includes(filter.condition)) {						
					// Handling filters check for 'status', 'priority', 'impact', 'risk', 'change_type', 'approval_status'
					const modelValue = modelProperties[filter.condition];
					const notificationValue = modelValue instanceof Object ? modelValue.id : modelValue;
					this._checkFilterMatches(filter.value, notificationValue, isIncludeOperator);
				} else if (ASSOCIATION_TYPE_FIELDS.includes(filter.condition)) {
					const associationTypeData = modelProperties.change_association_fields[filter.condition];

					if (ASSOCIATION_CHECK_BOX_FIELDS.includes(filter.condition)) {
						let notificationValue = associationTypeData || false; //if it is null it will revert back to false value
						this._handleMatchedFilterCount(notificationValue === filter.value, true);
					} else {
						this._handleAssociationFieldFilter(filter, associationTypeData, isIncludeOperator);
					}
				}
			} else if (filter.type === FIELD_TYPES.custom && (!shouldCheckAllCondition || !this.filterFailed)) {
				this._handleCustomFieldFilter(filter, modelProperties, isIncludeOperator);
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
			return customFields?.find(field => `cf_${field.name}` == `${condition}_${this.currentAccount.id}`)?.value;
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

	/**
	 * Handling notification data based on filters applied on changes list page
	 *
	 * @private
	 * @method _handleChangeNotification
	 */
	_handleChangeNotification({ notification_type, extra }) {
		const notificationData = extra;
		const modelChanges = notificationData.model_changes;
		const modelProperties = notificationData.model_properties;

		if (!isPresent(modelChanges)){
			return;
		}

		// If notification is for deleted change, we are checking for current change list view is deleted
		if (modelProperties.deleted
			&& NO_FILTER_VIEWS[0] != this.activeFilters.id && !this.changeIds.includes(notificationData.display_id)) {
			return;
		}

		const hasOnlyChangeUpdate = this.hasChangeModelUpdate(notification_type, modelChanges);
		if (!hasOnlyChangeUpdate || !this.checkAgentPrivilege(modelProperties, modelChanges)) {
			return;
		}

		if(this.changeIds.includes(notificationData.display_id)) {
			this.filterFailed = false;

		} else if(this.queryHash || this.advancedQueryHash) {
			this.filterFailed = false;
			this.matchedFilterCount = 0;

			// Applying change filters to notification data to ignore if the notification is not present in the current change list view
			if (this.isAdvancedFilterView) {
				if (this.advancedQueryHash?.all) {
					this._validateFiltersMatch(modelProperties, this.advancedQueryHash.all);
				}

				if (this.advancedQueryHash?.any) {
					this.matchedFilterCount = 0;
					this._validateFiltersMatch(modelProperties, this.advancedQueryHash.any, false);
				}

			} else {
				this._validateFiltersMatch(modelProperties, this.queryHash);
			}

			// this._matchAllFilters(this.queryHash, modelProperties);

			if(NO_FILTER_VIEWS.includes(this.activeFilters.id)) {
				this.filterFailed = !this.changeIds.includes(notificationData.display_id);
			}
		} else {
			this.filterFailed = true;
			if(NO_FILTER_VIEWS.includes(this.activeFilters.id)
				&& (CHANGE_NOTIFICATION_TYPES.changeUpdated.includes(notification_type) && this.changeIds.includes(notificationData.display_id))
			) {
				this.filterFailed = false;
			}
		}

		// updating the notification
		// this._updateChangeNotification(notification_type, notificationData);

		// created changes notification
		if(notification_type === CHANGE_NOTIFICATION_TYPES.changeCreated && !this.filterFailed ){
			this._updateNotificationList(this.createdChanges, notificationData, true);
		} else if(CHANGE_NOTIFICATION_TYPES.changeUpdated.includes(notification_type) && !this.filterFailed) {// change properties updated notification
			this._updateNotificationList(this.updatedChanges, notificationData, false);
		}
	}
	/**
	 * updating `createdChanges` and `updatedChanges` count
	 *
	 * @private
	 * @method updateChangeNotification
	 */
	_updateNotificationList(changeNotificationArray, notificationData, isCreateNotification) {

		const _updateNotificationArrayAndSendEvent = (changeNotificationArray, notificationData, isCreateNotification) => {
			const changeDisplayId = notificationData?.display_id;

			if (isCreateNotification) {
				changeNotificationArray.pushObject(changeDisplayId);
				sendEvent(this, 'changes::updated');
			} else {
				if (changeDisplayId && !changeNotificationArray.includes(changeDisplayId) && !this.createdChanges.includes(changeDisplayId)) {
					changeNotificationArray.pushObject(changeDisplayId);
					sendEvent(this, 'changes::updated');
				}
			}
		}

		if (this.hasSearchPlatformEnhancements) {
			/*
				Even though we will get the notification data, the change will not be available with the updated data in search service real time,
				since reindexing the updated data has some delay. Concern is already raised to the search service team to reduce the delay.

				Hence adding an approx delay of 7secs to show the auto refresh icon. 
			*/
			run.later(() => {
				_updateNotificationArrayAndSendEvent(changeNotificationArray, notificationData, isCreateNotification);
			}, this.currentAccount.listAutoRefreshDelay);
		} else {
			_updateNotificationArrayAndSendEvent(changeNotificationArray, notificationData, isCreateNotification);
		}
	}
}
