import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { action } from '@ember/object';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';

// Constants
import {
	DEFAULT_FILTERS_WITHOUT_ALTERATION,
	DEFAULT_FILTERS
} from 'freshservice/constants/ticket';

import {
	TICKET_NOTIFICATION_TYPES,
	FIELD_TYPES,
	AGENT_SCOPES,
	TICKET_CHANNELS,
	SECRET_GROUP_FEATURE,
	ALL_UNRESOLVED_STATUS
} from 'freshservice/constants/tickets/auto-refresh';

import { FILTER_DATE_OPTIONS } from 'freshservice/constants/tcpr/list/auto-refresh';

/**
 * @class SocketsBoardAutoRefreshRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Kanban Autorefresh
 * This has configuration mostly similar to ticket list right now.
 * In phase 2 we will add PCR and we will change the configurations generic at that time.
 */

export default class SocketsBoardAutoRefreshRtsService extends Service {

	/**
	 * Unique channel name for the tickets
	 */
	activeFilters;
	matchedFilterCount;
	anyFilterFailed = false;
	maxGroups       = 10;
	maxWorkspaces   = 10;
	userWorkspaces  = [];
	_socketActionsRts = null;

	@service currentUser;
	@service currentAccount;

	@tracked createdEntities  = A([]);
	@tracked updatedEntities  = A([]);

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

	initializeRTSConnection() {
		let options = this._rtsChannels;

		this._socketActionsRts = new SocketActionsRts(this, 'ticket_board');
		this._socketActionsRts.fetchRTSAccountInfo(options);
	}

	// For updating filter values on filter changes in the Ticket list page
	updateFilters(appliedFilters) {
		this.activeFilters = appliedFilters;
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
	 * @method resetEntityArrays
	 */
	@action
	resetEntityArrays() {
		this.createdEntities  = A([]);
		this.updatedEntities  = A([]);
	}

	/**
	 * @private
	 * @method resetAndUnsubscribeChannels
	 */
	_resetAndUnsubscribeChannels(shouldCloseSocket) {
		this.resetEntityArrays();
		this._socketActionsRts.unsubscribeChannels(shouldCloseSocket);
		delete this._socketActionsRts;
	}

	_autoRefreshMessageHandler(data) {
		let msg = JSON.parse(data.msg);
		let payload = JSON.parse(msg.payload);
		this._updateEntityNotifications(payload);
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
			// Due Tomo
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

	_dueByHandling(filter, notificationData, isDueBy) {
		let rangeEnum = [];
		const ndate		= new Date(notificationData);
		const dateRange	= (ndate - Date.now())/(60*60*1000);
		if(isDueBy) {
			rangeEnum = [...this._getDueByValue(dateRange)];
		} else {
			rangeEnum = [...this._getFrDueByValue(dateRange)];
		}

		if(rangeEnum.some(dueBy => filter.value.includes(dueBy))) {
			this.matchedFilterCount++;
		} else {
			this.anyFilterFailed = true;
		}
	}

	_createdAtFilterHandling(filter, notificationData) {
		const createdAt					= new Date(notificationData.created_at);
		const createdAtFilter		= filter.value;
		const createdAtTime			= ((Date.now() - createdAt) / 60000);
		const createdFilterTime	= (createdAtFilter - '');

		if (createdAtFilter == "-1") {
			//Handling 'any' filter in unsaved state
			this.matchedFilterCount++;
		} else if (!isNaN(createdAtFilter) && ( createdAtTime < createdFilterTime)) {
			this.matchedFilterCount++;
		} else if (createdAtFilter === DEFAULT_FILTERS.yesterday &&
			(createdAt < new Date(FILTER_DATE_OPTIONS.today)) &&
			(createdAt > new Date(FILTER_DATE_OPTIONS.yesterday)) ) {
			// Handling Yesterday created tickets
			this.matchedFilterCount++;
		} else if(createdAt > new Date(FILTER_DATE_OPTIONS[createdAtFilter]) ){
			// Handling this week, last week, this month, last month, last two months, last six months
			this.matchedFilterCount++;
		} else if (typeof createdAtFilter === 'object') { // Handling Date range selector
			/*****  This have impact on date range picker once it is integrated with Tickets filter we have to check this  ******/
			let startDate	= new Date(createdAtFilter.from);
			let endDate		= new Date(createdAtFilter.to);
			endDate.setDate(endDate.getDate()+1);
			if (createdAt >= startDate && createdAt < endDate) {
				this.matchedFilterCount++;
			}
		}
	}

	_statusFilterHandling(filter, notificationData) {
		let filterValue = filter.value;
		// If all-unresolved status selected in the filter we have to handle open and pending
		if(filterValue.includes('0')) {
			filterValue = [...filterValue, ...ALL_UNRESOLVED_STATUS];
		}

		if(!filterValue.includes(notificationData.status)) {
			this.anyFilterFailed = true;
		} else {
			this.matchedFilterCount++;
		}
	}

	_tagsFilterHandling(filter, notificationData) {
		const tagNames = notificationData.tag_names ? JSON.parse(notificationData.tag_names) : [];
		if(tagNames.length) {
			let selectedTags			= filter.value || [];
			let notificationTags	= [];
			let hasTags;
			// Splitting Tags name alone from tags object
			notificationTags.push(...tagNames.map((tag) => tag.name));
			// Checking if any tags are matching in the selected tags
			hasTags = selectedTags.some(tag => notificationTags.includes(tag));
			if(!hasTags) {
				this.anyFilterFailed = true;
			} else {
				this.matchedFilterCount++;
			}
		} else {
			this.anyFilterFailed = true;
		}
	}

	_requesterFilterHandling(filter, notificationData) {
		let requestersId = [];
		// Spliting requester id alone from requester object
		requestersId.push(...filter.value.map((req) => req.id));
		if(requestersId.includes(JSON.parse(notificationData.requester_id))) {
			this.matchedFilterCount++;
		} else {
			this.anyFilterFailed = true;
		}
	}

	_groupFilterHandling(filter, notificationData) {
		// Have to re-check this once after filter mygroup and unassigned group development completes
		let groupId = notificationData.group_id;
		let oldGroudId = notificationData.old_group_id;
		if(filter.value.includes(groupId) || filter.value.includes(oldGroudId)) {
			this.matchedFilterCount++;
		} else if(filter.value.includes('-1') && groupId === '') {
			// For handling unassigend groups in the filter
			this.matchedFilterCount++;
		} else if(filter.value.includes('0')
				&& (this.currentUser.groupsWithManageTicketPrivilege.includes(+groupId) || this.currentUser.groupsWithManageTicketPrivilege.includes(+oldGroudId) )) {
			// For handling my groups in the filter
			this.matchedFilterCount++;
		} else {
			this.anyFilterFailed = true;
		}
	}

	_departmentFilterHandling(filterData, notificationData) {
		if(this.isDepartmentSearchEnabled) {
			let departments = filterData.value.map(data => data.id.toString());
			if(departments.includes(notificationData)) {
				this.matchedFilterCount++;
			} else {
				this.anyFilterFailed = true;
			}
		} else {
			this._checkFilterMatches(filterData, notificationData)
		}
	}

	_categoryFilterHandling(filterData, notificationData) {
		if(notificationData) {
			this._checkFilterMatches(filterData, notificationData);
		} else {
			this.anyFilterFailed = true;
		}
	}

	_agentsFilterHandling(filterData, notificationData) {
		let agentId = notificationData.agent_id;
		let oldAgentId = notificationData.old_agent_id;

		// Handling unassinged value in the filter
		if( filterData.value.includes('-1') && agentId === '') {
			this.matchedFilterCount++;
		} else if(filterData.value.includes('0')
			&& (+agentId === this.currentUser.userId || +oldAgentId === this.currentUser.userId) ){
			// Handling 'Me' in agents filter as we are receving agent id as 0 for 'Me' from filter
			// so updating notification agent id as 0
			this.matchedFilterCount++;
		} else if(filterData.value.includes(agentId) || filterData.value.includes(oldAgentId)) {
			this.matchedFilterCount++;
		} else {
			this.anyFilterFailed = true;
		}
	}

	_workspaceFilterHandling(filterData, notificationData) {
		if(filterData.value == notificationData || (filterData.value == 1 && this.userWorkspaces.includes(+notificationData))) {
			this.matchedFilterCount++;
		} else {
			this.anyFilterFailed = true;
		}
	}

	/**
	 * Common method to check value is present in the applied filters
	 *
	 * @private
	 * @method checkFilterMatches
	 */

	_checkFilterMatches(filterData, notificationData) {
		if(filterData.value.includes(notificationData)) {
			this.matchedFilterCount++;
		} else {
			this.anyFilterFailed = true;
		}
	}

	/**
	 * Handling notification data based on filters applied on board page and updating createdEntities and updatedEntities count
	 *
	 * @private
	 * @method updateEntityNotifications
	 */
	_updateEntityNotifications({ notification_type, extra }) {
		let notificationData = JSON.parse(extra);

    //If same user action skip notifications
		if(this.currentUser.userId === +notificationData.actor_id) {
			return;
		}

		if (!this.currentAccount.isMultiWorkspaceMode) {
			if(this.currentUser.hasScope(AGENT_SCOPES.allTickets) && this.currentAccount.hasFeature(SECRET_GROUP_FEATURE)) {
				// Checking undefined for new ticket creation scenario
				let emptyOldGroup = notificationData.old_group_id === undefined || notificationData.old_group_id === '';
				let currentGroupIncludesSecretGroups = (notificationData.group_id && this.currentUser.unaccessibleSecretGroups.includes(Number(notificationData.group_id)));
				let oldGroupIncludesSecretGroups = this.currentUser.unaccessibleSecretGroups.includes(Number(notificationData.old_group_id));

				if(currentGroupIncludesSecretGroups && (emptyOldGroup || oldGroupIncludesSecretGroups)) {
					return;
				}
			}

			// Checking for correct user permission
			if(this.currentUser.hasScope(AGENT_SCOPES.groupTickets)){
				if(notificationData.group_id && !this.currentUser.groupsWithManageTicketPrivilege.includes(Number(notificationData.group_id))){
					return;
				}
			} else if(this.currentUser.hasScope(AGENT_SCOPES.assignedTickets)) {
				let currentUser = this.currentUser.userId.toString();
				if(notificationData.agent_id && !notificationData.agent_id.includes(currentUser)) {
					return;
				}
			}
		}

		// Skipping notification for task properties updates except Delete
		if(notificationData.model_changes?.length && notification_type === TICKET_NOTIFICATION_TYPES.ticketUpdated[3] ) {
			let taskData = JSON.parse(notificationData.model_changes);
			if(!taskData.deleted) {
				return;
			}
		}

		// Skipping notifications for deleted and spam ticket updates
		if((JSON.parse(notificationData.deleted) || JSON.parse(notificationData.spam))) {
			return;
		}

    if(this.activeFilters.queryHash) {
			// Applying ticket filters to notification data to ignore if the notification is not present in the current board view
			this.matchedFilterCount 	= 0;
			this.anyFilterFailed 		= false;
			let filters 				= this.activeFilters.queryHash;
			let defaultFieldsFilters 	= filters
				.filter( ticketFilter => ticketFilter.type === FIELD_TYPES.default)
				.filter( ticketFilter => ticketFilter.condition != DEFAULT_FILTERS.subCategory)
				.filter( ticketFilter => ticketFilter.condition != DEFAULT_FILTERS.itemCategory);

			filters.forEach( filter => {
				if(filter.type === FIELD_TYPES.default && !this.anyFilterFailed) {
					if(filter.condition === DEFAULT_FILTERS.dueBy){

						this._dueByHandling(filter, notificationData.due_by, true);

					} else if (filter.condition === DEFAULT_FILTERS.frDueBy) {

						this._dueByHandling(filter, notificationData.fr_due_by, false);

					} else if (filter.condition === DEFAULT_FILTERS.createdAt) {

						this._createdAtFilterHandling(filter, notificationData);

					} else if (filter.condition === DEFAULT_FILTERS.status) {

						this._statusFilterHandling(filter, notificationData);

					} else if (filter.condition === DEFAULT_FILTERS.tags) {

						this._tagsFilterHandling(filter, notificationData);

					} else if (filter.condition === DEFAULT_FILTERS.requesterId) {

						this._requesterFilterHandling(filter, notificationData);

					} else if(filter.condition === DEFAULT_FILTERS.groupId) {

						this._groupFilterHandling(filter, notificationData);

					} else if(filter.condition === DEFAULT_FILTERS.responderId) {

						this._agentsFilterHandling(filter, notificationData);

					} else if(filter.condition === DEFAULT_FILTERS.departmentId) {

						this._departmentFilterHandling(filter, notificationData['department_id_value']);

					} else if (filter.condition === DEFAULT_FILTERS.category) {

						this._categoryFilterHandling(filter, notificationData[filter.condition]);

					} else if (filter.condition === DEFAULT_FILTERS.workspaceId) {

						this._workspaceFilterHandling(filter, notificationData[filter.condition]);

					} else if(DEFAULT_FILTERS_WITHOUT_ALTERATION.includes(filter.condition)) {
						// Handling filters check for Priority, Urgancy, Impact, Source, Department etc,
						// as these filters we can check directly without any data modification
						this._checkFilterMatches(filter, notificationData[filter.condition]);
					}
				} else if(filter.type === FIELD_TYPES.custom){
					// THIS IS NOT HANDLED IN LEGACY APP AS CUSTOM FIELDS DATA IS NOT SHARED FROM CENTRAL
					// this._checkFilterMatches(filter, notificationData[filter.condition]);
				}
			});

			// Verifying filters count with notification data matched filters
			if(this.matchedFilterCount != defaultFieldsFilters.length) {
				this.anyFilterFailed = true;
			}

		} else {
			this.anyFilterFailed = true;
		}

		// created entity notification
		if(notification_type === TICKET_NOTIFICATION_TYPES.ticketCreated && !this.anyFilterFailed ){
			this.createdEntities.pushObject(notificationData.display_id);
		} else if(TICKET_NOTIFICATION_TYPES.ticketUpdated.includes(notification_type) && !this.anyFilterFailed) {
			// entity properties updated notification
			if(notificationData && notificationData.display_id && !this.updatedEntities.includes(notificationData.display_id) && !this.createdEntities.includes(notificationData.display_id)){
				this.updatedEntities.pushObject(notificationData.display_id);
			}
		}
	}
}
