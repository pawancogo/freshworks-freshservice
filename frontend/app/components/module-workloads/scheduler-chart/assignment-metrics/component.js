import moment from 'moment';
import Component from '@glimmer/component';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { timeZoneMap } from 'freshservice/constants/date-time';
import { generateUTCOffset } from 'freshservice/utils/workload';
import { DEFAULT_ENTITY_OPTIONS } from 'freshservice/constants/workload';

const CENT = 100;

export default class ModuleWorkloadsAssignmentMetricsComponent extends Component {

	@service intl;
	@service moment;
	@service currentUser;
	@service dhtmlxScheduler;
	@service('workload') workloadService;

	@tracked plannedCount = 0;
	@tracked unplannedCount = 0;
	@tracked totalCount = 0;
	@tracked overdue = 0;
	@tracked userId;
	@tracked showTotalMetricsSection = false;

	get detailedDifferenceMessage() {
		if (this.args.selectedUser) {
			let templateHash = {
				username: this._toTitleCase(this.args.selectedUser.name),
				difference: this.differenceTemplate,
				utcDifference: this.intl.t('fs.workload.assignment.zone_difference.utc_message', {
					offset: `(${this.UTCTimeOffset})`
				})
			};
			return this.differenceInHours > 0 ? this.intl.t('fs.workload.assignment.zone_difference.user_difference.ahead', templateHash) : this.intl.t('fs.workload.assignment.zone_difference.user_difference.behind', templateHash)
		}
		return ''
	}

	get additionalMetricsLabel() {
		return DEFAULT_ENTITY_OPTIONS.includes(this.args.effortView) ? 'fs.workload.assignment.manage.week_workload' : 'fs.workload.assignment.manage.available_workload';
	}

	get additionalMetricsData() {
		let metricValue = this.calculateWeekTotal();
		switch (this.args.effortView) {
			case 'percent':
				metricValue = this.calculateWorkloadPercent()
				break;
			case 'hour':
				metricValue = this.calculateWorkloadHours()
				break;
			case 'available_hours_percent':
				metricValue = this.calculateAvailablePercent();
				break;
			case 'available_hours':
				metricValue = this.calculateAvailableHours();
				break;
		}
		return metricValue;
	}

	get differenceInHours() {
		let difference = moment().tz(timeZoneMap[this.args.selectedUser.time_zone]).utcOffset() - moment().tz(timeZoneMap[this.currentUser.timeZone]).utcOffset();
		return difference / 60;
	}

	get totalWorkingHours() {
		let total = 0;
		if (this.userId) {
			total = this._calculateTotalAvailableMetrics([], total, 'availableHours');
		}
		return Math.ceil(total / 60);
	}

	get differenceTemplate() {
		if (this.args.selectedUser) {
			let difference = this.differenceInHours;
			return difference > 0 ? this.intl.t('fs.workload.assignment.zone_difference.ahead', { difference: Math.abs(difference) }) : this.intl.t('fs.workload.assignment.zone_difference.behind', { difference: Math.abs(difference) })
		}
		return '';
	}

	get totalWorkloadSubMetrics() {
		return [
			{ type: 'planned', hint: 'fs.workload.planned_assignment_hint', label: 'fs.workload.assignment.planned', value: this.plannedCount },
			{ type: 'unplanned', hint: 'fs.workload.unplanned_assignment_hint', label: 'fs.workload.assignment.unplanned', value: this.unplannedCount },
			{ type: 'delayed', hint: 'fs.workload.delayed_assigment_hint', label: 'fs.common.delayed', value: this.overdue }
		]
	}

	get timelineDates() {
		let cellSelector = document.querySelector(`[data-section-id="${this.userId}"]`);
		return cellSelector && cellSelector.querySelectorAll('[data-col-date]');
	}

	get hasDifferenceInTimezone() {
		// Chennai and Mumbai are different zones but the difference in hours in neglible, so we are not showing the timezone variation in thse cases.
		return this.args.selectedUser && this.differenceInHours !== 0;
	}

	get UTCTimeOffset() {
		return generateUTCOffset(timeZoneMap[this.args.selectedUser.time_zone]);
	}

	/**
	 * Returns the total count of items for a user in that week.
	 * @return {Integer}  Total count of items in that week
	*/
	calculateWeekTotal() {
		return this._aggregateSummaryData('item_count');
	}

	/**
	 * Returns the total allocated hours for a user in that week [20h 12m].
	 * @return {String}  Total allocated hours in that week
	*/
	calculateWorkloadHours() {
		return this._convertTimeToEffortFormat(this._aggregateSummaryData('allocation_minutes'));
	}

	/**
	 * Returns the total percentage of work allocated for a user in that week.
	 * @return {String}  Total percent of work allocated
	*/
	calculateWorkloadPercent() {
		if (this.userId) {
			return `${Math.ceil((this._aggregateSummaryData('percentage') / this._calculateTotalAvailableMetrics()) * 100)}%`;
		}
	}

	/**
	 * Returns the total available hours of work remaining for a user in that week.
	 * @return {String}  Total available working hours in a week
	*/
	calculateAvailableHours() {
		return this._convertTimeToEffortFormat(this._aggregateAvailableMetrics('available_hours', 'availableHours'));
	}

	/**
	 * Returns the total available percentage of working hours remaining for a user in that week.
	 * @return {String}  Total available percent of working hours in a week
	*/
	calculateAvailablePercent() {
		if (this.userId) {
			return `${Math.ceil((this._aggregateAvailableMetrics('available_percentage', 'percent') / this._calculateTotalAvailableMetrics()) * 100)}%`;
		}
	}

	/**
	 * returns title case of a string
	 * @param {string} str - Username
	 * @return {string} title case of the Username
	*/
	_toTitleCase(str) {
		return str.replace(
			/\w\S*/g,
			function (txt) {
				return txt.charAt(0).toUpperCase() + txt.substr(1).toLowerCase();
			}
		);
	}

	/**
	 * Converts given time to effort format [20h 12m]
	 * @param {Integer} totalHours - Total available hours for a user.
	 * @return {String} Formatted effort.
	*/
	_convertTimeToEffortFormat(totalHours) {
		return `${Math.floor(totalHours / 60)}h ${totalHours % 60}m`;
	}

	/**
	 * Calculates total available metrics based on working days and holidays.
	 * @param {Array} [workingDays=[]] - Includes days in which effort already exists.
	 * @param {number} [availableMetrics=0] - Existing effort for available days.
	 * @param {string} [type='availablePercent'] - Type of availability metric [availablePercent, availableHours]
	 * @return {string} computed availability metrics
	*/
	_calculateTotalAvailableMetrics(workingDays = [], availableMetrics = 0, type = 'availablePercent') {
		this.timelineDates.forEach((cell, day) => {
			let date = cell.dataset.colDate.split(' ')[0];
			if (!this.dhtmlxScheduler.checkHoliday({ date, usersList: this.args.userList, sectionKey: this.userId }) && (!workingDays.includes(date))) {
				let userBusinessHour = this.dhtmlxScheduler.getUserBusinessHour(this.args.userList, this.userId);
				if (type === 'availableHours') {
					availableMetrics += this.dhtmlxScheduler.calculateTimePerDay(userBusinessHour.business_time_data.working_hours[day]);
				}
				else {
					availableMetrics += CENT;
				}
			}
		});
		return availableMetrics;
	}

	/**
	 * Aggregates the workload info based on given type.
	 * @param {string} dataType [item_assigned, percent, hour]
	 * @return {Integer} Total of the aggregated type
	*/
	_aggregateSummaryData(dataType) {
		let total = 0;
		if (this.args.currentUserSummaryData) {
			total = this.args.currentUserSummaryData.allocations.reduce((accumulator, summary) => {
				if (summary.date !== this.args.endDate) {
					accumulator += summary[dataType];
				}
				return accumulator;
			}, total);
		}
		return total;
	}

	/**
	 * Aggregates the availability info based on given type.
	 * @param {string} metric - Availability metric [available_percent, available_minutes].
	 * @param {string} type - [availablePercent, availableHours].
	 * @return {Integer} Sum of the availability metric
	*/
	_aggregateAvailableMetrics(metric, type) {
		let availableMetrics = 0;
		let workingDays = [];
		this.args.currentUserSummaryData && this.args.currentUserSummaryData.allocations.forEach(summary => {
			if (summary.date !== this.args.endDate) {
				workingDays.push(summary.date);
				availableMetrics += summary[metric];
			}
		});
		if (this.userId) {
			availableMetrics = this._calculateTotalAvailableMetrics(workingDays, availableMetrics, type);
		}
		return availableMetrics;
	}

	@task(function* (userId) {
		let response = yield this.workloadService.getAssignmentsMetrics(userId);
		this.plannedCount = response.planned;
		this.unplannedCount = response.unplanned;
		this.totalCount = response.total;
		this.overdue = response.overdue;
	}).restartable() getMetrics;

	@action
	fetchUserMetrics(section) {
		if (section && 'rowId' in section.dataset) {
			this.userId = section.dataset.rowId.split('_')[0];
			this.getMetrics.perform(this.userId);
		}
	}

}
