const AGENT_SCOPES = {
	groupTickets    : 'group_tickets',
	allTickets      : 'all_tickets',
	assignedTickets : 'assigned_tickets',
	aclGroupTickets : 'spec_group_tickets'
};

const MINI_PARA_MAX_CHAR = 3000;
const MINI_TEXT_MAX_CHAR = 255;

const TOTAL_RECORD_LIMIT = 10000;

const SELECT_INCIDENT_DEFAULT_INCLUDE_PARAMS = 'requester';

const SELECT_INCIDENT_URLS = {
	DEFAULT_INCIDENT_LIST: 'tickets?filter=all_tickets',
	SEARCH_INCIDENT_LIST: 'search/tickets_global_search?search_term="{search_term}"',
};

// Meta fields that require ticket form fields to be loaded
const SELECT_INCIDENT_FORM_FIELDS = ['source'];

const SELECT_INCIDENT_TICKET_FIELD_LABELS = {
	due_by: 'fs.common.due',
};

export {
	AGENT_SCOPES,
	MINI_PARA_MAX_CHAR,
	MINI_TEXT_MAX_CHAR,
	TOTAL_RECORD_LIMIT,
	SELECT_INCIDENT_URLS,
	SELECT_INCIDENT_DEFAULT_INCLUDE_PARAMS,
	SELECT_INCIDENT_FORM_FIELDS,
	SELECT_INCIDENT_TICKET_FIELD_LABELS
}
