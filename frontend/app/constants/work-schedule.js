const WORKING_HOURS_TIME_FORMAT = 'h:mm a';
const YEARLY_HOLIDAY_DATE_FORMAT = 'MMM DD';
const BUSINESS_CALENDAR_TIME_FORMAT = 'HH:mm';
const BUSINESS_CALENDAR_SHIFT_FORMAT = 'HH:mm a';
const DAYS_OF_THE_WEEK = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
const WORKLOAD_EXCLUDED_PLANS = ['Starter', 'BusinessTeamPro', 'Growth'];
const WEEK_TRANSLATION_MAPPING = {
  monday: 'fs.oncall_schedule.shift.roster.days.MON',
  tuesday: 'fs.oncall_schedule.shift.roster.days.TUE',
  wednesday: 'fs.oncall_schedule.shift.roster.days.WED',
  thursday: 'fs.oncall_schedule.shift.roster.days.THU',
  friday: 'fs.oncall_schedule.shift.roster.days.FRI',
  saturday: 'fs.oncall_schedule.shift.roster.days.SAT',
  sunday: 'fs.oncall_schedule.shift.roster.days.SUN',
}
const WORK_SCHEDULE_DESCRIPTION = (currentAccount) => ([
  {
    title: 'fs.workload.work_schedule.title',
    description: currentAccount.hasTempFeature('itsm_agent_availability') ? 
      `fs.workload.work_schedule.side_pane_ws_description${WORKLOAD_EXCLUDED_PLANS.includes(currentAccount.subscription.subscription_plan) ? '_workload_excluded' : ''}` :
      "fs.workload.work_schedule.side_pane_description_1",
    showSection: true
  },
  {
    title: 'fs.workload.work_schedule.side_pane_title_2',
    description: "fs.workload.work_schedule.side_pane_description_2",
    showSection: true
  },
  {
    title: 'fs.workload.admin_settings.title',
    description: "fs.workload.work_schedule.side_pane_description_3",
    showSection: !WORKLOAD_EXCLUDED_PLANS.includes(currentAccount.subscription.subscription_plan)
  }
])


export {
  DAYS_OF_THE_WEEK,
  WEEK_TRANSLATION_MAPPING,
  WORKING_HOURS_TIME_FORMAT,
  WORK_SCHEDULE_DESCRIPTION,
  YEARLY_HOLIDAY_DATE_FORMAT,
  BUSINESS_CALENDAR_TIME_FORMAT,
  BUSINESS_CALENDAR_SHIFT_FORMAT,
  WORKLOAD_EXCLUDED_PLANS
}