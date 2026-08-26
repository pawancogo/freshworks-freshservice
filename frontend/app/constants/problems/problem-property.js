import { PROBLEM_FIELDS_MAP } from './module-config';

const PROBLEM_EXCLUDED_FIELDS = ['default_requester', 'default_fr_due_by', 'default_subject', 'default_description', 'custom_content'];

const DEFAULT_CATEGORY = 'default_category';

const PROBLEM_DETAILS_FIELDS_MAP = {...PROBLEM_FIELDS_MAP, ...{ custom_number: 'text-field' }};

export {
	PROBLEM_EXCLUDED_FIELDS,
	PROBLEM_DETAILS_FIELDS_MAP,
	DEFAULT_CATEGORY
};
