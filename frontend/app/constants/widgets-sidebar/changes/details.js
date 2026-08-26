import { JIRA } from "../common";

const SUMMARY = 'summaryWidget';
const MAINTENANCE_WINDOW = 'maintenanceWindowWidget';
const PROPERTIES = 'propertiesWidget';
const TIME_ENTRY = 'timeEntriesWidget';

const DEFAULT_WIDGETS = [
	[SUMMARY, 'change-summary-widget'],
	[MAINTENANCE_WINDOW, 'maintenance-window-widget'],
	[PROPERTIES, 'properties-widget'],
	[TIME_ENTRY, 'time-entries-widget']
];

const WIDGET_ID_BY_NAME = DEFAULT_WIDGETS.reduce((acc, arr) => {
	acc[arr[0]] = arr[1];
	return acc;
}, {});

const DEFAULT_WIDGETS_CONFIG = [
	{
		id: SUMMARY,
		widgetId: WIDGET_ID_BY_NAME[SUMMARY],
		default: true,
		isAccordion: false,
		widgetClass: "change-summary-icon tcpr-quick-icon tcpr-default-icon",
		svgName: "dew-summary-info",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.common.summary.title"
	},
	{
		id: MAINTENANCE_WINDOW,
		widgetId: WIDGET_ID_BY_NAME[MAINTENANCE_WINDOW],
		default: true,
		isAccordion: true,
		widgetClass: "change-mw-icon tcpr-quick-icon tcpr-default-icon no-fill",
		svgName: "dew-maintenance-window",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.common.maintenance_window",
	},
	{
		id: PROPERTIES,
		widgetId: WIDGET_ID_BY_NAME[PROPERTIES],
		default: true,
		isAccordion: true,
		widgetClass: "change-properties-icon tcpr-quick-icon tcpr-default-icon",
		svgName: "dew-properties-edit",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.tickets.properties" // TODO: move this translation to common
	},
	{
		id: TIME_ENTRY,
		widgetId: WIDGET_ID_BY_NAME[TIME_ENTRY],
		default: true,
		isAccordion: true,
		widgetClass: "change-time-entries-icon tcpr-quick-icon tcpr-default-icon",
		svgName: "dew-scheduled",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.common.time_entries.title"
	}
];

const NATIVE_SIDEBAR_APPS = [JIRA, 'Atlassian Jira'];

export {
	DEFAULT_WIDGETS_CONFIG,
	WIDGET_ID_BY_NAME,
	SUMMARY,
	MAINTENANCE_WINDOW,
	PROPERTIES,
	TIME_ENTRY,
	NATIVE_SIDEBAR_APPS
};
