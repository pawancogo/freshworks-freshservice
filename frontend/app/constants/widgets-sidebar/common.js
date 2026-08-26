// WIDGETS SIDEBAR ID for scrolling container between widgets
const WIDGET_SIDEBAR = 'widgets-sidebar';

// Below are Native apps that are rendered as individual widgets in sidebar.
const JIRA = 'jira';
const FRESHDESK = 'freshdesk';
const PAGERDUTY = 'pagerduty';
const LOGMEIN = 'logmein';
const PIVOTAL_TRACKER = 'pivotal_tracker';

// NATIVE_APPS - rendered inside REQ_INFO widget
const SFB = 'sfb';
const SKYPE = 'skype';
const OFFICE365 = 'office365';
const SALESFORCE = 'salesforce';
const CTI = 'cti';

// NATIVE_APPS - rendered inside TIME_ENTRY widget
const HARVEST = 'harvest';
const FRESHBOOKS = 'freshbooks';
const QUICKBOOKS = 'quickbooks';
const WORKFLOW_MAX = 'workflow_max';

const NATIVE_APP_WIDGETS = [
	[JIRA, 'jira-app-widget'],
	[FRESHDESK, 'freshdesk-app-widget'],
	[PAGERDUTY, 'pagerduty-app-widget'],
	[LOGMEIN, 'logmein-app-widget'],
	[PIVOTAL_TRACKER, 'pivotal-tracker-app-widget']
];

// { jira: 'jira-app-widget' }
const WIDGET_ID_BY_NAME = NATIVE_APP_WIDGETS.reduce((acc, arr) => {
	acc[arr[0]] = arr[1];
	return acc;
}, {});

const APPS_AND_TOOLTIP = [
	[JIRA, 'Atlassian Jira'],
	[FRESHDESK, 'FreshDesk'],
	[PAGERDUTY, 'Pagerduty'],
	[LOGMEIN, 'Logmein rescue'],
	[PIVOTAL_TRACKER, 'Pivotal tracker'],
	[SFB, 'Skype for Business'],
	[SKYPE, 'Skype'],
	[OFFICE365, 'Office 365'],
	[SALESFORCE, 'Salesforce'],
	[HARVEST, 'Harvest'],
	[FRESHBOOKS, 'Freshbooks'],
	[QUICKBOOKS, 'Quickbooks'],
	[WORKFLOW_MAX, 'Workflowmax']
];

// { jira: 'Atlassian Jira' }
const TOOLTIP_BY_APP = APPS_AND_TOOLTIP.reduce((acc, arr) => {
	acc[arr[0]] = arr[1];
	return acc;
}, {});

const NON_SR_NATIVE_APPS = ['logmein', 'pivotal_tracker'];
// Deprecated apps - bomgar, google_hangouts, sugarcrm

const APPLICATION_WIDGET_ICON = {
	id: '',
	svgName: '',
	widgetClass: 'tcpr-quick-icon',
	tooltipText: '',
	tooltipClass: 'info-tooltip-container quick-action-tooltip'
};

export {
	WIDGET_SIDEBAR, WIDGET_ID_BY_NAME,
	JIRA, FRESHDESK, PAGERDUTY,
	LOGMEIN, PIVOTAL_TRACKER,
	OFFICE365, SKYPE, SALESFORCE, SFB, CTI,
	HARVEST, FRESHBOOKS, QUICKBOOKS, WORKFLOW_MAX,
	APPS_AND_TOOLTIP, TOOLTIP_BY_APP, NON_SR_NATIVE_APPS, APPLICATION_WIDGET_ICON
};
