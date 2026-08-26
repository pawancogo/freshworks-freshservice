import ENV from 'freshservice/config/environment';

const FORGOTTEN_USER_NAME = "Forgotten User";
const BLOCK_CREATING_REQ_FLAG = 'agent_cannot_add_requester';

const REQUESTER_URL = ENV.environment === 'development' ? `${ENV.APP.hostURL}/api/_/search/autocomplete/requesters` : `/api/_/search/autocomplete/requesters`;
const DEPARTMENT_URL = ENV.environment === "development" ? `${ENV.APP.hostURL}/api/_/search/autocomplete/departments` : `/api/_/search/autocomplete/departments`;
const USER_DEPARTMENT_URL = "/itil/departments/user_departments"

const EVENT_INSERT_CANNED_RESPONSE = 'insertCannedResponse';

const TICKETS = 'tickets';

const REQUESTER_ID = 'requesterId';
const DEPARTMENT_ID = 'departmentId';
const DEPARTMENT = 'department';
const DESCRIPTION = 'description';

export {
	TICKETS,
	REQUESTER_URL,
	DEPARTMENT_URL,
	FORGOTTEN_USER_NAME,
	BLOCK_CREATING_REQ_FLAG,
	USER_DEPARTMENT_URL,
	EVENT_INSERT_CANNED_RESPONSE,
	REQUESTER_ID,
	DEPARTMENT_ID,
	DEPARTMENT,
	DESCRIPTION
};
