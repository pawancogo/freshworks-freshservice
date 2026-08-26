import { RELEASE_FIELDS_MAP } from './module-config';

const RELEASE_EXCLUDED_FIELDS = ['default_workspace', 'default_requester', 'default_fr_due_by', 'default_subject', 'default_description', 'custom_content'];

const DEFAULT_CATEGORY = 'default_category';

const RELEASE_EDIT_FORM = 'RELEASE_EDIT_FORM';
const RELEASE_NEW_FORM = 'RELEASE_NEW_FORM';

const RELEASE_DETAILS_FIELDS_MAP = {
	...RELEASE_FIELDS_MAP,
	...{
		default_release_type: 'power-select-field',
		custom_number: 'text-field'
	}
};

export {
	RELEASE_EXCLUDED_FIELDS,
	RELEASE_DETAILS_FIELDS_MAP,
	DEFAULT_CATEGORY,
	RELEASE_EDIT_FORM,
	RELEASE_NEW_FORM
};
