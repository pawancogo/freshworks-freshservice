import moment from 'moment';
import svgJar from 'freshservice/helpers/svg-jar';
import hashCode from 'freshservice/utils/hash-code';
import htmlEscape from 'freshservice/utils/html-escape';
import Service, { inject as service } from '@ember/service';

import { htmlSafe } from '@ember/template';
import { capitalize } from '@ember/string';
import { tracked } from '@glimmer/tracking';
import { BUSINESS_CALENDAR_SHIFT_FORMAT } from 'freshservice/constants/work-schedule';
import {
	ALLOCATION_STATUS_TYPE,
	SUMMARY_VALUE,
	GROUPS_VIEW,
	PEOPLE_VIEW,
	PROJECTS_VIEW,
	GANNT_STATUS,
	ENTITY_TYPE_ICON,
	WLM_DATE_FORMATS
} from 'freshservice/constants/workload';

const TOTAL_COLORS = 5;
const SCROLL_STEP = 30;
const SUBROW_HEIGHT = 50;
const SECTION_HEIGHT = 250
const DEFAULT_URL = 'a/assets/images/profile_blank.gif';
const TEMPLATE_ICON_COLOR = '#12344D';

export default class DhtmlxSchedulerService extends Service {

	@service intl;
	@service moment;
	@service store;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service('workload') workloadService;

	@tracked _schedulerInstance;
	@tracked eventList = {};
	@tracked startDate = '';
	@tracked endDate = '';
	@tracked currentSection;
	@tracked triggerEvent;

	cardInfo = null;
	listenersList = [];
	entitiesHasForms = ['ticket', 'problem', 'change', 'release']

	get entityFormFields() {
		return this.entitiesHasForms.filter((formSchemaName) => this.workloadService.allowedEntities.includes(formSchemaName));
	}

	get hasTeamWorkload() {
		return (this.currentUser.hasAbility('manage_group_members_workload') || this.currentUser.hasAbility('manage_project_members_workload'));
	}

	get schedulerInstance() {
		return this._schedulerInstance;
	}

	get minDate() {
		return this._schedulerInstance._min_date;
	}

	get maxDate() {
		return this._schedulerInstance._max_date;
	}

	get schedulerState() {
		return this._schedulerInstance.getState();
	}

	get currentCardInfo() {
		return this.cardInfo;
	}

	constructor() {
		super(...arguments);

		// To avoid lint error, due to the conflict with native window.scheduler API vs the one added by dhtmx add-on
		// eslint-disable-next-line compat/compat
		this._schedulerInstance = window.scheduler;
	}
	/**
	 * Close an open timeline section by passing the section Id
	 * @param {string} sectionId The section Id of the section which has to be closed
	 * @return {}
	*/
	closeSection(sectionId) {
		this._schedulerInstance.closeSection(sectionId);
	}
	/**
	 * adds plugins to the scheduler instance
	 * @return {}
	*/
	initiatePlugins() {
		this._schedulerInstance.plugins({
			timeline: true,
			treetimeline: true,
			quick_info: true,
			readonly: true
		});
	}

	/**
	 * calculates the time difference between system time zone and logged in user timezone
	 * @param {string} date
	 * @return {number} difference in days
	*/
	calculateTimezoneDifference(date) {
		return moment(moment(date).format(WLM_DATE_FORMATS.date)).diff(this.moment.moment(date).format(WLM_DATE_FORMATS.date), 'days');
	}

	/**
	 * add the time difference to the dates which has to be plotted
	 * @param {string} date
	 * @param {number} difference
	 * @return {string} updated date to be plotted
	*/
	addTimezoneDifference(date, difference) {
		return moment(date).add(difference, 'days').locale('en').format(WLM_DATE_FORMATS.date);
	}

	/**
	 * converts the start date and end date as per assignee's timezone to plot in gantt
	 * @param {string} entity
	 * @param {string} timezone
	 * @return {object} updated entity objected with dates converted to assignee's timezone
	*/
	handleDates(entity, timezone) {
		if (entity.planned_start_date && entity.planned_end_date) {
			entity.planned_end_date = moment(entity.planned_end_date).add(1, 'days').tz(timezone).locale('en').format(WLM_DATE_FORMATS.date);
			entity.planned_start_date = moment(entity.planned_start_date).tz(timezone).locale('en').format(WLM_DATE_FORMATS.date);
			let timezoneDifference = this.calculateTimezoneDifference(entity.planned_start_date);
			entity.actualPlanStart = entity.planned_start_date;
			entity.actualPlanEnd = entity.planned_end_date;
			entity.planned_start_date = this.addTimezoneDifference(entity.planned_start_date, timezoneDifference);
			entity.planned_end_date = this.addTimezoneDifference(entity.planned_end_date, timezoneDifference);
		}
		if (!entity.planned_end_date) {
			let revisedDate = this.getRevisedDate(entity.planned_start_date, timezone);
			entity.planned_start_date = revisedDate.startDate;
			entity.planned_end_date = revisedDate.endDate;
			let timezoneDifference = this.calculateTimezoneDifference(entity.planned_start_date);
			entity.planned_start_date = this.addTimezoneDifference(entity.planned_start_date, timezoneDifference)
			entity.planned_end_date = this.addTimezoneDifference(entity.planned_end_date, timezoneDifference)
		}
		else if (!entity.planned_start_date) {
			let revisedDate = this.getRevisedDate(entity.planned_end_date, timezone);
			entity.planned_start_date = revisedDate.startDate;
			entity.planned_end_date = revisedDate.endDate;
			let timezoneDifference = this.calculateTimezoneDifference(entity.planned_start_date);
			entity.planned_start_date = this.addTimezoneDifference(entity.planned_start_date, timezoneDifference)
			entity.planned_end_date = this.addTimezoneDifference(entity.planned_end_date, timezoneDifference)
		}
		return entity
	}

	/**
	 * handles start date and end date if only one date is present
	 * @param {string} date
	 * @return {string,string} startDate, endDate returns dates when only one date is present
	*/
	getRevisedDate(date, timezone) {
		let currentDate = moment(date).tz(timezone).locale('en');
		let startDate = currentDate.startOf('day').format(WLM_DATE_FORMATS.date);
		let endDate = moment(startDate).add(1, 'days').endOf('day').locale('en').format(WLM_DATE_FORMATS.date);
		return { startDate, endDate };
	}

	/**
	 * opens any timeline section by passing section id
	 * @param {string} sectionId Id of the section which has to be opened
	 * @return {}
	*/
	openSection(sectionId) {
		this._schedulerInstance.openSection(sectionId);
	}

	/**
	 * updates the timeline dates and render the the timeline for that period
	 * @param {string} start date of the scheduler
	 * @param {mode} mode of the scheduler (day,week,month)
	 * @return {}
	*/
	setSchedulerCurrentView(date, mode) {
		this._schedulerInstance.setCurrentView(date, mode);
	}
	/**
	 * configs for the scheduler library
	 * @param {}
	 * @return {}
	*/
	setSchedulerConfigs() {
		// removes the scrollbar gap in the timeline and stretches the scheduler to full width
		this._schedulerInstance.xy.scroll_width = 1;
		// enables users to move the gantt bars between dates
		this._schedulerInstance.config.drag_move = true;
		// disables date swap
		this._schedulerInstance.config.timeline_swap_resize = false;
		// disables users to resize gantt bars
		this._schedulerInstance.config.drag_resize = true;
		// double click on a gantt bar will open a lightbox which disturbs the UI and is not needed for our usecase, so disabled it
		this._schedulerInstance.config.dblclick_create = false;
		// disabled the ability for end users to create a gantt bar simply by dragging in emtpy space
		this._schedulerInstance.config.drag_create = false;
		// double click on a gantt bar will show details using a lightbox which disturbs the UI and is not needed for our usecase, so disabled it
		this._schedulerInstance.config.details_on_dblclick = false;
		// sets the height of the gantt bar
		this._schedulerInstance.xy.bar_height = 50;
	}

	/**
	 * triggers the quick info section when the user hovers the info icon
	 * @param {string} eventId Id of the gantt bar
	 * @param {object} cardInfo quick info content
	 * @return {}
	*/
	openQuickInfo(eventId, cardInfo = null) {
		this.cardInfo = cardInfo;
		this._schedulerInstance.showQuickInfo(eventId);
		if (cardInfo) {
			let triggerElements = document.querySelectorAll('.gantt-edit-trigger');
			triggerElements.forEach(triggerElement => {
				if (triggerElement) {
					triggerElement.addEventListener('click', event => this.triggerEvent(event, cardInfo));
				}
			})
		}
	}

	/**
	* closes the quick info section when users moves away from info icon
	* @param {string} eventId Id of the gantt bar to close it's quick info
	* @return {}
 */
	closeQuickInfo(eventId) {
		this._schedulerInstance.hideQuickInfo(eventId);
	}

	/**
	 * binds events to scheduler
	 * @param {string} eventType name of the event
	 * @param {method} actionHandler event method
	 * @return {event} eventId Id of the binded event
	*/
	attachSchedulerEvent(eventType, actionHandler) {
		return this._schedulerInstance.attachEvent(eventType, actionHandler);
	}
	/**
	 * removes the binded events from scheduler
	 * @param {string} eventId Id of the gantt bar which has to removed
	 * @return {}
	*/
	detachSchedulerEvent(eventId) {
		this._schedulerInstance.detachEvent(eventId);
	}

	/**
	 * renders the tree timeline based on the configs passed
	 * @param {object} configs timeline configs which modifies height, width and mode
	 * @return {}
	*/
	createSchedulerTimelineView(configs) {
		this._schedulerInstance.createTimelineView(configs);
	}

	/**
	 * renders the dates and the view of the timeline
	 * @param {string} target element in the dom to which the timeline will be attached
	 * @param {string} startDate start date of the timeline
	 * @param {string} mode timeline mode
	 * @return {}
	*/
	initializeScheduler(target, startDate, mode = 'timeline') {
		this._schedulerInstance.init(target, startDate, mode);
	}
	/**
	 * renders scheduler
	 * @param {}
	 * @return {}
	*/
	renderScheduler() {
		this._schedulerInstance.render();
	}
	/**
	 * inc/dec dates in the timeline
	 * @param {string} date current date to which the operation should happen
	 * @param {string} counter value to inc or dec
	 * @param {string} currentView update value whether N week, N day or N month
	 * @return {date} date as a result of the operation performed
	*/
	addDate(date, counter, currentView = 'week') {
		return this._schedulerInstance.date.add(date, counter, currentView);
	}
	/**
	 * renders the week dates in the header section of the timeline
	 * @param {}
	 * @return {html} timeline scale content as html
	*/
	timelineScaleDate() {
		this._schedulerInstance.templates.timeline_scale_date = (date) => {
			let highlightClass = '';
			if (this.moment.moment().isSame(date, 'day')) {
				highlightClass = 'wlm-current-date-header'
			}
			return htmlSafe(`<span class="wlm-scale-header-date ${highlightClass}"> <span class="wlm-header-day">${this.moment.moment(date).locale('en').format(WLM_DATE_FORMATS.dayName)}</span> <span class="wlm-header-date">${this.moment.moment(date).locale('en').format(WLM_DATE_FORMATS.day)}</span> </span>`);
		}
	}
	/**
	 * renders the nested sections of the timeline
	 * @param {}
	 * @return {string} gantt status as per category
	*/
	timelineChildrenEventTemplates = () => {
		this._schedulerInstance.templates.event_class = (start, end, event) => {
			let eventId = (event.id).replace('child_', '');
			let status = this.eventList[eventId]?.statusCategory in GANNT_STATUS ? GANNT_STATUS[this.eventList[eventId]?.statusCategory] : this.eventList[eventId]?.statusCategory;
			if (event.section_id) {
				event.section_id = event.section_id.toString();
				let firstSection = event.section_id.includes('level') ? '' : 'gantt-first';
				// Add the ability to drag for gantt bar start date
				let isStartWithinTimeline = this.moment.moment(event.start_date).isBetween(this.minDate, this.maxDate, null, '[]') ? 'is-start' : '';
				// Add the ability to drag for gantt bar end date
				let isEndWithinTimeline = this.moment.moment(event.end_date).isBetween(this.minDate, this.maxDate, null, '[]') ? 'is-end' : '';
				return `gantt-status gantt-status-${status} ${firstSection} ${isStartWithinTimeline} ${isEndWithinTimeline}`;
			}
		};

		/**
		 * renders the quick info content
		 * @param {}
		 * @return {html} quick info body template
		*/
		this._schedulerInstance.templates.quick_info_content = () => {
			if (this.cardInfo) {
				let plannedStartDate = this.getPlannedDateTemplate(this.cardInfo.actualPlanStart, 'START');
				let plannedEndDate = this.getPlannedDateTemplate(this.cardInfo.actualPlanEnd, 'END');
				let plannedEffort = this.getPlannedEffortTemplate(this.cardInfo.plannedEffort);
				return `<div class="gantt-info-title gantt-edit-trigger">
                            <h2 class='gantt-info-heading'>
                                ${htmlEscape(this.cardInfo.humanDisplayId)}
                            </h2>
                            <h4 class='gantt-info-title'>
                                ${htmlEscape(this.cardInfo.title)}
                            </h4>
				        </div>
				        <h3 class="gantt-info-date">${plannedStartDate} - ${plannedEndDate}</h3>
				        <div class="border-bottom"></div>
				        <div class="gantt-section-add-effort">
					        ${plannedEffort}
				        </div>`;
			}
			else {
				return `<div class="shimmer-loader">
                            <div class="shimmer-loader-item shimmer-80 shimmer-loader-item--medium">
                            </div>
                            <div class="shimmer-loader-item shimmer-80 shimmer-loader-item--medium"></div>
                        </div>
                        <div class="border-bottom"></div>
                        <div class="shimmer-loader">
                            <div class="shimmer-loader-item shimmer-80 shimmer-loader-item--medium">
                        </div>`
			}
		};

		/**
		 * renders the quick info title
		 * @param {}
		 * @return {html} quick info header template
		*/
		this._schedulerInstance.templates.quick_info_title = () => {
			if (this.cardInfo) {
				let cardStatus = `${this.intl.t(`fs.common.${this.cardInfo.statusCategory.replace('-', '_')}`)}`;
				return `<h3 class="gantt-info-status ${this.cardInfo.statusCategory}">${cardStatus}</h3>`;
			}
			else {
				return `<div class="shimmer-loader"><div class="shimmer-loader-item shimmer-60 shimmer-loader-item--medium"></div></div>`
			}
		};
	}

	/**
	 * gets formatted dates for the scheduler
	 * @param {string} date current date in the quick info
	 * @param {string} type Missing date
	 * @return {string} content for date in quick info
	*/
	getPlannedDateTemplate = (date, type) => {
		let dateTemplate = '';
		if (date) {
			// locale conversion won't be needed here, as dates should be shown with respect to user's locale
			dateTemplate = moment(date).tz(this.cardInfo.timezone).format(WLM_DATE_FORMATS.infoDate);
		}
		else {
			if (type === 'START') {
				dateTemplate = `<span data-focus-type="planStart" class="add-planned-date gantt-edit-trigger">${this.intl.t('fs.workload.gantt.add_planned_start_date')}</span>`;
			}
			else {
				dateTemplate = `<span data-focus-type="planEnd" class="add-planned-date gantt-edit-trigger"> ${this.intl.t('fs.workload.gantt.add_planned_end_date')}</span>`;
			}
		}
		return dateTemplate;
	}
	/**
	 * renders the effort section in the quick info container
	 * @param {string} effort effort value
	 * @return {html} template for planned effort
	*/
	getPlannedEffortTemplate(effort) {
		let plannedEffortTemplate = '';
		if (effort) {
			plannedEffortTemplate = `<div>${this.intl.t('fs.common.planned_effort')}: <span class="gantt-effort-hours">${effort}</span></div>`;
		}
		else {
			plannedEffortTemplate = `<span data-focus-type="plannedEffort" class="add-planned-effort gantt-edit-trigger planned_effort">${this.intl.t('fs.workload.gantt.add_planned_effort')}</span>`
		}
		return plannedEffortTemplate;
	}
	/**
	 * paints the cells to show the allocation data
	 * @param {[]} summaryData array of summary information
	 * @param {string} effortView current effort view
	 * @return {html} cell template based on effort view
	*/
	timelineCellValue(summaryData, effortView, usersList) {
		this._schedulerInstance.templates.timeline_cell_value = (e, date, section) => {
			let highlightClass = '';
			if (this.moment.moment().isSame(date, 'day')) {
				highlightClass = 'wlm-cell-background'
			}
			if (!section.children) {
				return htmlSafe(`<div class="${highlightClass}"></div>`);
			}
			const user = summaryData ? summaryData.find(user => parseInt(user.user_id) === parseInt(section.key)) : null;
			// Check assignment for current cell date and get template
			const cellTemplate = this.getCellTemplate({ allocatedUser: user, cellDate: date, effortView, usersList, rowUserId: section.key })
			return htmlSafe(`<div class="wlm-cell-template-wrapper ${highlightClass}">${cellTemplate}</div>`);
		}
	}

	getUserBusinessHour(usersList, userId){
		return usersList.find(user => user.id === +userId)?.business_calendar;
	}

	/**
	 * Calculates the total working time for a day.
	 * @param {Object} workingDay - Contains working data information.
	 * @return {*} - Returns the working for the given day in minutes
	*/
	calculateTimePerDay(workingDay) {
		return this.moment.moment(workingDay['end_of_workday'], BUSINESS_CALENDAR_SHIFT_FORMAT, 'en').diff(this.moment.moment(workingDay['beginning_of_workday'], BUSINESS_CALENDAR_SHIFT_FORMAT, 'en'), 'minutes')
	}

	checkHoliday(buisnessHourParams) {
		const { date, usersList, sectionKey } = buisnessHourParams;
		const businessCalendar = this.getUserBusinessHour(usersList, sectionKey);
		if (!businessCalendar?.business_time_data?.weekdays.includes(this.moment.moment(date).day())) {
			return true;
		}
		return businessCalendar['holiday_data'].find((day) => {
			return this.moment.moment(date).isSame(this.moment.moment(day[0] + ' ' + this.moment.moment().year()), 'date');
		});
	}


	getCellValue(summaryData, effortView, dateValue, userId) {
		const user = summaryData ? summaryData.find(user => parseInt(user.user_id) === parseInt(userId)) : null;
		let assignments = user ? user.allocations : [];

		const assignment = assignments.find(assignment => {
			return assignment.date === this.moment.moment(dateValue).locale('en').format('YYYY-MM-DD');
		});

		let allocationStatus = (!assignment || (assignment && !assignment.status)) ? ALLOCATION_STATUS_TYPE.NO_ALLOCATION : assignment.status
		return { status: allocationStatus, objClass: this.getAllocationClass(allocationStatus), assignments: assignment }
	}


	/**
	 * renders the list of users shown in the timeline
	 * @param {object} user user's data which has to rendered
	 * @param {string} cellDate assignments cell date
	 * @return {html} template of cell
	*/
	getCellTemplate({ allocatedUser, cellDate, effortView, usersList, rowUserId }) {
		let isHoliday = this.checkHoliday({ date: cellDate, usersList, sectionKey: rowUserId });
		if (isHoliday) {
			return htmlSafe(`<div class="wlm-cell-template wlm-cell-allocation-holiday"></div>`);
		}

		let businessHours = this.getUserBusinessHour(usersList, rowUserId);
		let dayOfWeek = this.moment.moment(cellDate).day();
		let workingPerDayInMin = businessHours?.business_time_data?.working_hours[dayOfWeek] && this.calculateTimePerDay(businessHours.business_time_data.working_hours[dayOfWeek]);

		if (!allocatedUser) {
			return this.getNoValueTemplate({ effortView, workingPerDayInMin });
		}
		const assignments = allocatedUser.allocations;

		const details = assignments.find(assignment => {
			return assignment.date === this.moment.moment(cellDate).locale('en').format('YYYY-MM-DD');
		});

		if (!details || (details && !details.status)) {
			return this.getNoValueTemplate({ effortView, details, workingPerDayInMin });
		}
		let allocationStatus = details.status;
		if (!allocationStatus) {
			allocationStatus = ALLOCATION_STATUS_TYPE['NO_ALLOCATION'];
		}
		const allocationValue = this.getAllocationValue(details, effortView, workingPerDayInMin);
		const allocationTemplate = `${allocationValue}`;
		const allocationClass = details.status ? this.getAllocationClass(details.status) : "not";
		return htmlSafe(`<div class="wlm-cell-template wlm-cell-allocation-${allocationClass}">${allocationTemplate}</div>`)
	}

	/**
	 * renders cell data for no value scenario
	 * @param {string} effortView current effort view
	 * @param {object} details allocation api response
	 * @return {string} template for empty allocations
	*/
	getNoValueTemplate({ effortView, details, workingPerDayInMin }) {
		let valueFormat = 0;
		const noAllocationClass = this.getAllocationClass(ALLOCATION_STATUS_TYPE['NO_ALLOCATION']);
		switch(effortView) {
			case SUMMARY_VALUE.HOUR:
				valueFormat = '0h';
				break;
			case SUMMARY_VALUE.PERCENTAGE:
				valueFormat += "%";
				break;
			case SUMMARY_VALUE.ITEM_ASSIGNED:
				if (details) {
					valueFormat = details.item_count;
				}
				break;
			case SUMMARY_VALUE.AVAILABLE_HOURS:
					valueFormat =`${ Math.floor(workingPerDayInMin / 60)}h ${workingPerDayInMin % 60}m`;
				break;
			case SUMMARY_VALUE.AVAILABLE_HOURS_PERCENT:
					valueFormat = '100%';
				break;
		}

		return htmlSafe(`<div class="wlm-cell-template wlm-cell-allocation-${noAllocationClass}"><span class="wlm-cell-allocation-value">${valueFormat}</span></div>`);
	}

	/**
	 * provides summary label based on selection
	 * @param {string} status current status of cell
	 * @param {string} effortView current selected effort view
	 * @return {string} label of the summary
	*/
	getAllocationLabel(status, effortView) {
		if (effortView === SUMMARY_VALUE.HOUR) {
			return this.getAllocationStatus(status);
		}
		else if (effortView === SUMMARY_VALUE.PERCENTAGE) {
			return this.intl.t('fs.applications.detail.license.allocated');
		}
		else if (effortView === SUMMARY_VALUE.ITEM_ASSIGNED) {
			return this.intl.t('fs.common.assignments');
		}
	}

	/**
	 * provides allocation values based on summary view
	 * @param {object} details allocation api response
	 * @param {string} effortView current effort view
	 * @return {string}
	*/
	getAllocationValue(details, effortView, workingPerDayInMin) {
		let valueFormat = '';
		let hours, minutes, availablePercent;
		switch (effortView) {
			case SUMMARY_VALUE.HOUR:
				hours = Math.floor(details.allocation_minutes / 60);
				minutes = details.allocation_minutes % 60;
				valueFormat = `${hours}h ${minutes}m`;
				break;
			case SUMMARY_VALUE.PERCENTAGE:
				valueFormat += `${details.percentage}%`;
				break;
			case SUMMARY_VALUE.ITEM_ASSIGNED:
				valueFormat += details.item_count;
				break;
			case SUMMARY_VALUE.AVAILABLE_HOURS:
				// available_hours value is in min, need to parse it hours and min
				if(details.available_hours >= workingPerDayInMin) {
					// if available_hours >= workingPerDayInMin
					valueFormat = '0h';
				} else {
					hours = Math.floor(details.available_hours / 60);
					minutes = details.available_hours % 60;
					valueFormat +=`${hours}h ${minutes}m`;
				}
				break;
			case SUMMARY_VALUE.AVAILABLE_HOURS_PERCENT:
				availablePercent = 100 - details.percentage;
				valueFormat += `${availablePercent <= 0 ? 0 : availablePercent}%`;
				break;
		}
		return htmlSafe(`<span class="wlm-cell-allocation-value">${valueFormat}</span>`);
	}

	/**
	 * provides allocation status [over allocated,under allocated, optimally allocated]
	 * @param {string} status current cell status
	 * @return {string} status class for cells
	*/
	getAllocationStatus(status) {
		const allStatus = {
			[ALLOCATION_STATUS_TYPE.UNDER_ALLOCATION]: this.intl.t('fs.workload.cell.threshold_type.under_allocated'),
			[ALLOCATION_STATUS_TYPE.OPTIMAL_ALLOCATION]: this.intl.t('fs.workload.cell.threshold_type.optimally_allocated'),
			[ALLOCATION_STATUS_TYPE.OVER_ALLOCATION]: this.intl.t('fs.workload.cell.threshold_type.over_allocated'),
			[ALLOCATION_STATUS_TYPE.NO_ALLOCATION]: this.intl.t('fs.workload.cell.threshold_type.not_allocated')
		}
		return allStatus[status];
	}

	/**
	 * provides the classes based on allocation status
	 * @param {string} status status current cell status
	 * @return {string} allocation class
	*/
	getAllocationClass(status) {
		const allClass = {
			[ALLOCATION_STATUS_TYPE.UNDER_ALLOCATION]: 'under',
			[ALLOCATION_STATUS_TYPE.OPTIMAL_ALLOCATION]: 'optimally',
			[ALLOCATION_STATUS_TYPE.OVER_ALLOCATION]: 'over',
			[ALLOCATION_STATUS_TYPE.NO_ALLOCATION]: 'not'
		}
		return allClass[status];
	}

	/**
	 * constructs the template when filter is applied
	 * @param {object} queryParams params to identify the type of filter
	 * @param {number} totalUsers total number of filtered users
	 * @param {number} filterCount total number of filters selected
	 * @param {[]}  userList list of filtered users
	 * @return {}
	*/
	constructFilterTemplate(queryParams, totalUsers, filterCount, userList) {
		const template = this.getFilterTemplate(queryParams, totalUsers, filterCount, userList);
		this._schedulerInstance.locale.labels.timeline_scale_header = htmlSafe(template);
	}

	/**
	 * provides the filter template (2 people from 3 groups)
	 * @param {object} queryParams params to identify the type of filter
	 * @param {number} totalUsers total number of filtered users
	 * @param {number} filterCount total number of filters selected
	 * @param {[]}  userList list of filtered users
	 * @return {}
	*/
	getFilterTemplate(queryParams, totalUsers, filterCount, userList) {
		let filterTemplate = this.generateFilterTemplate(queryParams, totalUsers, filterCount, userList);
		return this._cellHeaderTemplate(filterTemplate);
	}

	/**
	 * generates filter template based on condition
	 * @param {object} queryParams params to identify the type of filter
	 * @param {number} totalUsers total number of filtered users
	 * @param {number} filterCount total number of filters selected
	 * @param {[]}  userList list of filtered users
	 * @return {object} data for filter view
	*/
	generateFilterTemplate(queryParams, totalUsers, filterCount, userList) {
		let filterTemplateConfigs = {
			headerSubtitle: `${this.intl.t('fs.common.reset')} ${this.intl.t('fs.common.module_views.title')}`,
			subtitleClass: 'wlm-header-label',
			titleClass: 'wlm-header-reset',
			filterActive: 'wlm-people-filter--active',
			dataAttribute: 'data-wlm-filter-reset="wlm-filter-reset"'
		}
		if ('filter' in queryParams) {
			if (queryParams['filter'] === GROUPS_VIEW && queryParams.group_ids) {
				return {
					headerTitle: `
				${this.intl.t('fs.workload.people_filter.filter_groups', {
						total_users: totalUsers,
						group_count: filterCount
					})
						}`, ...filterTemplateConfigs
				}
			}
			else if (queryParams['filter'] === PROJECTS_VIEW && queryParams.project_ids) {
				return {
					headerTitle: `
				${this.intl.t('fs.workload.people_filter.filter_projects', {
						total_users: totalUsers,
						project_count: filterCount
					})
						}`, ...filterTemplateConfigs
				}
			}
			else if (queryParams['filter'] === PEOPLE_VIEW && userList.length) {
				return { headerTitle: `${totalUsers} ${this.intl.t('fs.workload.cell.filter_label.people', { count: totalUsers })}`, ...filterTemplateConfigs }
			}
		}
		let headerTitle = this.intl.t('fs.workload.cell.filter_label.teams_workload');
		let headerSubtitle = `${totalUsers} ${this.intl.t('fs.workload.cell.filter_label.people', { count: totalUsers })}`;
		if (!this.hasTeamWorkload) {
			headerTitle = `<span class='wlm-my-workload'>${this.intl.t('fs.workload.cell.filter_label.my_workload')}</span>`;
			headerSubtitle = '';
		}
		return ({
			headerTitle: headerTitle,
			headerSubtitle: headerSubtitle,
			subtitleClass: '',
			titleClass: '',
			filterActive: '',
			dataAttribute: ''
		});
	}

	/**
	 * configs to render the list of users in timeline
	 * @param {[]} users list of users to render
	 * @return {[]} updated list of data for the scheduler library
	*/
	constructYSectionElements(users) {
		const elements = [];
		users.forEach((user, index) => {
			let nameIndicator = this.currentUser.userId === user.id ? `(${this.intl.t('fs.common.me')})` : ""
			let element = {
				key: user.id,
				label: `<section class="wlm-user-container" aria-label="${user.name} ${nameIndicator}">${this.getAvatarImage(index, users)} <h4 class="wlm-user-name">${user.name}<span class="wlm-user-name-indicator">${nameIndicator}</span></h4></section>`,
				open: false,
				children: [{ key: user.id + '_count', label: '' }]
			}
			elements.push(element);
		});
		return elements;
	}
	/**
	 * identify the place to plot events
	 * @param {string} sectionId current section in event list
	 * @return {number} sort result
	*/
	getSectionEvents = (sectionId) => {
		let state = this._schedulerInstance.getState();
		let sectionProperty = this._schedulerInstance.getView().y_property;
		return this._schedulerInstance.getEvents(state.min_date, state.max_date).filter(function (event) {
			return event[sectionProperty] === sectionId;
		})
	}

	/**
	 * configs for the tree timeline view
	 * @param {[]} elements list of elements in the scheduler
	 * @return {object} config hash for tree
	*/
	getDefaultConfig(elements) {
		return {
			section_autoheight: false,
			cell_template: true,
			name: "timeline",
			x_unit: "day",
			x_date: "%D %d",
			x_step: 1,
			x_size: 7,
			x_length: 25,
			y_unit: elements,
			y_property: "section_id",
			render: "tree",
			folder_dy: 92,
			dy: SECTION_HEIGHT,
			dx: 280,
			getEventTop: (event) => {
				var sectionEvents = this.getSectionEvents(event.section_id);
				let currentEventPlace = sectionEvents.findIndex(sectionEvent => sectionEvent.id === event.id);
				return currentEventPlace * SUBROW_HEIGHT;
			},
			getEventHeight: () => SUBROW_HEIGHT - 2
		};
	}

	/**
	 * provides Avatar image
	 * @param {number} userIndex User id in view
	 * @param {[]} users list of users
	 * @return {html} avatar image of users
	*/
	getAvatarImage(userIndex, users) {
		let avatarImage = "";
		if (!('avatar_url' in users[userIndex])) {
			avatarImage = this.getAvatar(`<div class="avatar__img_placeholder"></div>`);
		}
		else if (users[userIndex]['avatar_url']) {
			avatarImage = this.getAvatar(`<img
				onerror="this.onerror=null;this.src='${DEFAULT_URL}';"
				class="avatar__icon--small user_image"
				loading="lazy"
				data-test-user="user-avatar"
				alt="${this.intl.t('fs.global.profile_picture', { username: users[userIndex]['name'] })}"
				src="${users[userIndex]["avatar_url"]}"
			/>`)
		}
		else if (!this.getLetterAvatar(users[userIndex]['name'])) {
			avatarImage = this.getAvatar(`<img
				onerror="this.onerror=null;this.src='${DEFAULT_URL}';"
				class="avatar__icon--small user_image"
				loading="lazy"
				data-test-user="user-avatar"
				alt="${this.intl.t('fs.global.profile_picture', { username: users[userIndex]['name'] })}"
				src="${DEFAULT_URL}"
			/>`)
		}
		else {
			avatarImage = this.getAvatar(`<div class="${this.getLetterAvatarBg(users[userIndex]['name'])}" aria-hidden="true">
			${this.getLetterAvatar(users[userIndex]['name'])}
		</div>`);
		}
		return avatarImage;
	}

	/**
	 * provides Avatar layout
	 * @param {string} imageContent content inside avatar image
	 * @return {html} avatar template
	*/
	getAvatar(imageContent) {
		return htmlSafe(`<div class="avatar__icon avatar__icon--circle user_image">
			${imageContent}
		</div>`)
	}

	/**
	 * provides Avatar initials
	 * @param {string} name name of the user
	 * @return {string} Avatar for the user first letter
	*/
	getLetterAvatar(name) {
		// non english char's will return false resulting in rendering default image
		let initials = name;
		let letters = initials.split(' ');
		initials = capitalize(letters.shift()[0]);
		if (/[a-z]/gi.test(initials)) {
			return initials;
		}
		return false;
	}

	/**
	 * provides Avatar background
	 * @param {string} name name to extract class
	 * @return {string} class to use for avatar initials
	*/
	getLetterAvatarBg(name) {
		return `avatar__initial avatar__initial--bg--${(hashCode(name) % TOTAL_COLORS) + 1}`;
	}
	/**
	 * plot gantt bars
	 * @param {[]} eventList list of items to plot in gantt
	 * @return {}
	*/
	plotEvents(eventList) {
		this._schedulerInstance.parse(eventList);
	}

	/**
	 * provides the timeline data
	 * @param {}
	 * @return {[]} list of events for the current view
	*/
	getSchedulerTimeline() {
		return this._schedulerInstance.getView();
	}

	/**
	 * generates template for the cell header
	 * @param {string} headerContent
	 * @return {html} timeline header template
	*/
	_cellHeaderTemplate(headerContent) {
		return htmlSafe(`
		<div class="wlm-scale-header-wrapper">
			<div class="wlm-scale-header-label"><span class="wlm-scale-count-header ${headerContent.titleClass}">${headerContent.headerTitle}</span>
				<div ${headerContent.dataAttribute} class="wlm-scale-header-list-count  ${headerContent.subtitleClass}"> ${headerContent.headerSubtitle}</div>
			</div>
		</div>`)
	}

	/**
	 * provides svg template
	 * @param {string} svgName
	 * @param {number} id
	 * @return {html} svg template
	*/
	getSvgTemplate(svgName, svgClass = 'ember-svg size-16') {

		return svgJar.compute([svgName], {
			'fill': TEMPLATE_ICON_COLOR,
			'class': svgClass
		})
	}

	/**
	 * provides the gantt bar template
	 * @param {object} ganttOptions - contains entity, currentUserId, type of entity and current user timezone
	 * @return {object} configs to show the gannt info
	*/
	ganttTemplate(ganttOptions) {
		let { entity, currentUser, type, timezone } = ganttOptions;
		entity = this.handleDates(entity, timezone);
		return {
			"id": `child_${entity.id}_${type}`,
			"readonly": !entity.is_editable,
			"display_id": entity.display_id ? entity.display_id : entity.id,
			"start_date": `${entity.planned_start_date}`,
			"end_date": `${entity.planned_end_date}`,
			"taskable_type": `${entity.taskable_type}`,
			"taskable_display_id": `${entity.taskable_display_id}`,
			"status_name": `${entity.status_name}`, //only availabe for it tasks
			"key": entity.key,
			"text": htmlSafe(`
				<div class='wlm_gantt_label'>
					<div class="wlm-gantt-title">
						${this.getSvgTemplate(ENTITY_TYPE_ICON[type])}
						<div data-quick-info="wlm-gantt-info" class='wlm-gantt-key'>${htmlEscape(entity.human_display_id)}</div>
					</div>
					<div class='subject_label'>
						${entity.subject ? htmlEscape(entity.subject) : htmlEscape(entity.title)}
					</div>
				</div>`),
			section_id: `${currentUser}_count`,
			type
		}
	}

	/**
	 * Implements scheduler auto scroll when user tries to move gantt bars between users and tries to assign it to them
	 * @param {String} id - Event Id
	*/
	scrollToEnds(id) {
		let eventElement = this.schedulerInstance.$root.querySelector(`.dhx_cal_event_line[data-event-id='${id}']`);

		let eventBounds = eventElement.getBoundingClientRect();
		let eventTop = eventBounds.top;
		let eventBottom = eventBounds.bottom;

		let timelineBounds = this.schedulerInstance.$container.getBoundingClientRect();
		let timelineTop = timelineBounds.top;
		let timelineBottom = timelineBounds.bottom;

		let scrollStep = SCROLL_STEP;

		let scrollElement = this.schedulerInstance.$root.querySelector(`.dhx_cal_data`);
		let maxScrollTop = scrollElement.scrollHeight - scrollElement.offsetHeight;

		if (scrollElement && eventTop < (timelineTop + SECTION_HEIGHT)) {
			let currentScrollTop = scrollElement.scrollTop;

			if (currentScrollTop > 0) {
				scrollElement.scrollTop -= scrollStep;
			}
		} else if (scrollElement && eventBottom > (timelineBottom - SECTION_HEIGHT)) {
			let currentScrollTop = scrollElement.scrollTop;

			if (currentScrollTop < (maxScrollTop - scrollStep)) {
				scrollElement.scrollTop += scrollStep;
			}
		}
	}

	/**
	 * deletes gantt events from timeline
	 * @param {string} eventId Id of the gantt bar to remove
	 * @return {}
	*/
	deleteGanttEvent = (eventId) => {
		this._schedulerInstance.deleteEvent(eventId);
	}
	/**
	 * updates the list of events which has to be plotted
	 * @param {[]} eventList list of events
	 * @return {}
	*/
	setSchedulerEvent = (eventList) => {
		this.eventList = eventList;
	}
	/**
	 * updates the startdate for the events
	 * @param {string} date date to set as start date
	 * @return {}
	*/
	setTimelineDates = (startDate, endDate) => {
		this.startDate = startDate;
		this.endDate = endDate;
	}

	/**
	 * updates the trigger method
	 * @param {method} trigger method from scheduler component
	 * @return {}
	*/
	setEventTrigger = (setEventTrigger) => {
		this.triggerEvent = setEventTrigger;
	}
}
