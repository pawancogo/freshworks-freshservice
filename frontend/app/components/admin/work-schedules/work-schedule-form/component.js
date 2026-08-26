import moment from 'moment';
import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { timeZone } from 'freshservice/constants/date-time';
import translatePaths from 'freshservice/utils/translate-path-value';
import { DAYS_OF_THE_WEEK, WEEK_TRANSLATION_MAPPING, WORKING_HOURS_TIME_FORMAT, YEARLY_HOLIDAY_DATE_FORMAT, BUSINESS_CALENDAR_TIME_FORMAT, WORKLOAD_EXCLUDED_PLANS } from 'freshservice/constants/work-schedule';

export default class AdminWorkSchedulesWorkScheduleFormComponent extends Component {
  @service intl;
  @service store;
  @service fetch;
  @service moment;
  @service currentUser;
  @service currentAccount;
  @service('work-schedule') workScheduleService;
  @service('agents-groups') agentsGroupsService;

  @tracked showPopup = true;
  @tracked showUsersSuggest = false;
  @tracked showAgentsSuggest = false;

  requesterFieldActions = {
    users: {
      overrideSearchResults: (property, options) => this.filterSearchResults(options)
    }
  }

  get tabs() {
    const tabs = [
      {
        elementId: 'agents',
        title: 'fs.modules.Agents',
        btnText: 'fs.common.add_agents'
      }
    ];

    if (['Pro', 'Enterprise'].includes(this.currentAccount.subscription.subscription_plan)) {
      tabs.push({
        elementId: 'pm_requesters',
        title: 'fs.common.project_users',
        btnText: 'fs.common.add_users'
      });
    }

    return tabs;
  }


  get businessCalendar() {
    return this.store.peekRecord('business-hour', this.args.modelSchema.get('businessCalendarId'));
  }

  get assignWorkScheduleText() {
    let isWorkloadExcludedPlan = WORKLOAD_EXCLUDED_PLANS.includes(this.currentAccount.subscription.subscription_plan);
    return this.intl.t(`fs.workload.work_schedule.assign_work_schedule_text${isWorkloadExcludedPlan ? '_workload_excluded' : ''}`);
  }

  get timeZone() {
    let transformedZoneFormat = '';
    if (this.businessCalendar) {
      transformedZoneFormat = timeZone.find(zone => zone.value === this.businessCalendar.get('timeZone'));
      transformedZoneFormat = transformedZoneFormat.name;
    }
    return transformedZoneFormat;
  }

  get totalWorkingHours() {
    let workingHours = 0;
    if (this.businessCalendar) {
      let serviceDeskHours = this.businessCalendar.get('serviceDeskHours');
      /* eslint-disable no-unused-vars */
      for (let day in serviceDeskHours) {
        workingHours += this._calculateTimePerDay(serviceDeskHours[day]);
      }
    }
    return this._getTotalHours(workingHours);
  }

  get workingHoursList() {
    if (this.businessCalendar) {
      let serviceDeskHours = this.businessCalendar.get('serviceDeskHours');
      let weekScheduleList = DAYS_OF_THE_WEEK.map(day => {
        if (day in serviceDeskHours) {
          return {
            day: WEEK_TRANSLATION_MAPPING[day],
            info: `${this._getWorkingHours(serviceDeskHours[day])} (${this._getTotalHours(this._calculateTimePerDay(serviceDeskHours[day]))})`
          }
        }
        else {
          return {
            day: WEEK_TRANSLATION_MAPPING[day],
            info: this.intl.t('fs.workload.work_schedule.holiday')
          }
        }
      });
      return weekScheduleList;
    }
    return [];
  }

  get businessCalendarPath() {
    return `/ws/${this.businessCalendar.get('workspaceId')}/admin/business_calendars/`;
  }

  get yearlyHolidayList() {
    if (this.businessCalendar) {
      let listOfHolidays = this.businessCalendar.get('listOfHolidays');
      let holidayList = listOfHolidays.map(holiday => {
				let date = holiday.holiday_date.replaceAll('--', `${moment().year()}-`)
        return {
          day: moment(date).format(YEARLY_HOLIDAY_DATE_FORMAT),
          name: holiday.holiday_name
        }
      })
      return holidayList;
    }
    return [];
  }
  
  get isAgentAvailabilityEnabled() {
    return this.currentAccount.hasTempFeature('itsm_agent_availability');
  }

  constructor() {
    super(...arguments);
    translatePaths(WEEK_TRANSLATION_MAPPING, this.intl);
  }

  /**
   * Calculates the work time for a day
   * @param {Object} currentDay -> Current day data
   * @return {String} Total hours per day
  */
  _calculateTimePerDay(currentDay) {
    return this.moment.moment(currentDay['end_of_workday'], BUSINESS_CALENDAR_TIME_FORMAT).diff(this.moment.moment(currentDay['beginning_of_workday'], BUSINESS_CALENDAR_TIME_FORMAT), 'minutes')
  }

  /**
   * Converts total hours to message
   * @param {Integer} totalHours 
   * @return {String} Total hours message
  */
  _getTotalHours(totalHours) {
    let hours = Math.floor(totalHours / 60);
    let minutes = totalHours % 60;
    let totalHrMin = `${hours} ${this.intl.t('fs.common.date.hours', { difference: hours })}`;
    if (minutes) {
      totalHrMin += ` : ${minutes} ${this.intl.t('fs.oncall_schedule.notify_time_format.mins')}`;
    }
    return totalHrMin;
  }

  /**
   * Gets working hours for a week
   * @param {Object} currentDay -> Current day data
   * @return {String} Total working hours for week
  */
  _getWorkingHours(currentDay) {
    // The date and time we get from business hours API is already sent based on the timezone the business hours is configured. If we use moment service for this scenario and if the timezone of the logged in user is different from the business hours time the dates wont be shown correctly. So instead of using moment service, moment is directly used to format.
    return `${this.intl.t('fs.workload.work_schedule.working_hours', {
      start_time: moment(currentDay['beginning_of_workday'], WORKING_HOURS_TIME_FORMAT).format(WORKING_HOURS_TIME_FORMAT),
      end_time: moment(currentDay['end_of_workday'], WORKING_HOURS_TIME_FORMAT).format(WORKING_HOURS_TIME_FORMAT)
    })}`;

  }

  @action
  closePopup() {
    this.fetch.request(`/agents/${window.CURRENT_AGENT_ID}/toggle-work-schedule-banner`, { method: 'PUT' }, true).then(() => {
      this.showPopup = false;
    })
  }

  @action
  setShowSuggestField(state = true) {
    this.args.currentSelectedTab === 'agents' ? this.showAgentsSuggest = state : this.showUsersSuggest = state;
  }

  @action
  filterSearchResults(requesters) {
    let modelMembers = this.args.modelSchema.get('members') || { added: [], removed: [] };
    if (!('added' in modelMembers)) {
      modelMembers.added = [];
    }
    if (!('removed' in modelMembers)) {
      modelMembers.removed = [];
    }
    let filteredRequesters = requesters.filter(requester => {
      if (requester.work_schedule_id !== +this.workScheduleService.getWorkScheduleId() && !modelMembers.added.includes(requester.id) || modelMembers.removed.includes(requester.id)) {
        return requester;
      }
    });
    return filteredRequesters;
  }

  @action
  agentGroupList() {
    let modelMembers = this.args.modelSchema.get('members') || { added: [], removed: [] };
    if (!('added' in modelMembers)) {
      modelMembers.added = [];
    }
    if (!('removed' in modelMembers)) {
      modelMembers.removed = [];
    }
    let members = this.agentsGroupsService.agents.filter(agent => {
      if (agent.workScheduleId !== +this.workScheduleService.getWorkScheduleId() && !modelMembers.added.includes(agent.id) || modelMembers.removed.includes(+agent.id)) {
        return agent;
      }
    });
    return members;
  }

  @action
  showErroMessage(fieldName, validationFailures) {
    return validationFailures.find(error => error.attribute === fieldName) ? true : false;
  }
}
