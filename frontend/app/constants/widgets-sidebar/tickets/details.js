import { SFB, OFFICE365, SKYPE, SALESFORCE, HARVEST, FRESHBOOKS, QUICKBOOKS, WORKFLOW_MAX, APPS_AND_TOOLTIP } from "../common";
import ENV from 'freshservice/config/environment';

// Default Ticket Details Widgets
const SUMMARY = 'summaryWidget';
const REQ_INFO = 'reqInfoWidget';
const RESPONDERS = 'oncallDetailsWidget';
const FIREHYDRANT = 'firehydrantWidget';
const PROPERTIES = 'propertiesWidget';
const TIME_ENTRY = 'timeEntriesWidget';
const COLLABORATION = 'collaborationWidget';
const POST_INCIDENT_REPORT = 'postIncidentReportWidget';
const EXPERIENCE_SCORE_CARD = 'xlaPolicies';
const CHECKLIST = 'checklistWidget';

const TIME_ENTRY_WIDGET_ID = 'time-entries-widget';
const EXPERIENCE_SCORE_CARD_WIDGET_ID = 'experience-score-card-widget';

const DEFAULT_WIDGETS = [
	[SUMMARY, 'ticket-summary-widget'],
	[REQ_INFO, 'req-info-widget'],
	[RESPONDERS, 'oncall-details-widget'],
	[FIREHYDRANT, 'firehydrant-widget'],
	[COLLABORATION, 'collaboration-widget'],
	[POST_INCIDENT_REPORT, 'post-incident-report'],
	[PROPERTIES, 'properties-widget'],
	[CHECKLIST, 'ticket-checklist-widget'],
	[TIME_ENTRY, TIME_ENTRY_WIDGET_ID],
	[EXPERIENCE_SCORE_CARD, EXPERIENCE_SCORE_CARD_WIDGET_ID],
];

// { summaryWidget: 'ticket-summary-widget', ...  }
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
		widgetClass: "ticket-summary-icon ticket-quick-icon ticket-default-icon",
		svgName: "dew-summary-info",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.common.summary.title"
	},
	{
		id: EXPERIENCE_SCORE_CARD,
		widgetId: WIDGET_ID_BY_NAME[EXPERIENCE_SCORE_CARD],
		default: true,
		isAccordion: false,
		widgetClass: "ticket-experience-score-card-icon ticket-quick-icon ticket-default-icon",
		svgName: "dew-xla-score-widget-icon",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.tickets.experience_score_card"
	},
	{
		id: REQ_INFO,
		widgetId: WIDGET_ID_BY_NAME[REQ_INFO],
		default: true,
		isAccordion: false,
		widgetClass: "ticket-req-info-icon ticket-quick-icon ticket-default-icon",
		svgName: "dew-person",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: ENV.APP.mspEnabled ? "fs.common.contact_info" : "fs.common.requester_info"
	},
	{
		id: RESPONDERS,
		widgetId: WIDGET_ID_BY_NAME[RESPONDERS],
		default: true,
		isAccordion: false,
		widgetClass: "ticket-req-info-icon ticket-quick-icon ticket-default-icon",
		svgName: "dew-group",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.tickets.oncall_details.responders"
	},
	{
		id: FIREHYDRANT,
		widgetId: WIDGET_ID_BY_NAME[FIREHYDRANT],
		default: true,
		isAccordion: false,
		widgetClass: "ticket-firehydrant-icon ticket-quick-icon ticket-default-icon",
		svgName: "dew-firehydrant",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.tickets.firehydrant.title"
	},
	{
		id: POST_INCIDENT_REPORT,
		widgetId: WIDGET_ID_BY_NAME[POST_INCIDENT_REPORT],
		default: true,
		isAccordion: true,
		widgetClass: "ticket-post-incident-report-icon no-fill ticket-quick-icon ticket-default-icon",
		svgName: "dew-report",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.tickets.post_incident_report.title"
	},
	{
		id: COLLABORATION,
		widgetId: WIDGET_ID_BY_NAME[COLLABORATION],
		default: true,
		isAccordion: true,
		widgetClass: "ticket-collaboration-icon ticket-quick-icon ticket-default-icon",
		svgName: "dew-chat",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.collaborate.title"
	},
	{
		id: PROPERTIES,
		widgetId: WIDGET_ID_BY_NAME[PROPERTIES],
		default: true,
		isAccordion: true,
		widgetClass: "ticket-properties-icon ticket-quick-icon ticket-default-icon",
		svgName: "dew-properties-edit",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.tickets.properties"
	},
	{
		id: CHECKLIST,
		widgetId: WIDGET_ID_BY_NAME[CHECKLIST],
		default: true,
		isAccordion: true,
		widgetClass: "ticket-checklist-icon ticket-quick-icon ticket-default-icon",
		svgName: "dew-checklist",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.tickets.checklist.label",
		widgetContentClass: "ticket-checklist-widget-scrollable"
	},
	{
		id: TIME_ENTRY,
		widgetId: WIDGET_ID_BY_NAME[TIME_ENTRY],
		default: true,
		isAccordion: true,
		widgetClass: "ticket-time-entries-icon ticket-quick-icon ticket-default-icon",
		svgName: "dew-scheduled",
		tooltipClass: "info-tooltip-container quick-action-tooltip",
		tooltipText: "fs.common.time_entries.title"
	}
];

// Apps that are rendered inside req_info in sidebar
const REQ_INFO_APPS = [OFFICE365, SFB, SKYPE, REQ_INFO];
const CRM_APPS = [SALESFORCE];

// Apps that are rendered inside time entry in sidebar
const TIME_ENTRY_APPS = [HARVEST, FRESHBOOKS, QUICKBOOKS, WORKFLOW_MAX];

// Below are Native apps that are rendered inside another parent widgets in sidebar.
const INTERNAL_WIDGETS = {
	skype: REQ_INFO,
	sfb: REQ_INFO,
	office365: REQ_INFO,
	salesforce: REQ_INFO,
	sugarcrm: REQ_INFO,
	freshbooks: TIME_ENTRY,
	workflow_max: TIME_ENTRY,
	quickbooks: TIME_ENTRY,
	harvest: TIME_ENTRY
};

// Time entry apps and deprecated native apps won't be rendered in widgets sidebar and icons.
const NATIVE_SIDEBAR_APPS = APPS_AND_TOOLTIP.reduce((acc, arr) => {
	!TIME_ENTRY_APPS.includes(arr[0]) && acc.push(arr[0]);
	return acc;
}, []);

export {
	SUMMARY,
	REQ_INFO,
	RESPONDERS,
	FIREHYDRANT,
	PROPERTIES,
	CHECKLIST,
	TIME_ENTRY,
	TIME_ENTRY_WIDGET_ID,
	EXPERIENCE_SCORE_CARD,
	EXPERIENCE_SCORE_CARD_WIDGET_ID,
	WIDGET_ID_BY_NAME,
	DEFAULT_WIDGET_ICONS,
	INTERNAL_WIDGETS,
	REQ_INFO_APPS,
	NATIVE_SIDEBAR_APPS,
	CRM_APPS,
	COLLABORATION,
	POST_INCIDENT_REPORT
};
