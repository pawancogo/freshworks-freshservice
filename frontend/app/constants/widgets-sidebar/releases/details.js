import { JIRA } from '../common';

const SUMMARY = 'summaryWidget';
const PROPERTIES = 'propertiesWidget';
const TIME_ENTRY = 'timeEntriesWidget';

const DEFAULT_WIDGETS = [
	[SUMMARY, 'release-summary-widget'],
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
		widgetClass: "release-summary-icon tcpr-quick-icon tcpr-default-icon",
		svgName: "dew-summary-info",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.common.summary.title"
	},
	{
		id: PROPERTIES,
		widgetId: WIDGET_ID_BY_NAME[PROPERTIES],
		default: true,
		isAccordion: true,
		widgetClass: "release-properties-icon tcpr-quick-icon tcpr-default-icon",
		svgName: "dew-properties-edit",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.problems.properties"
	},
	{
		id: TIME_ENTRY,
		widgetId: WIDGET_ID_BY_NAME[TIME_ENTRY],
		default: true,
		isAccordion: true,
		widgetClass: "release-time-entries-icon tcpr-quick-icon tcpr-default-icon",
		svgName: "dew-scheduled",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.common.time_entries.title"
	}
];

const NATIVE_SIDEBAR_APPS = [JIRA, 'Atlassian Jira'];

export {
	SUMMARY,
	PROPERTIES,
	TIME_ENTRY,
	WIDGET_ID_BY_NAME,
	DEFAULT_WIDGET_ICONS,
	NATIVE_SIDEBAR_APPS
};

