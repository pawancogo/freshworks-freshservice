import { JIRA } from "../common";

const SUMMARY = 'summaryWidget';
const PROPERTIES = 'propertiesWidget';
const TIME_ENTRY = 'timeEntriesWidget';


const DEFAULT_WIDGETS = [
	[SUMMARY, 'problem-summary-widget'],
	[PROPERTIES, 'properties-widget'],
	[TIME_ENTRY, 'time-entries-widget']
];

const WIDGET_ID_BY_NAME = DEFAULT_WIDGETS.reduce((acc, arr) => {
	acc[arr[0]] = arr[1];
	return acc;
}, {});

const DEFAULT_WIDGET_ICONS = [
	{
		id: SUMMARY,
		widgetId: WIDGET_ID_BY_NAME[SUMMARY],
		default: true,
		isAccordion: false,
		widgetClass: "problem-summary-icon tcpr-quick-icon tcpr-default-icon",
		svgName: "dew-summary-info",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.common.summary.title"
	},
	{
		id: PROPERTIES,
		widgetId: WIDGET_ID_BY_NAME[PROPERTIES],
		default: true,
		isAccordion: true,
		widgetClass: "problem-properties-icon tcpr-quick-icon tcpr-default-icon",
		svgName: "dew-properties-edit",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.problems.properties"
	},
	{
		id: TIME_ENTRY,
		widgetId: WIDGET_ID_BY_NAME[TIME_ENTRY],
		default: true,
		isAccordion: true,
		widgetClass: "problem-time-entries-icon tcpr-quick-icon tcpr-default-icon",
		svgName: "dew-scheduled",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.common.time_entries.title"
	}
];

const NATIVE_SIDEBAR_APPS = [JIRA, 'Atlassian Jira'];

const CLOSURE_RULE_AND_TAB = {
	check_problem_incompleted_tasks    : 'tasks',
  	check_incident_closed              : 'associations',
	check_incident_closed_or_resolved  : 'associations',
	check_analysis_completed           : 'details',
	check_workaround_or_solution_added : 'details'
};

const CLOSURE_RULE_AND_WIDGET = {
  check_problem_time_tracker: WIDGET_ID_BY_NAME[TIME_ENTRY],
};

const CLOSURE_RULE_AND_CONTAINER_CLASS = {
	check_analysis_completed           : 'module-planning',
	check_workaround_or_solution_added : 'problem-solutions'
};


export {
	SUMMARY,
	PROPERTIES,
	TIME_ENTRY,
	WIDGET_ID_BY_NAME,
	DEFAULT_WIDGET_ICONS,
	NATIVE_SIDEBAR_APPS,
	CLOSURE_RULE_AND_TAB,
	CLOSURE_RULE_AND_WIDGET,
	CLOSURE_RULE_AND_CONTAINER_CLASS
};
