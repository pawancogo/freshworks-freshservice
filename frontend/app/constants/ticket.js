// TODO: Priority values to be consumed via ticket service
// 	     using ticket_form_fields data instead of hardcoded constant here

const TICKET_PRIORITY = [
	[1, 'LOW', 'fs.tickets.priority.low'],
	[2, 'MEDIUM', 'fs.tickets.priority.medium'],
	[3, 'HIGH', 'fs.tickets.priority.high'],
	[4, 'URGENT', 'fs.tickets.priority.urgent'],
];

// { 1: 'fs.tickets.priority.low', ...  }
const TICKET_PRIORITY_BY_KEY = TICKET_PRIORITY.reduce((acc, arr) => {
	acc[arr[0]] = arr[2];
	return acc;
}, {});

// { 'LOW': 1, 'MEDIUM': 2, 'HIGH': 3, 'URGENT': 4  }
const TICKET_PRIORITY_KEY_BY_VALUE = TICKET_PRIORITY.reduce((acc, arr) => {
	acc[arr[1]] = arr[0];
	return acc;
}, {});

// { 1: 'LOW', 2: 'MEDIUM', 3: 'HIGH', 4: 'URGENT' }
const TICKET_PRIORITY_VALUE_BY_KEY = TICKET_PRIORITY.reduce((acc, arr) => {
	acc[arr[0]] = arr[1];
	return acc;
}, {});

// Friendly status
const TICKET_LABEL = [
	// [key, value, translated string]
	[
		'customer_responded',
		'customer_responded',
		'fs.tickets.friendly_status.customer_responded',
	],
	['overdue', 'overdue', 'fs.tickets.friendly_status.overdue'],
	['new', 'new', 'fs.tickets.friendly_status.new'],
	['elapsed', 'elapsed', 'fs.tickets.friendly_status.elapsed'],
	['resolved', 'resolved', 'fs.tickets.friendly_status.resolved'],
	[
		'customer_responded_overdue',
		'customer_responded_overdue',
		'fs.tickets.friendly_status.customer_responded_overdue',
	],
];

// { 'customer_responded': 'fs.tickets.friendly_status.customer_responded', ... }
const TICKET_LABEL_BY_KEY = TICKET_LABEL.reduce((acc, arr) => {
	acc[arr[0]] = arr[2];
	return acc;
}, {});

// { 'overdue': 'overdue'}
const TICKET_LABEL_VALUE_BY_KEY = TICKET_LABEL.reduce((acc, arr) => {
	acc[arr[0]] = arr[1];
	return acc;
}, {});

// Default only. Custom statuses are available via moduleField service.
const TICKET_STATUSES = {
	2: 'Open',
	3: 'Pending',
	4: 'Resolved',
	5: 'Closed',
};

const OVERDUE_STATES = [
	'overdue',
	'customer_responded_overdue'
]

const RESOLVED_STATES = [
	'Resolved',
	'Closed'
]

// Default statuses only.
const TICKET_STATUS_KEY_BY_VALUE = Object.keys(TICKET_STATUSES).reduce(
	(acc, value) => {
		acc[TICKET_STATUSES[value].toUpperCase()] = +value;
		return acc;
	},
	{}
);

const TICKET_CUSTOM_SOURCE_KEY = 'custom_source';

const SERVICE_REQUEST = 'Service Request';
const MAJOR_INCIDENT = 'Major Incident';
const INCIDENT = 'Incident';

const SR_TYPES = [
	SERVICE_REQUEST,
	'Case',
	'Query',
	'Issue',
	'Request'
];

const SR_TYPE_IDS = [2, 4, 5, 6, 7];

const ALERT_SOURCE_ID = 14;
const JOURNEY_SOURCE_ID = 19;
const FIREHYDRANT_SOURCE_ID = 20;

const URLS = {
	DEPARTMENT_SEARCH: '/search/autocomplete/departments',
	GROUP_SEARCH: '/api/_/groups/autocomplete',
	TAGS_SEARCH: '/search/autocomplete/tags',
	TICKET_FORM_FIELDS: ' /api/_/ticket_form_fields',
	TICKET_HEADERS_FETCH_URL: 'tickets/headers',
	CANNED_RESPONSES_EDIT: `/helpdesk/canned_responses/folders/%@/responses/%@/edit`,
	CANNED_RESPONSES_FOLDERS: 'helpdesk/canned_responses/folders',
	WORKSPACE_CANNED_RESPONSES_FOLDERS: '/admin/canned_responses/folders',
	CANNED_RESPONSE_SINGLE_FETCH: `canned_responses/{id}`,
	CANNED_RESPONSE_FETCH_TICKET_DETAILS: `canned_responses/{id}?ticket_id={ticketId}`,
	CANNED_RESPONSE_FETCH_WITH_PARSE_PLACE_HOLDERS: `canned_responses/{id}?new_ticket={isNewTicket}`,
	NEW_TICKET: '/a/tickets/new',
	SUPPORT_TICKET: `${window.location.origin}/support/tickets`,
	FRESHDESK_TICKET: `channel/freshdesk/tickets/%@/ticket_freshdesk?ember_api=true`,
	FRESHDESK_TICKET_CONVERSATION: `channel/freshdesk/tickets/%@/freshdesk-conversations`,
	TICKET_EMAIL_FAILURES: `tickets/{moduleId}/outgoing-email-failures`,
	DISMISS_TICKET_EMAIL_FAILURES: `tickets/{moduleId}/outgoing-email-failures/dismiss`,
	TICKET_ASSOCIATION_FIELDS: 'ticket-association-fields',
};

// BE specific
URLS.ticket_support_portal = URLS.SUPPORT_TICKET;

const DEFAULT_FILTERS_WITHOUT_ALTERATION = [
	'urgency',
	'priority',
	'impact',
	'source',
	'ticket_type'
];

const DEFAULT_FILTERS = {
	dueBy			: 'due_by',
	frDueBy			: 'fr_due_by',
	createdAt		: 'created_at',
	yesterday		: 'yesterday',
	today			: 'today',
	tomorrow: 'tomorrow',
	week : 'week',
	month : 'month',
	year: 'year',
	status			: 'status',
	tags			: 'tags',
	requesterId		: 'requester_id',
	responderId		: 'responder_id',
	departmentId	: 'department_id',
	category		: 'category',
	subCategory		: 'sub_category',
	itemCategory	: 'item_category',
	groupId			: 'group_id',
	workspaceId		: 'workspace_id',
	createdBy       : 'created_by',
	plannedStartDate: 'planned_start_date',
	plannedEndDate: 'planned_end_date',
	statusPageRefId: 'status_page_incident_id'
};

// Default source id for Portal (matches backend TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal])
const PORTAL_SOURCE_ID = 2;

const TICKET_SOURCE_MAPPING = {
	1: 	{ name: 'email', 			icon: 'mail-box'},
	2: 	{ name: 'portal',  			icon: 'globe' },
	3: 	{ name: 'phone',  			icon: 'phone-mobile' },
	4: 	{ name: 'chat',  			icon: 'chat' },
	5: 	{ name: 'feedback-widget', 	icon: 'feedback-widget' },
	6: 	{ name: 'yammer', 			icon: 'yammer' },
	7: 	{ name: 'aws-cloudwatch', 	icon: 'aws-cloudwatch' },
	8: 	{ name: 'pagerduty', 		icon: 'pagerduty' },
	9: 	{ name: 'walkup', 			icon: 'walkup' },
	10: { name: 'slack', 			icon: 'slack' },
	11: { name: 'chatbot', 			icon: 'chatbot' },
	12: { name: 'workplace', 		icon: 'workplace' },
	13: { name: 'onboarding', 		icon: 'eob' },
	14: { name: 'alerts', 			icon: 'alerts' },
	15: { name: 'ms_teams', 		icon: 'ms-teams' },
	16: { name: 'freshdesk', 		icon: 'freshdesk' },
	17: { name: 'knowledge_cues', 	icon: 'solutions' }
};

const CUSTOM_SOURCE_ICON = 'custom-source';

const APPROVAL_STATUS_KEY = 'approvalStatus';

const TICKET_TYPE_MAPPING = {
	"Incident": {
		icon: "tickets",
		prefix: "INC",
		type: 'incident'
	},
	"Major Incident": {
		icon: "mi-ticket",
		prefix: "MI",
		type: 'major_incident'
	},
	"Service Request": {
		icon: "cart",
		prefix: "SR",
		type: 'service_request'
	},
	"Alert": {
		icon: "alerts",
		prefix: "ALT",
		type: 'alert'
	},
	"Case": {
		icon: "cart",
		prefix: "CASE",
		type: 'case'
	},
	"Query": {
		icon: "cart",
		prefix: "QUERY",
		type: 'query'
	},
	"Issue": {
		icon: "cart",
		prefix: "ISSUE",
		type: 'issue'
	},
	"Request": {
		icon: "cart",
		prefix: "REQ",
		type: 'request'
	}
};

const PLACEHOLDER_EXCLUDED_TICKET_FORM_FIELDS = ['requester', 'agent', 'workspace_id', 'created_at', 'due_by', 'fr_due_by', 'tags', 'watcher_ids', 'share_type'];

const DYNAMIC_PLACEHOLDERS_DROPDOWN_TICKET_FORM_FIELDS = [
  {
		name: 'category',
		nestedFields: ['sub_category', 'item_category'],
  },
];

const TICKET_SHOW_DEFAULT_INCLUDE_PARAM = 'requester,stats,phone,feedback,ticket_status';

export {
	TICKET_PRIORITY,
	TICKET_PRIORITY_BY_KEY,
	TICKET_PRIORITY_KEY_BY_VALUE,
	TICKET_PRIORITY_VALUE_BY_KEY,
	TICKET_LABEL,
	TICKET_LABEL_BY_KEY,
	TICKET_LABEL_VALUE_BY_KEY,
	TICKET_STATUSES,
	TICKET_STATUS_KEY_BY_VALUE,
	URLS,
	SR_TYPES,
	SR_TYPE_IDS,
	ALERT_SOURCE_ID,
	FIREHYDRANT_SOURCE_ID,
	OVERDUE_STATES,
	RESOLVED_STATES,
	DEFAULT_FILTERS_WITHOUT_ALTERATION,
	DEFAULT_FILTERS,
	PORTAL_SOURCE_ID,
	TICKET_SOURCE_MAPPING,
	CUSTOM_SOURCE_ICON,
	TICKET_TYPE_MAPPING,
	TICKET_CUSTOM_SOURCE_KEY,
	APPROVAL_STATUS_KEY,
	PLACEHOLDER_EXCLUDED_TICKET_FORM_FIELDS,
	JOURNEY_SOURCE_ID,
	SERVICE_REQUEST,
	MAJOR_INCIDENT,
	INCIDENT,
	DYNAMIC_PLACEHOLDERS_DROPDOWN_TICKET_FORM_FIELDS,
	TICKET_SHOW_DEFAULT_INCLUDE_PARAM
};
