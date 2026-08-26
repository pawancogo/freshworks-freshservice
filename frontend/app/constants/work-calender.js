const DEFAULT_CHANGE_FILTER_USER = ['0']; // Option will be set to 'Me' in the filter dropdown
const ME_USER_ID = '0';
const MY_GROUP = '0';
const UNASSIGNED_USER_ID = '-1';
const UNASSIGNED_GROUP = '-1';
const CHANGE_SCHEDULE_OPTIONS = [
  {
    id: 'maintenance_window',
    label: 'fs.calendar_view.change_calendar.filter.label.maintenance_window',
    path: '/itil/maintenance_windows'
  },
  {
    id: 'blackout_window',
    label: 'fs.calendar_view.change_calendar.filter.label.blackout_window',
    path: '/itil/blackout_windows'
  },
  {
    id: 'cab_meeting',
    label: 'fs.calendar_view.change_calendar.filter.label.cab_meeting',
    path: '/itil/cab_meetings',
    featureFlag: 'cab_meeting'
  },
];

const hasEnabledFeature = (currentAccount, featureFlag) =>
  Boolean(featureFlag && currentAccount?.hasFeature?.(featureFlag));

function getChangeScheduleOptions(currentAccount) {
  return CHANGE_SCHEDULE_OPTIONS.filter(
    (item) => !item.featureFlag || hasEnabledFeature(currentAccount, item.featureFlag)
  );
}

function getChangeExportOptions(currentAccount) {
  return [
    {
      id: 'itil_changes',
      label: 'fs.modules.changes'
    },
    ...getChangeScheduleOptions(currentAccount)
  ];
}

const PLOT_DATES_OPTIONS = [{
  id: 'planned_end_date',
  label: 'fs.calendar_view.date_type_filter.planned_dates'
},
{
  id: 'due_by',
  label: 'fs.common.modules.tasks.due_date'
}];

const TIME_GRID_WEEK = 'timeGridWeek';

const VIEW_OPTIONS = [{
  id: 'timeGridDay',
  label: 'fs.common.date.day'
},
{
  id: 'timeGridWeek',
  label: 'fs.common.date.week'
},
{
  id: 'dayGridMonth',
  label: 'fs.common.month'
}]

const GROUP_HIDE_CHOICES = ['0', '-1'];

const ITIL_CHANGE_FILTERS = ['maintenance_window', 'blackout_window', 'cab_meeting', 'itil_changes'];

const DUE_DATE_MODULES = ['ticket', 'task', 'problem', 'project_task'];

const MAX_LIMIT = {
  'timeGridDay': 100,
  'timeGridWeek': 250,
  'dayGridMonth': 500
}

const DEFAULT_FILTER_OPTIONS = [
  { value: false, condition: 'maintenance_window', operator: 'is' },
  { value: false, condition: 'cab_meeting', operator: 'is' },
  { value: false, condition: 'blackout_window', operator: 'is' },
  { value: true, condition: 'itil_changes', operator: 'is' },
  { value: 'six_months', condition: 'created_at', operator: 'is_greater_than' }
];

const DEFAULT_CREATED_AT_COND = { value: 'six_months', condition: 'created_at', operator: 'is_greater_than' };

const CHANGE_CALENDAR_ADDITIONAL_FIELDS = [{
  name: 'maintenance_window',
  label: 'fs.calendar_view.change_calendar.filter.label.maintenance_window',
  fieldType: 'default_maintenance_window',
  defaultField: true
},
{
  name: 'cab_meeting',
  label: 'fs.calendar_view.change_calendar.filter.label.cab_meeting',
  fieldType: 'default_cab_meeting',
  defaultField: true,
  featureFlag: 'cab_meeting'
},
{
  name: 'blackout_window',
  label: 'fs.calendar_view.change_calendar.filter.label.blackout_window',
  fieldType: 'default_blackout_window',
  defaultField: true
},
{
  name: 'itil_changes',
  label: 'fs.modules.changes',
  fieldType: 'default_itil_changes',
  defaultField: true
}];

const CHANGE_CALENDAR_ADDITIONAL_FIELD_NAMES = [{
  "fieldName": "maintenance_window",
  "fieldType": "default_maintenance_window"
},
{
  "fieldName": "cab_meeting",
  "fieldType": "default_cab_meeting",
  "featureFlag": "cab_meeting"
},
{
  "fieldName": "blackout_window",
  "fieldType": "default_blackout_window"
},
{
  "fieldName": "itil_changes",
  "fieldType": "default_itil_changes"
}];

function getChangeCalendarAdditionalFields(currentAccount) {
  return CHANGE_CALENDAR_ADDITIONAL_FIELDS.filter(
    (item) => !item.featureFlag || hasEnabledFeature(currentAccount, item.featureFlag)
  );
}

function getChangeCalendarAdditionalFieldNames(currentAccount) {
  return CHANGE_CALENDAR_ADDITIONAL_FIELD_NAMES.filter(
    (item) => !item.featureFlag || hasEnabledFeature(currentAccount, item.featureFlag)
  );
}

function getDefaultFilterOptions(currentAccount) {
  return DEFAULT_FILTER_OPTIONS.filter(
    (item) => {
      const scheduleIds = CHANGE_SCHEDULE_OPTIONS
        .filter((opt) => opt.featureFlag && !hasEnabledFeature(currentAccount, opt.featureFlag))
        .map((opt) => opt.id);
      return !scheduleIds.includes(item.condition);
    }
  );
}

function getItilChangeFilters(currentAccount) {
  const hiddenIds = CHANGE_SCHEDULE_OPTIONS
    .filter((opt) => opt.featureFlag && !hasEnabledFeature(currentAccount, opt.featureFlag))
    .map((opt) => opt.id);
  return ITIL_CHANGE_FILTERS.filter((id) => !hiddenIds.includes(id));
}

const ENTITY_AGENT_RELATIONSHIP_MAPPING = {
  'project_task': { userKey: 'users', responseKey: 'fs_owner' },
  'task': { userKey: 'users', responseKey: 'owner' },
}

const ENTITY_RECORD_AGENT_MAPPING = {
  'project_task':'fsOwner',
  'ticket':'responder',
  'change':'agent',
  'release':'agent',
  'problem':'agent',
  'task':'owner',
}

const ENTITIES_IGNORE_RESPONSE_MAPPING = [
  'ticket', 'problem', 'change', 'release'
]

const DEFAULT_CHANGE_VIEW_QUERY_HASH = [
	{"value":["1"],"condition":"workspace_id","operator":"is","type":"default"},
	{"value":["1"],"condition":"status","operator":"is_in","type":"default"},
	{"value":["-1","0"],"condition":"owner_id","operator":"is_in","type":"default"},
	{"value":"six_months","condition":"created_at","operator":"is_greater_than","type":"default"}
];

export {
  DEFAULT_FILTER_OPTIONS,
  CHANGE_SCHEDULE_OPTIONS,
  DEFAULT_CHANGE_FILTER_USER,
  ITIL_CHANGE_FILTERS,
  PLOT_DATES_OPTIONS,
  MAX_LIMIT,
  VIEW_OPTIONS,
  DUE_DATE_MODULES,
  CHANGE_CALENDAR_ADDITIONAL_FIELDS,
  CHANGE_CALENDAR_ADDITIONAL_FIELD_NAMES,
  ENTITY_AGENT_RELATIONSHIP_MAPPING,
  ENTITY_RECORD_AGENT_MAPPING,
  ENTITIES_IGNORE_RESPONSE_MAPPING,
  GROUP_HIDE_CHOICES,
  TIME_GRID_WEEK,
  ME_USER_ID,
  MY_GROUP,
  UNASSIGNED_USER_ID,
  UNASSIGNED_GROUP,
  DEFAULT_CHANGE_VIEW_QUERY_HASH,
  DEFAULT_CREATED_AT_COND,
  getChangeScheduleOptions,
  getChangeExportOptions,
  getChangeCalendarAdditionalFields,
  getChangeCalendarAdditionalFieldNames,
  getDefaultFilterOptions,
  getItilChangeFilters
}
