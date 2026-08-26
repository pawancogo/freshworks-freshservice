// Desc: Map of field names to their respective paths in the API
// use getAutoCompleteUrl to get the url for a field
const FIELD_NAME_TO_PATH_MAP = {
	'department_id' : 'departments',
	'requester_id': 'requesters',
	'responder_id' : 'agents',
	'tags': 'tags',
	'owner_id': 'agents',
	'group_id': 'agent_groups'
}

export {
	FIELD_NAME_TO_PATH_MAP
}
