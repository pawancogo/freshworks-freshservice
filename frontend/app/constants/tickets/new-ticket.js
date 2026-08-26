const TICKET_EXCLUDED_FIELDS = ['created_at', 'due_by', 'fr_due_by', 'xla_score', 'xla_score_level'];

const DEFAULT_CATEGORY = 'default_category';

const NEW_TICKET_FIELDS_MAP = {
	default_workspace: 'power-select-field',
	default_requester: 'auto-complete',
	default_ticket_type: 'power-select-field',
	default_source: 'power-select-field',
	default_status: 'power-select-field',
	default_urgency: 'power-select-field',
	default_impact: 'power-select-field',
	default_priority: 'power-select-field',
	default_group: 'power-select-field',
	default_agent: 'power-select-field',
	default_department: 'power-select-field',
	default_category: 'power-select-dependent-field',
	nested_field: 'power-select-dependent-field',
	default_tags: 'auto-complete',
	default_due_by: 'checkbox-group',
	default_fr_due_by: 'checkbox-group',
	default_description: 'textarea-field',
	default_subject: 'text-field',
	default_planned_start_date: 'date-time-field',
	default_planned_end_date: 'date-time-field',
	default_planned_effort: 'text-field',

	custom_dropdown: 'power-select-field',
	custom_multi_select_dropdown: 'multi-select-dropdown-field',
	custom_text: 'text-field',
	custom_paragraph: 'textarea-field',
	custom_checkbox: 'checkbox-field',
	custom_date: 'date-time-field',
	custom_number: 'text-field',
	custom_decimal: 'text-field',
	custom_content: 'static-rich-text-field',
	custom_lookup: 'auto-complete',
	custom_multi_lookup: 'auto-complete'
};

const TICKET_DEFAULT_SELECTED_OPTIONS = {
	status: 2, 		// 'Open'
	impact: 1,		// 'Low'
	urgency: 1,		// 'Low'
	priority: 1,	// 'Low'
	source: 3		// 'Phone'
};

const MAJOR_INCIDENT_DEFAULT_SELECTED_OPTIONS = {
	impact: 3,		// 'High'
	urgency: 3,		// 'High'
	priority: 4,	// 'Urgent'
};

const RENDER_TYPES = {
	fullPage: 'full-page',
	sideModal: 'side-modal',
	childTicketAssociationFlow: 'child-ticket-association-flow'
};

// Non resettable fields
const NO_CLEAR_OPTION_FIELDS = [
	'default_source',
	'default_status',
	'default_urgency',
	'default_impact',
	'default_priority'
];

const SUBMIT_OPTIONS_HASH = {
	"saveAndNew" : "mkpSubmitNewHidden",
	"saveAndClose": "mkpSubmitCloseHidden",
	"saveAndResolve": "mkpSubmitResolveHidden"
};

export {
	TICKET_EXCLUDED_FIELDS,
	NEW_TICKET_FIELDS_MAP,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	DEFAULT_CATEGORY,
	NO_CLEAR_OPTION_FIELDS,
	SUBMIT_OPTIONS_HASH,
	RENDER_TYPES,
	MAJOR_INCIDENT_DEFAULT_SELECTED_OPTIONS
};
