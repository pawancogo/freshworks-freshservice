import moment from 'moment';
import Component from '@glimmer/component';

import { A } from '@ember/array';
import { later } from '@ember/runloop';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { pluralize } from 'ember-inflector';
import { storageFor } from 'ember-local-storage';
import { inject as service } from '@ember/service';
import { timeZoneMap } from 'freshservice/constants/date-time';
import {
	API_URLS,
	PEOPLE_VIEW,
	GANNT_STATUS,
	SUMMARY_VALUE,
	WLM_DATE_FORMATS,
	ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS,
	ENTITY_TYPE,
	DRAG_USER_MAPPING,
	SUNDAY
} from 'freshservice/constants/workload';
import { TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';

const SUBROW_HEIGHT = 50;
const MIN_SECTION_HEIGHT = 250;
const GANTT_TOP_START = 107;
const GANTT_CARD_ALIGN_OFFSET = 70;
const GANTT_CARD_WIDTH = 375;
const GANTT_MAX_CARD_HEIGHT = 550;
const GANTT_BAR_HEIGHT = 30
const BANNER_DIFF_HEIGHT = 41;

export default class ModuleWorkloadsSchedulerChartComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service moment;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service dhtmlxScheduler;
	@service('workload') workloadService;
	@service('agents-groups') agentsGroupsService;
	@storageFor('workload') workloadLocalStorage;
	@service('tasks') tasksService;

	@tracked filterCount = 0
	@tracked users = [];
	@tracked selectedUser = {};
	@tracked cellSelectedUser = {};
	@tracked hasPagination = false;
	@tracked totalUsers = 0;
	@tracked userList = [];
	@tracked entityChoices = [];
	@tracked startDate = '';
	@tracked endDate = '';
	@tracked entityFilters = '';
	@tracked manageAssignmentUser = '';
	@tracked initialized = false;
	@tracked filterView = PEOPLE_VIEW;
	@tracked effortView = ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS.effort_view;
	@tracked timelineDate = '';
	@tracked headerDate = '';
	@tracked showEditForm;
	@tracked summaryData;
	@tracked ganttOpenSection = '';
	@tracked emptyGanttSection = '';
	@tracked metricsOpenSection = '';
	@tracked cellClickData = {};
	@tracked cellSelectedUserId = null;
	@tracked ganttInfinityLoadContainer = '';
	@tracked isNavigationTrigger = false;
	@tracked isPeopleFilterApplied = false;
	@tracked showUnassignedItemSlider = false;
	@tracked showCellLevelSlider = false;
	@tracked currentActiveSection = '';

	currentGanttEntities = {};
	DEFAULT_DATE_NEXT = 7;
	canOpenSection = true;
	activeSections = A([]);
	ganttData = A([]);
	schedulerAttachedEvents = A([]);
	ganttMouseX = 0;
	canResize = false;
	latestDragEvent = {};
	draggedState = false;
	moveInitState = null;
	dragActiveSection = '';
	dragPreviousSection = A([]);
	get renderList() {
		// once filter applied
		if (this.userList.length) {
			return this.userList;
		}

		if (this.users.length) {
			// remove current user from user list
			let usersWithoutCurrentUser = this.users.filter((user) => this.currentUser.userId !== user.id);
			return this.args.model.page === 1 ? [this.currentUserForRenderList, ...usersWithoutCurrentUser] : usersWithoutCurrentUser;
		} else {
			return this.users;
		}
	}
	get isLoading() {
		return (this.fetchSummary.isRunning) && !this.isNavigationTrigger;
	}

	get currentUserForRenderList() {
		return {
			id: this.currentUser.userId,
			name: this.currentUser.userName,
			email: this.currentUser.userEmail,
			time_zone: this.currentUser.timeZone,
			avatar_url: this.currentUser.avatarUrl,
			business_calendar: this.currentUser.businessCalendar
		}
	}

	get defaultDate() {
		let date = this.moment.moment().startOf('week');
		return `${date.locale('en').format(WLM_DATE_FORMATS.date)},${date.add(this.DEFAULT_DATE_NEXT, 'days').locale('en').format(WLM_DATE_FORMATS.date)}`
	}

	get isAgentGroupsRunning() {
		if (this.currentUser.hasAbility('manage_group_members_workload')) {
			return this.agentsGroupsService.isRunning;
		}
		return false;
	}

	get prevMonthBeginningOfWeek() {
		return this.moment.moment().subtract(1, 'month').startOf('month').startOf('week');
	}

	get isPrevNavEnabled() {
		let currentCalendarStartDay = this.moment.moment(this.startDate).startOf('day');
		return !this.prevMonthBeginningOfWeek.startOf('day').isSame(currentCalendarStartDay);
	}

	get currentUserSummaryData() {
		return this.summaryData.find(data => data.user_id === this.currentActiveSection);
	}

	get hasToExpandFirstUserGantt() {
		return this.args.model.page === 1 && this.renderList.length && !this.isNavigationTrigger && !this.isPeopleFilterApplied;
	}

	get allowedEntitiesAsString() {
		return this.workloadService.allowedEntities.join(',');
	}

	constructor() {
		super(...arguments);
		this.fetchTaskFields.perform();
		this.dhtmlxScheduler.initiatePlugins();
		this.dhtmlxScheduler.setSchedulerConfigs();
		this.dhtmlxScheduler.setEventTrigger(this.triggerEntityEdit);
		this.setDefaultParams(this._validateQueryParams(this.args.model));
		let eventMapping = this.schedulerEventsMapping();
		/* eslint-disable no-unused-vars */
		for (let item in eventMapping) {
			this.schedulerAttachedEvents.push(this.dhtmlxScheduler.attachSchedulerEvent(item, eventMapping[item]));
		}
	}

	@task(function* () {
		/**
		 * fetching task fields in intial load of page to avoid fetching task fields in multiple places
		 */
		yield Promise.all([...MODULE_CONFIG.taskableFields.map(module => this.tasksService.loadTaskFormFields(module, true))]);
	}).drop() fetchTaskFields;

	willDestroy() {
		super.willDestroy(...arguments);
		this.schedulerAttachedEvents.forEach(schedulerEvent => {
			this.dhtmlxScheduler.detachSchedulerEvent(schedulerEvent);
		})
		this.deleteEvents();
		this.removeInfoInteraction();
		this.removeGanttEventTriggers();
	}

	/**
	 * Finds the user details from the list of users in the first page
	 * @param {String} userId - Id of the user that needs to be identified
	 * @return {Object} User information
	*/
	_findUserFromRenderedUsers(userId) {
		return this.renderList.find(user => user.id === +userId)
	}

	/**
	 * Constructs the reassignment payload specific to the module
	 * @param {Object} reassignmentPayload - {userId, type} User and module data
	 * @return {Object} returns object with the user payload.
	*/
	_constructReassignmentPayload(reassignmentPayload) {
		let { userId, type } = reassignmentPayload;
		let reassignPayload = {};
		if (type === ENTITY_TYPE.PROJECT_TASK) {
			reassignPayload = {
					owner_email: this._findUserFromRenderedUsers(userId).email
			};
		}
		else {
			reassignPayload[DRAG_USER_MAPPING[type]] = +userId;
		}
		return reassignPayload;
	}

	/**
	 * handles folder open/close
	 * @param {object} section current selected section
	 * @param {bool} isOpen state of the section open/close
	 * @return {null} bool allows the event to proceed with toggling
	*/
	handleFolderToggle = (section, isOpen) => {
		if (!this.canOpenSection) {
			return false;
		}
		if (section) {
			this.metricsOpenSection = '';
			if (!isOpen) {
				this.activeSections = [];
				this.deleteEvents(section);
			}
		}
		return true;
	}

	/**
	 * render the info card next to info icon
	 * @param {string} eventId Id of the gantt bar to hide
	 * @return {null}
	*/
	handleQuickInfo = (eventId) => {
		var infoNode = this.dhtmlxScheduler.schedulerInstance._quick_info_box;
		let { top } = document.querySelector(`[event_id='${eventId}']`).getBoundingClientRect();
		let topPosition = top - GANTT_TOP_START + window.scrollY;
		// When FS Banner is shown the gantt popup is not rendered near the gantt, so the position is re-calculated when FS banner is available
		if (document.querySelector('#fs-dynamic-banner')) topPosition -= BANNER_DIFF_HEIGHT;
		infoNode.style.top = `${topPosition}px`;
		// GANTT_CARD_ALIGN_OFFSET(70px) is the offset to align the card with the cursor
		infoNode.style.left = `${this.ganttMouseX - GANTT_CARD_ALIGN_OFFSET}px`;
		// GANTT_CARD_WIDTH(375px) is the width of the info section card
		if (this.ganttMouseX + GANTT_CARD_WIDTH > window.innerWidth) {
			infoNode.style.left = `${window.innerWidth - GANTT_CARD_ALIGN_OFFSET - GANTT_CARD_WIDTH}px`;
		}
		// GANTT_MAX_CARD_HEIGHT(500px) will be the min height of the card
		if (topPosition + GANTT_MAX_CARD_HEIGHT > window.innerHeight) {
			// GANTT_BAR_HEIGHT(30px) is the height of the bar gap
			infoNode.style.top = `${topPosition - GANTT_BAR_HEIGHT - document.querySelector('.dhx_cal_quick_info').clientHeight}px`;
		}

		// Below case handles and makes the quick info next to gantt bar, so while hovering it does not disappear when we move from gantt to quick info, this will only be needed when the quick info is placed on top of gantt bar.
		if (top > document.querySelector('.dhx_cal_quick_info').getBoundingClientRect().top) {
			let quickInfoPostion = +infoNode.style.top.replace('px', '');
			infoNode.style.top = `${quickInfoPostion + 1}px`;
		}
		infoNode.style.display = this.draggedState ? 'none' : 'block';
	}

	/**
	 * hides if the cursor is moved outside of quick info area
	 * @param {string} eventId Id of the gantt bar to see if the user is outside of the info icon
	 * @return {null}
	*/
	handleQuickInfoVisibility = (id, { target }) => {
		let isQIClass = false;
		if (target && (target.closest('.dhx_cal_event_line') || target.closest('.dhx_cal_quick_info'))) {
			isQIClass = true;
		}
		if (!id && !isQIClass) {
			this.dhtmlxScheduler.closeQuickInfo();
		}
	}

	/**
	 * handles when repaint occurs to the scheduler
	 * @return {}
	*/
	handleViewChange = () => {
		this.removeInfoInteraction();
		this.metricsOpenSection = document.querySelector(`[data-row-id='${this.constructTreeTimelineSectionId()}'`);
		this.addInfoInteraction();
	}

	/**
	 * Updates the timeline dates when a gantt bar is resized between weeks
	 * @param {Object} ganttData - Current gantt entity data
	*/
	updateCurrentView(ganttData) {
		this.dhtmlxScheduler.schedulerInstance.closeSection(ganttData.section_id);
		this.dhtmlxScheduler.setTimelineDates(this.startDate, this.endDate);
		this.updateTimelineDate(false);
		this.canResize = true;
		this.dhtmlxScheduler.schedulerInstance.openSection(ganttData.section_id);
		this.dhtmlxScheduler.plotEvents([ganttData]);
		this.renderEmptyGanttSection();
		later(this, () => {
			this.canResize = false;
		}, 1000);
	}

	/**
	 * Identifies whether start_date has been shifted or end_date has been shifted across weeks.
	 * If start_date/end_date is moved in left direction, it will be closer to end_date
	 * If start_date/end_date is moved in right directionn, it will be closer to start_date
	 * @param {Object} eventData - Gantt data
	 * @param {Number} Indicates whether the shift is to next or prev week.
	 * @return {Object} - {date, dayUpdateCount}
	 */
	getDifferenceBetweenDates(eventData, counter) {
		let timelineCompareDate = counter > 0 ? this.startDate : this.endDate;
		let startDifference = this.moment.moment(timelineCompareDate).diff(this.moment.moment(eventData.start_date), 'days');
		let endDifference = this.moment.moment(timelineCompareDate).diff(this.moment.moment(eventData.end_date), 'days');
		if (Math.abs(startDifference) < Math.abs(endDifference)) {
			return { date: 'start_date', dayUpdateCount: counter === 1 ? 0 : counter }
		}
		else {
			return { date: 'end_date', dayUpdateCount: counter === -1 ? 0 : counter }
		}
	}

	/**
	 * Handles Gantt resize to next/prev week
	 * @param {String} id - Event Id
	 * @param {Event} event - Pointer event
	*/
	handleGanttResize(id, event) {
		let targetDate = +this.dhtmlxScheduler.schedulerInstance.getActionData(event).date;
		let weekEndDate = +this.dhtmlxScheduler.schedulerInstance.date.add(this.dhtmlxScheduler.schedulerInstance.getState().max_date, -1, 'minute');
		let weekStartDate = +this.dhtmlxScheduler.schedulerInstance.date.add(this.dhtmlxScheduler.schedulerInstance.getState().min_date, 1, 'minute');
		if (targetDate > weekEndDate) {
			// Checks whether a gantt bar is dragged to the next week
			this.handleDragWeekNavigation(id, 1);
		}
		else if (targetDate < weekStartDate) {
			// Checks whether a gantt bar is dragged to the previous week
			this.dhtmlxScheduler.schedulerInstance.updateEvent(id);
			this.handleDragWeekNavigation(id, -1);
		}
	}

	/**
	 * Handles gantt bar move from one user to another user
	 * @param {Event} event - Pointer Event
	*/
	handleGanttMove(event) {
		let activeSection = this.dhtmlxScheduler.schedulerInstance.getActionData(event).section.toString();
		// The below condition opens the current section where the gantt bar is moved to allow the users to reassign
		if (!this.moveInitState) this.moveInitState = activeSection;
		this.dragActiveSection = activeSection.replace('_count', '');
		if (!activeSection.includes('_count')) {
			this.dhtmlxScheduler.openSection(activeSection);
			if (!this.dragPreviousSection.includes(this.dragActiveSection)) {
				this.dragPreviousSection.push(this.dragActiveSection);
			}
		}
	}

	/**
		*	Handles gantt bars dragging
		* @param {String} id - Event Id
		* @param {String} mode - Mode [resize, new, move]
		* @param {Event} eventData - Pointer event
	*/
	handleEventDrag = (id, mode, eventData) => {
		this.dhtmlxScheduler.scrollToEnds(id);
		this.dhtmlxScheduler.closeQuickInfo();
		if (mode === 'resize' && !this.canResize) {
			this.handleGanttResize(id, eventData);
		}
		else if (mode === 'move') {
			this.handleGanttMove(eventData);
		}
	}

	/**
	 * Updates the gantt plotting when dragged to next weel
	 * @param {String} id - Event Id
	 * @param {Integer} counter - Increments/ decrements dates per navigation
	*/
	handleDragWeekNavigation(id, counter) {
		this.toggleTimeline(counter, false);
		let { date, dayUpdateCount } = this.getDifferenceBetweenDates(this.dhtmlxScheduler.schedulerInstance.getEvent(id), counter);
		let ganttData = this.dhtmlxScheduler.schedulerInstance.getEvent(id);
		ganttData[date] = this.moment.moment(ganttData[date]).add(dayUpdateCount, 'day');
		this.updateCurrentView(ganttData);
		this.constructDraggedEventPayload(ganttData, (counter < 0 && this.getTimelineShiftDelta() !== 0) ? counter : 0, counter);
		this.increaseSectionHeight();
		this.scrollIntoOpenDraggedSection(ganttData.section_id);
	}

	/**
	 * Scrolls to the particular view when the gantt bars are dragged to the next week or previous week
	 * @param {String} sectionId - Section Id to where the scroll should happen
	*/
	scrollIntoOpenDraggedSection(sectionId) {
		let draggedPosition = document.querySelector(`[data-row-id="${sectionId}"]`);
		draggedPosition.scrollIntoView({ behavior: "smooth", block: "end", inline: "nearest" });
	}

	/**
	 * Handles when the drag is completed for the gantt bars
	 * @param {String} id - Event Id
	 * @param {String} mode - Mode of the gantt event [reize, move]
	*/
	handleDragEnd = (id, mode) => {
		let updatedEvent = this.dhtmlxScheduler.schedulerInstance.getEvent(id);
		this.constructDraggedEventPayload(updatedEvent, 0, null, mode, this.moveInitState);
		this.dhtmlxScheduler.plotEvents([updatedEvent]);
		this.metricsOpenSection = document.querySelector(`[data-row-id='${this.constructTreeTimelineSectionId()}'`);
		this.removeInfoInteraction();
		this.moveInitState = '';

	}


	/**
	 * handles opening the edit assignments on event click
	 * @return {}
	*/
	handleEventClick = (eventId) => {
		let targetId = eventId.replace('child_', '');
		let cardInfo = this.currentGanttEntities[targetId];
		cardInfo.timezone = this.getCurrentTimeZone();
		this.showEditForm = cardInfo;
	}

	/**
	 * The dhtmlx scheduler does not support time zone it plots the timezone based on the user's browser time, so in the scheduler we have modified the timeline plotting logic to adjust based on the current User's timezone. So for example if the current user timezone is Melbourne and the browser time is from Chennai, the scheduler will start the time one day ahead, but it would have to converted to the users timezone, This method will get the actual shift difference between these two time
	 * @return {Integer} Difference in the timeline plotting
	*/
	getTimelineShiftDelta() {
		return moment(this.startDate).diff(moment(this.dhtmlxScheduler.minDate), 'days')
	}

	/**
	 * Constructs the update payload for gantt bar update
	 * @param {Object} updatedEvent - Updated event information
	 * @param {boolean} weekShift [left=true] - Flag to check start_date update
	 * @param {boolean} counter [right=true] - Flag to check end_date update
	 * @param {string} mode  - Gantt current mode [resize, move]
	*/
	constructDraggedEventPayload(updatedEvent, weekShift = 0, counter, mode = 'resize', initialPosition) {
		let updatedPayload = {};
		let userName;
		if (updatedEvent.start_date === this.latestDragEvent.start_date && updatedEvent.end_date === this.latestDragEvent.end_date) {
			this.handleEventClick(updatedEvent.id);
			return;
		}
		if (mode === 'move') {
			updatedPayload = { ...this._constructReassignmentPayload({ userId: this.dragActiveSection, type: updatedEvent.type }) };
			userName = this._findUserFromRenderedUsers(this.dragActiveSection)?.name;
		}
		this.draggedState = true;
		this.removeInfoInteraction();
		let startDateKey = updatedEvent.type === 'project_task' ? 'start_date' : 'planned_start_date';
		let endDateKey = updatedEvent.type === 'project_task' ? 'due_by' : 'planned_end_date';
		if (!this.moment.moment(updatedEvent.start_date).isSame(this.moment.moment(this.latestDragEvent.start_date))) {

			// counter && counter < 0 && weekShift === 0 - true => Indicates the bar was dragged within the week, in that case we will convert it to the current user's time and will plot it.
			// counter && counter < 0 && weekShift === 0 - false => Indicates the bar was dragged between weeks and in that case we will have to bring in the timezone difference calculation.
			updatedPayload[startDateKey] = (counter && counter < 0 && weekShift === 0) ? this.moment.moment(updatedEvent['start_date']) : this.moment.moment(updatedEvent['start_date']).add(this.getTimelineShiftDelta(), 'days').add(this.workloadService.getZoneDifferenceInMinutes(), 'minutes');
			updatedEvent.start_date = this.dhtmlxScheduler.schedulerInstance.date.day_start(updatedEvent.start_date);
		}
		if (!this.moment.moment(updatedEvent.end_date).isSame(this.moment.moment(this.latestDragEvent.end_date))) {

			// counter && counter < 0 - true => Indicates the bar was dragged within the week, in that case we will convert it to the current user's time and will plot it.
			// counter && counter < 0 - false => Indicates the bar was dragged between weeks and in that case we will have to bring in the timezone difference calculation.
			updatedPayload[endDateKey] = (counter && counter < 0) ? this.moment.moment(updatedEvent['end_date']) : this.moment.moment(updatedEvent['end_date']).add(this.getTimelineShiftDelta(), 'days').add(weekShift, 'days').add(this.workloadService.getZoneDifferenceInMinutes(), 'minutes');

			// For dragging the end date we need to manually decrement one day while plotting.
			if (counter) {
				updatedPayload[endDateKey] = updatedPayload[endDateKey].subtract(1, 'days');
			}
			else {
				updatedEvent.end_date = this.dhtmlxScheduler.schedulerInstance.date.day_start(this.dhtmlxScheduler.schedulerInstance.date.add(updatedEvent.end_date, 1, 'day'));
			}
		}
		if (updatedEvent.type === 'project_task') {
			updatedPayload['skip_resource_calendar_sync'] = true;
			updatedPayload['issue_id'] = updatedEvent.display_id;
			updatedPayload['project_key'] = updatedEvent.key.split('-')[0];
			updatedPayload['issue'] = Object.assign({}, updatedPayload);
			this.workloadService.handleDraggedEventUpdates({ url: 'freshrelease/settings/update-issue', updatedPayload, updatedEvent, latestDragEvent: this.latestDragEvent, initialPosition, userName, mode });
		}
		else {
			updatedPayload['sync_wlm'] = false;
			let url = `${pluralize(updatedEvent.type)}/${updatedEvent.display_id}`;
			if (updatedEvent.type === 'task') {
				url = `${TASK_TYPE_MAPPING[updatedEvent.taskable_type]}/${updatedEvent.taskable_display_id}/${url}`
			}
			this.workloadService.handleDraggedEventUpdates({ url, updatedPayload, updatedEvent, latestDragEvent: this.latestDragEvent, initialPosition, userName, mode });
		}
	}

	/**
	 * closes previously opened section and opens current section
	 * @param {string} index current selected section id
	 * @param {object} section section details
	 * @return {null}
	*/
	handleYScaleToggle = (index, section, event) => {
		if (section.open) {
			this.closeOpenSections();
			this.currentActiveSection = section.key;
			this.ganttOpenSection = document.querySelector(`[data-section-id="${this.constructTreeTimelineSectionId()}`);
			this.loadGanttForSelectedUser({ userIds: section.key, isFirstTime: true });
			this.activeSections.push(section.key);
			this.setCurrentUserDetails(this.currentActiveSection);
		}
		else {
			this.activeSections = this.activeSections.filter(id => id !== section.key);
			let section = this.dhtmlxScheduler.schedulerInstance.getSection(this.constructTreeTimelineSectionId());
			section.height = MIN_SECTION_HEIGHT;
			// clear current active section
			this.currentActiveSection = '';
			this.dhtmlxScheduler.schedulerInstance.render();
		}
	}

	/**
	 * closes the previously open sections
	 * @param {}
	 * @return {}
	*/
	closeOpenSections() {
		this.removeInfoInteraction();
		this.removeGanttEventTriggers();
		this.activeSections.map(section => {
			this.dhtmlxScheduler.closeSection(section)
		});
		this.activeSections = [];
		this.workloadService.clearEntityPaginatedLoadTracker();
	}

	/**
	 * removes the gantt bars from the current open section
	 * @param {}
	 * @return {}
	*/
	deleteEvents() {
		this.dhtmlxScheduler.schedulerInstance.clearAll();
	}
	/**
	 * removes info mouseenter listener
	 * @param {}
	 * @return {}
	*/
	removeInfoInteraction() {
		let ganttIcons = document.querySelectorAll('.gantt-status');
		ganttIcons.forEach(ganttItem => {
			ganttItem.removeEventListener('mouseenter', this.ganttInfoHandler);
		})
	}
	/**
	 * removes info gantt trigger listeners
	 * @param {}
	 * @return {}
	*/
	removeGanttEventTriggers() {
		let ganttTriggers = document.querySelectorAll('.gantt-edit-trigger');
		ganttTriggers.forEach(ganttTrigger => {
			ganttTrigger.removeEventListener('click', this.triggerEntityEdit);
		})
	}
	/**
	 * binds mouse enter for info icon
	 * @param {}
	 * @return {}
	*/
	addInfoInteraction() {
		let ganttIcons = document.querySelectorAll('.gantt-status');
		ganttIcons.forEach(ganttItem => {
			ganttItem.addEventListener('mouseenter', this.ganttInfoHandler);
		})
	}
	/**
	 * checks the validity of the query params and proceeds or defaults the params
	 * @param {bool} validity state of the params
	 * @return {null}
	*/
	setDefaultParams(validParams) {
		if (!validParams) {
			this.args.resetFilter({
				queryParams: { ...ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS, entity_filters: this.allowedEntitiesAsString, date: this.defaultDate },
				user_ids: null,
				group_ids: null,
				project_ids: null,
			});
			this.setParamsToState({ ...ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS, entity_filters: this.allowedEntitiesAsString, date: this.defaultDate }, false);
			this.workloadService.updateSelectedEntityTypes(this.allowedEntitiesAsString.split(','));
		}
		else {
			let queryParams = this.args.model;
			this.setParamsToState(queryParams, true);
			this.workloadService.updateSelectedEntityTypes(this.checkEntityFilters().split(','));
		}
	}
	/**
	 * updates the current state with passed valid params
	 * @param {object} queryParams workload query params
	 * @return {null}
	*/
	setParamsToState(queryParams, doReset) {
		this.effortView = queryParams.effort_view;
		let date = queryParams.date;

		this.startDate = this.getValidStartDate(date).locale('en').format(WLM_DATE_FORMATS.date);
		this.endDate = this.moment.moment(this.dhtmlxScheduler.addDate(this.startDate, 1, this.args.currentView)).locale('en').format(WLM_DATE_FORMATS.date);
		date = `${this.startDate},${this.endDate}`;

		if (doReset) {
			this.args.resetFilter({ queryParams: { date } });
		}
	}

	getValidStartDate(date) {
		let startDate = date?.split(',')[0];
		let currentDate = this.moment.moment();
		// date input is invalid
		if (!this.moment.moment(startDate).isValid()) {
			return currentDate.startOf('week');
		}
		let startDateAsMoment = this.moment.moment(startDate);
		// input start date is future date from current date or fall between previous month beginning of the week
		if (startDateAsMoment.diff(currentDate) > 0 || startDateAsMoment.isBetween(this.prevMonthBeginningOfWeek.clone().subtract(1, 'day'), currentDate.clone().add(1, 'day'))) {
			return moment(startDate).locale('en').format(WLM_DATE_FORMATS.dayName) === SUNDAY ? moment(startDate) : startDateAsMoment.startOf('week');
		}
		else {
			// start date out side of previous month first week
			this.flashMessages.danger(this.intl.t('fs.workload.gantt.previous_month_data_limit_error'));
			return this.prevMonthBeginningOfWeek;
		}
	}
	/**
	 * sets the timeline week range
	 * @param {}
	 * @return {null}
	*/
	updateTimelineDate(shouldCloseSections = true) {
		let minDate = this.dhtmlxScheduler.minDate;
		let timelineStartDate = this.moment.moment(minDate);
		minDate = this.moment.moment(minDate).locale('en').format(WLM_DATE_FORMATS.schedulerHeader);
		let maxDate = this.dhtmlxScheduler.maxDate;
		// goto next week, will be made configurable once additional view (month,year) also comes in
		maxDate = this.dhtmlxScheduler.addDate(maxDate, -1, 'day');
		let timelinEndDate = this.moment.moment(maxDate);
		maxDate = this.moment.moment(maxDate).locale('en').format(WLM_DATE_FORMATS.schedulerHeader);
		this.headerDate = `${minDate} - ${maxDate}`;

		if (timelineStartDate.get('month') !== timelinEndDate.get('month')) {
			this.timelineDate = `${timelineStartDate.locale('en').format('MMM')} - ${timelinEndDate.locale('en').format('MMM YYYY')}`
		} else {
			this.timelineDate = timelineStartDate.locale('en').format('MMM YYYY');
		}
		shouldCloseSections && this.closeOpenSections();
	}
	/**
	 * fetches the summary data of the current view
	 * @param {date} startDate start date of the timeline view
	 * @param {date} endDate end date of the timeline view
	 * @param {[]} userIds list of users to render in the timeline
	 * @param {string} entities list of entity data to fetch
	 * @return {promise} request of allocation data
	*/
	fetchSummaryData(startDate, endDate, userIds, entities) {
		if (!entities) {
			entities = this.allowedEntitiesAsString;
		}
		this.closeOpenSections();
		if (this.currentUser.isAssumedUser) {
			entities = entities.replace('project_task', '');
		}
		return this.fetch.request(`${API_URLS['WORKLOAD_ALLOCATION']}?period=${startDate},${endDate}&user_ids=${userIds}&entity_type=${entities}`, {
			method: 'GET'
		})
	}
	/**	`
	 * resets the query params to default
	 * @param {}
	 * @return {}
	*/
	queryFallback() {
		this.args.resetFilter({ queryParams: { ...ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS, entity_filters: this.allowedEntitiesAsString, group_ids: null, project_ids: null, user_ids: null, date: this.defaultDate } });
	}
	/**
	 * checks the validity of the entity filters
	 * @param {}
	 * @return {string} entities separated by (,) comma
	*/
	checkEntityFilters() {
		let { entity_filters } = this.args.model;
		if (!this.entityFilters.length && entity_filters) {
			return entity_filters;
		}
		return this.entityFilters;
	}

	/**
	 * provides a mapping for the scheduler events
	 * @param {}
	 * @return {object} scheduler event handlers
	*/
	schedulerEventsMapping() {
		return {
			onClick: (id) => {
				this.handleEventClick(id);
				return false;
			},
			onEmptyClick: (date, event) => {
				this.canOpenSection = true;
				if (this.draggedState) {
					this.refreshMatrixData();
					this.draggedState = false;
				}
				event.path && event.path.forEach(item => {
					if (item.className && item.className.includes('wlm-cell-template-wrapper')) {
						this.canOpenSection = false;
					}
				})
				return true;
			},
			onCellClick: (xIndex, yIndex, cellDate, yValue, e) => {
				if (!e.target.classList.contains("wlm-cell-template") && !e.target.closest('div').classList.contains("wlm-cell-template")) { return false; }
				let currentUser = e.target.closest('div.dhx_matrix_line').getAttribute('data-section-id');
				this.canOpenSection = true;
				let cellValues = e.target.classList.contains("wlm-cell-template") ? e.target : e.target.closest('div');
				let currentTimeZone = this.getCurrentTimeZone(currentUser);
				this.workloadService.updateAppliedEntities(this.checkEntityFilters().split(','));
				this.workloadService.clearEntityPaginatedLoadTracker();
				this.cellClickData = {
					workItemDate: this.moment.moment(cellDate).format('D MMMM YYYY'),
					cellData: [...cellValues.children].map(item => item.textContent),
					sliderStatus: this.dhtmlxScheduler.getCellValue(this.summaryData, this.effortView, cellDate, currentUser),
					period: `${moment(cellDate).tz(currentTimeZone).startOf('day').locale('en').toISOString()},${moment(cellDate).tz(currentTimeZone).endOf('day').locale('en').toISOString()}`,
					effortType: this.effortView
				}
				this.showEditForm = null;
				this.toggleCellLevelSlider(currentUser);
				return false;
			},
			onYScaleClick: this.handleYScaleToggle,
			onBeforeFolderToggle: this.handleFolderToggle,
			onQuickInfo: this.handleQuickInfo,
			onMouseMove: this.handleQuickInfoVisibility,
			onViewChange: this.handleViewChange,
			onSchedulerResize: this.handleViewChange,
			onEventDrag: this.handleEventDrag,
			onBeforeDrag: (id) => {
				this.latestDragEvent = Object.assign({}, this.dhtmlxScheduler.schedulerInstance.getEvent(id));
				if (!id) return true;
				return !this.dhtmlxScheduler.schedulerInstance.getEvent(id).readonly // makes events readonly based on the privilege;
			},
			onBeforeEventChanged: (ev, e, is_new, original) => { this.latestDragEvent = original; return true },
			onDragEnd: this.handleDragEnd,
			onDblClick: () => { return false }
		}
	}
	/**
	 * checks the allocations for all the users in the list
	 * @param {object} allocationResponse
	 * @return {object}
	*/
	validateResponse(allocationResponse) {
		if (('user_allocations' in allocationResponse) && allocationResponse.user_allocations.length === 0) {
			this.renderList.map(user => allocationResponse.user_allocations.push(
				{
					'user_id': user.id, 'allocations': []
				}
			))
		}
		return allocationResponse;
	}

	/**
	 * ids from array
	 * @param {[]} list
	 * @return {string} list of comma separated ids
	*/
	getIds(list) {
		return list.map(item => item.id).join(',');
	}

	/**
	 * fetches the gantt info data and opens quick info
	 * @param {PointerEvent} e
	 * @return {}
	*/
	ganttInfoHandler = (e) => {
		let { eventId } = e.target.dataset;
		let cardInfo = this.currentGanttEntities[eventId.replace('child_', '')];
		cardInfo.timezone = this.getCurrentTimeZone();
		this.ganttMouseX = e.clientX;
		later(() => {
			this.dhtmlxScheduler.openQuickInfo(eventId, cardInfo);
		}, 600);
	}
	/**
	 * map project tasks to the default format
	 * @param {object} entity
	 * @return {object} formatted entity data
	*/
	handleProjectTasks(entity) {
		entity.planned_start_date = entity.start_date;
		entity.planned_end_date = entity.due_by;
		entity.status = entity.status_id;
		entity.human_display_id = entity.key;
		entity.planned_effort = entity.effort;
		return entity;
	}
	/**
	 * provides gantt bar template
	 * @param {string} type type of the entity
	 * @param {[]} entityData list of entitites
	 * @param {string} currentUser opened section
	 * @return {html} gantt bar template
	*/
	getGanttTemplate = (type, entity, currentUser) => {
		if (type === ENTITY_TYPE.PROJECT_TASK) {
			entity = this.handleProjectTasks(entity);
		}
		this.currentGanttEntities[`${entity.id}_${type}`] = this.constructGanttPayload(entity, type);
		return this.dhtmlxScheduler.ganttTemplate(
			{
				entity,
				currentUser,
				type,
				timezone: this.getCurrentTimeZone()
			});
	}
	/**
	 * get current user timezone
	 * @param {}
	 * @return {string} timezone of the user
	*/
	getCurrentTimeZone = (currentUser) => {
		let userId = currentUser ? +currentUser : +this.currentActiveSection;
		let currentUserFromRenderList = this._findUserFromRenderedUsers(userId);
		return currentUserFromRenderList && timeZoneMap[currentUserFromRenderList.time_zone]
	}
	/**
	 * handles timeline start day
	 * @param {string} day
	 * @return {string}
	*/
	getTimelineStartDate(day, date) {
		switch (day) {
			case 'Mon':
				date = date.add(-1, 'days')
				break;
			case 'Sat':
				date = date.add(1, 'days')
				break;
		}
		return date;
	}
	/**
	 * constructs the gantt payload
	 * @param {object} entity current viewing entity
	 * @param {string} type module type of the entity
	 * @return {object}
	*/
	constructGanttPayload = (entity, type) => {
		let statusCategory = entity.status_category in GANNT_STATUS ? GANNT_STATUS[entity.status_category] : entity.status_category;
		let currentTimeZone = this.getCurrentTimeZone();
		let entityId = entity.human_display_id?.split('-')[1];
		entityId = entity.type === 'project_task' ? entity.id : entityId;
		return {
			status: entity.status,
			statusCategory,
			statusName: entity.status_name,
			type,
			title: entity.subject ? entity.subject : entity.title,
			id: entityId,
			plannedStartDate: entity.planned_start_date ? moment(entity.planned_start_date).tz(currentTimeZone).locale('en').format(WLM_DATE_FORMATS.date) : entity.planned_start_date,
			plannedEndDate: entity.planned_end_date ? moment(entity.planned_end_date).tz(currentTimeZone).locale('en').format(WLM_DATE_FORMATS.date) : entity.planned_end_date,
			humanDisplayId: entity.human_display_id,
			plannedEffort: entity.planned_effort,
			actualPlanStart: entity.actualPlanStart,
			actualPlanEnd: entity.actualPlanEnd,
			isEditable: entity.is_editable,
			displayId: entityId,
			entityName: type,
			taskableDisplayId: entity.taskable_display_id,
			taskableType: entity.taskable_type,
			workspaceId: entity.workspace_id
		}
	}
	/**
	 * constructs gantt bar data
	 * @param {[]} ganttDataList list of gantt items
	 * @param {string} currentUser user id
	 * @return {null}
	*/
	constructGanttBarData = (ganttDataList, currentUser) => {
		this.dhtmlxScheduler.setTimelineDates(this.startDate, this.endDate);
		ganttDataList.forEach(data => {
			let { type } = data;
			let ganttTemplate = this.getGanttTemplate(type, data, currentUser);
			this.ganttData.push(ganttTemplate);
		})
		this.dhtmlxScheduler.setSchedulerEvent(this.currentGanttEntities);
		this.dhtmlxScheduler.plotEvents(this.ganttData);
		this.increaseSectionHeight();
		this.removeInfoInteraction();
		this.updateInfiniteLoaderContainer();
		this.addInfoInteraction();
		this.ganttData = [];
	}

	/**
	 * increases the height of the section after plotting the events and renders the timeline for the changes to be effective
	 * @param {}
	 * @return {}
	*/
	increaseSectionHeight() {
		let timeline = this.dhtmlxScheduler.getSchedulerTimeline();
		let events = timeline.selectEvents({
			section: this.constructTreeTimelineSectionId(),
		});
		let section = this.dhtmlxScheduler.schedulerInstance.getSection(this.constructTreeTimelineSectionId());
		if (section) {
			section.height = Math.max(SUBROW_HEIGHT * events.length + 1, MIN_SECTION_HEIGHT);
			// adding value (15) offset height
			section.height += 15;
			this.dhtmlxScheduler.schedulerInstance.render();
		}
	}

	renderGanttForCurrentActiveSection() {
		if (!this.currentActiveSection)
			return;

		// clear current gantt data
		this.deleteEvents();
		// add currentActiveSection to active sections
		this.activeSections.push(this.currentActiveSection);
		// open the active section again
		this.dhtmlxScheduler.openSection(this.currentActiveSection);
		// enable gantt loader
		this.ganttOpenSection = document.querySelector(`[data-section-id="${this.constructTreeTimelineSectionId()}`);
		this.loadGanttForSelectedUser({ userIds: this.currentActiveSection, isFirstTime: true });
	}

	loadGanttForSelectedUser(options) {
		if (this.workloadService.hasEntities) {
			if (options.isFirstTime) {
				// update entity tracker
				let entitiesList = this.checkEntityFilters().split(',');
				entitiesList = entitiesList && entitiesList.toString().length ? entitiesList : this.workloadService.allowedEntities;
				this.workloadService.updateAppliedEntities(entitiesList);
			}

			let fetchedEntites = this.workloadService.loadConcurrentEntities({
				user_ids: options.userIds,
				period: `${moment(this.startDate).tz(this.getCurrentTimeZone()).subtract(1, 'days').locale('en').format(WLM_DATE_FORMATS.date)},${moment(this.endDate).tz(this.getCurrentTimeZone()).add(1, 'days').locale('en').format(WLM_DATE_FORMATS.date)}`
			});
			this.handleFetchedEntities(fetchedEntites, options.isFirstTime);
		}
		else {
			this.emptyGanttSection = document.querySelector(`[data-section-id='${this.constructTreeTimelineSectionId()}'`);
			this.ganttOpenSection = '';
			this.metricsOpenSection = document.querySelector(`[data-row-id='${this.constructTreeTimelineSectionId()}'`);
		}
	}

	/**
	 * validates passed params
	 * @param {object} queryParams current passed params
	 * @return {bool} validity of params
	*/
	_validateQueryParams(queryParams) {
		return this._checkEffortView(queryParams) && this._checkEntityFilter(queryParams);
	}
	/**
	 * validates effort params
	 * @param {object} params current passed params
	 * @return {bool} validity of effort params
	*/
	_checkEffortView({ effort_view }) {
		return effort_view && Object.values(SUMMARY_VALUE).includes(effort_view);
	}

	/**
	 * updates selectedUser info
	 * @param {object} params current passed params
	 * @return {bool} validity of effort params
	*/
	setCurrentUserDetails(userId, isGantt = true) {
		let currentUser = this._findUserFromRenderedUsers(userId);
		isGantt ? (this.selectedUser = currentUser) : (this.cellSelectedUser = currentUser);
	}

	/**
	 * updates the infinite loader container section
	 * @param {}
	 * @return {}
	*/
	updateInfiniteLoaderContainer() {
		this.ganttInfinityLoadContainer = document.querySelector(`[data-section-id='${this.constructTreeTimelineSectionId()}'`);
	}

	/**
	 * constructs section Id for tree timeline
	 * @param {}
	 * @return {string} sectionId
	*/
	constructTreeTimelineSectionId = () => {
		return `${this.currentActiveSection}_count`;
	}

	/**
	 * validates entity params
	 * @param {object} params current passed params
	 * @return {bool} validity of entity params
	*/
	_checkEntityFilter({ entity_filters }) {
		return entity_filters && (entity_filters.split(',').every(item => this.workloadService.allowedEntities.includes(item)));
	}

	/**
	 * Show empty section if there are no events to display
	*/
	renderEmptyGanttSection() {
		if (!document.querySelectorAll('[data-quick-info="wlm-gantt-info"]').length) {
			this.emptyGanttSection = document.querySelector(`[data-section-id='${this.constructTreeTimelineSectionId()}'`);
		}
	}

	@task(function* () {
		let summaryAllocationResponse = { "user_allocations": [] };
		if (this.allowedEntitiesAsString) {
			summaryAllocationResponse = yield this.fetchSummaryData(this.startDate, this.endDate, this.getIds(this.renderList), this.checkEntityFilters()).catch((e) => {
				this.flashMessages.danger(this.intl.t('fs.workload.people_filter.allocation_error'), e);
				return { "user_allocations": [] };
			});
		}
		summaryAllocationResponse = this.validateResponse(summaryAllocationResponse);
		this.summaryData = summaryAllocationResponse.user_allocations;
		this.setGanttInstance();
	}).restartable() fetchSummary;

	@action
	setGanttInstance() {
		const elements = this.dhtmlxScheduler.constructYSectionElements(this.renderList);
		this.dhtmlxScheduler.createSchedulerTimelineView(this.dhtmlxScheduler.getDefaultConfig(elements));
		this.dhtmlxScheduler.timelineScaleDate();
		this.dhtmlxScheduler.timelineCellValue(this.summaryData, this.effortView, this.renderList);
		this.dhtmlxScheduler.constructFilterTemplate(
			this.args.model,
			this.totalUsers,
			this.filterCount,
			this.userList
		);
		if (document.getElementById('scheduler_container')) {
			let timelineStartDate = this.getTimelineStartDate(this.moment.moment(this.startDate).locale('en').format(WLM_DATE_FORMATS.dayName), this.moment.moment(this.startDate).locale('en'));
			this.dhtmlxScheduler.initializeScheduler("scheduler_container", timelineStartDate.format(), "timeline");
			this.dhtmlxScheduler.renderScheduler();
			this.updateTimelineDate();
			this.dhtmlxScheduler.timelineChildrenEventTemplates();
			if (this.hasToExpandFirstUserGantt) {
				this.dhtmlxScheduler.openSection(this.renderList[0].id);
				this.handleYScaleToggle(this.renderList[0].id,
					{ key: this.renderList[0].id, open: true });
			}
		}
	}
	@action
	async todayHandler() {
		if (this.dhtmlxScheduler.schedulerInstance) {
			this.ganttData = [];
			this.currentActiveSection = '';
			let startOfWeek = this.moment.moment().locale('en').startOf('week');
			this.startDate = this.moment.moment(startOfWeek).locale('en').format(WLM_DATE_FORMATS.date);
			this.endDate = this.moment.moment(this.dhtmlxScheduler.addDate(this.startDate, 1, this.args.currentView)).locale('en').format(WLM_DATE_FORMATS.date);
			let date = `${this.startDate},${this.endDate}`;
			await this.fetchSummary.perform();
			this.args.resetFilter({ queryParams: { date } });
			this.closeOpenSections();
			this.renderGanttForCurrentActiveSection();
		}
	}

	@action
	updateActiveSection() {
		this.showEditForm = null;
		if (this.currentActiveSection) {
			this.closeOpenSections();
			this.dhtmlxScheduler.openSection(this.currentActiveSection);
		}
	}
	@action
	async toggleTimeline(counter, shouldLoadData = true) {
		if (this.dhtmlxScheduler.schedulerInstance) {
			this.isNavigationTrigger = true;
			let state = this.dhtmlxScheduler.schedulerState;
			let start = this.dhtmlxScheduler.addDate(state.date, counter, this.args.currentView);
			this.startDate = this.moment.moment(start).locale('en').format(WLM_DATE_FORMATS.date);
			let end = this.dhtmlxScheduler.addDate(start, 1, this.args.currentView);
			this.endDate = this.moment.moment(end).locale('en').format(WLM_DATE_FORMATS.date);
			this.dhtmlxScheduler.setSchedulerCurrentView(start, state.mode);
			let date = `${this.startDate},${this.endDate}`;
			if (shouldLoadData) {
				this.ganttData = [];
				this.closeOpenSections();
				await this.fetchSummary.perform();
				this.renderGanttForCurrentActiveSection();
			}
			this.args.resetFilter({ queryParams: { date } });
		}
	}

	@action
	updateHasPagination(hasPagination) {
		this.hasPagination = hasPagination;
	}
	@action
	changeSummaryView(view) {
		// this will not refetch allocation data, if switch between available_hours and  available_hours_percent
		let hasAvailableHourViewChanges = !(this.workloadService.isAvailableHoursViewSelected(this.effortView) && this.workloadService.isAvailableHoursViewSelected(view.value));
		let isEntityFilterApplied = this.workloadService.allowedEntities.length !== this.workloadService.selectedEntityTypes.length;
		this.effortView = view.value;
		// update effortView to the local store
		this.workloadLocalStorage.set('effortView', view.value);
		this.args.resetFilter({
			queryParams: {
				effort_view: this.effortView
			}
		});
		if (this.dhtmlxScheduler.schedulerInstance) {
			this.removeInfoInteraction();
			this.dhtmlxScheduler.timelineCellValue(this.summaryData, this.effortView, this.renderList);
			this.dhtmlxScheduler.renderScheduler();
			this.metricsOpenSection = document.querySelector(`[data-row-id='${this.constructTreeTimelineSectionId()}'`);
			this.addInfoInteraction();
			this.renderEmptyGanttSection();
		}

		if(hasAvailableHourViewChanges && this.workloadService.isAvailableHoursViewSelected(this.effortView) && isEntityFilterApplied) {
			// reset entity filter if the available_hours and available_hours_percent selected
			this.updateEntityFilters(this.workloadService.allowedEntities);
		}
	}
	@action
	updateEntityFilters(updateEntities) {
		this.entityChoices = updateEntities;
		let selectedEntities = updateEntities;
		selectedEntities = selectedEntities.filter(entity => entity !== 'all');
		this.entityFilters = selectedEntities.join(',');
		// update entityFilters to the local store
		this.workloadLocalStorage.set('entityFilters', this.entityFilters);
		this.workloadService.updateSelectedEntityTypes(this.checkEntityFilters().split(','));
		this.args.resetFilter({
			queryParams: {
				entity_filters: this.entityFilters
			}
		});
		this.ganttData = [];
		this.closeOpenSections();
		this.workloadService.clearEntityTracker();
		this.fetchSummary.perform();
	}

	@action
	setUsers(userList, type = 'filters') {
		this.isNavigationTrigger = false;
		switch (type) {
			case 'members':
				this.users = userList.users;
				this.totalUsers = userList.meta.total;
				this.fetchSummary.perform();
				this.isPeopleFilterApplied = false;
				break;
			case 'filters':
				this.userList = userList.users;
				this.totalUsers = userList.meta.total;
				this.filterCount = userList.meta.count;
				this.isPeopleFilterApplied = true;
				this.currentActiveSection = '';
				if (this.userList.length) {
					this.fetchSummary.perform();
				}
				else {
					this.userList = [];
				}
				break;
		}
	}

	@action
	async refreshMatrixData() {
		this.isNavigationTrigger = true;
		this.closeOpenSections();
		this.workloadService.updateAppliedEntities(this.args.model.entity_filters.split(','));
		this.workloadService.clearEntityPaginatedLoadTracker();
		this.ganttData = [];
		await this.fetchSummary.perform();
		this.renderGanttForCurrentActiveSection();
	}

	@action
	triggerEntityEdit(event, cardInfo) {
		this.showEditForm = { ...cardInfo, focusType: event.target.dataset?.focusType };
	}

	@action
	closeGanttEditSlider() {
		this.showEditForm = null;
	}
	@action
	handleFetchedEntities(concurrentEntities, isFirstTime) {

		Promise.all(concurrentEntities).then(entityList => {
			this.workloadService.updateBucket(entityList);
			let currentChunk = this.workloadService.chunkFromBucket;
			if (isFirstTime && !currentChunk.length) {
				this.emptyGanttSection = document.querySelector(`[data-section-id='${this.constructTreeTimelineSectionId()}'`);
			}
			else {
				this.constructGanttBarData(currentChunk, this.currentActiveSection);
			}
			this.ganttOpenSection = '';
			this.metricsOpenSection = document.querySelector(`[data-row-id='${this.constructTreeTimelineSectionId()}'`);
		})

	}

	@action
	addMoreEvent() {
		if (this.workloadService.canFetchMoreEntityData) {
			this.loadGanttForSelectedUser({ userIds: this.currentActiveSection, isFirstTime: false });
		}
		else {
			let entityData = this.workloadService.chunkFromBucket;
			if (entityData) {
				this.constructGanttBarData(entityData, this.currentActiveSection);
				this.metricsOpenSection = document.querySelector(`[data-row-id='${this.constructTreeTimelineSectionId()}'`);
			}
			this.constructGanttBarData(this.workloadService.entityBucket, this.currentActiveSection);
			this.ganttInfinityLoadContainer = '';
		}
	}

	@action
	onPeopleFilterPageChange() {
		this.currentActiveSection = '';
	}

	@action
	toggleUnassignedItemsSlider(value) {
		this.showUnassignedItemSlider = value;
	}

	@action
	toggleCellLevelSlider(userId) {
		this.showCellLevelSlider = isPresent(userId);
		this.cellSelectedUserId = userId;
		this.setCurrentUserDetails(this.cellSelectedUserId, false)
	}
}
