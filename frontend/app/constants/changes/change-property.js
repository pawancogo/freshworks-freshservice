import { CHANGE_FIELDS_MAP } from './module-config';

const CHANGE_EXCLUDED_FIELDS = ['default_workspace', 'default_requester', 'default_fr_due_by', 'default_subject', 'default_description', 'custom_content', 'default_change_window'];

const DEFAULT_CATEGORY = 'default_category';

const CHANGE_DETAILS_PROPERTY_FORM = 'CHANGE_DETAILS_PROPERTY_FORM';
const CHANGE_NEW_FORM = 'CHANGE_NEW_FORM';

const CHANGE_DETAILS_FIELDS_MAP = {...CHANGE_FIELDS_MAP, ...{ custom_number: 'text-field' }};

const  CHANGE_MATCHING_WINDOW_DETAILS_PAYLOAD = ({ stats }) => {
	return {
		id: stats?.change_id,
	}
}

export {
	CHANGE_EXCLUDED_FIELDS,
	CHANGE_DETAILS_FIELDS_MAP,
	DEFAULT_CATEGORY,
	CHANGE_DETAILS_PROPERTY_FORM,
	CHANGE_MATCHING_WINDOW_DETAILS_PAYLOAD,
	CHANGE_NEW_FORM
};
