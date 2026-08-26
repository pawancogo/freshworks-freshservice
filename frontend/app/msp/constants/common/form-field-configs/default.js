import { SEARCH_QUERY } from 'freshservice/constants/workspace-strategies';

const MSP_AUTOCOMPLETE_CONTACT_FIELDS = [
	'requester_department_ids',
	'requester_location_id',
	'requester_requester_group_ids',
];

const LOOKUP_SEARCH_CONFIG = {
	[SEARCH_QUERY.BELONGS_TO]: 'belongs_to_workspace_id',
	[SEARCH_QUERY.WORKSPACE_AS_PARAM]: 'workspace_id',
}

export { 
	MSP_AUTOCOMPLETE_CONTACT_FIELDS,
	LOOKUP_SEARCH_CONFIG
};
