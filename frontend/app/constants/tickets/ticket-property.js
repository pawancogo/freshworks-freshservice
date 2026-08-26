import { TICKET_FIELDS_MAP } from "./module-config";

const TICKET_EXCLUDED_FIELDS = ['default_requester', 'default_due_by', 'default_fr_due_by', 'default_subject', 'default_description', 'custom_content', 'default_xla_score', 'default_experience_score_level'];

const DEFAULT_CATEGORY = "default_category";

const TICKET_DETAILS_FIELDS_MAP = {...TICKET_FIELDS_MAP, ...{default_ticket_type: 'power-select-field', custom_number: 'text-field' }};

export {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DETAILS_FIELDS_MAP,
	DEFAULT_CATEGORY
};
