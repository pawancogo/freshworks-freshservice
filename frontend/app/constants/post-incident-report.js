const PIR_STATE_DETAILS = {
	1: {
		state: 1,
		changeableStates: [1, 2],
		stateClass: 'light',
		labelKey: 'fs.tickets.post_incident_report.state.draft',
	},
	2: {
		state: 2,
		changeableStates: [1, 4],
		stateClass: 'success',
		labelKey: 'fs.tickets.post_incident_report.state.published',
	},
};

const PIR_APPROVAL_STATE_OPTIONS = {
	0: {
		state: 0,
		stateClass: 'blue',
		labelKey: 'fs.common.approval.status.approval_requested',
	},
	1: {
		state: 1,
		stateClass: 'success',
		labelKey: 'fs.common.approval.status.approved',
	},
	2: {
		state: 2,
		stateClass: 'error',
		labelKey: 'fs.common.approval.status.rejected',
	},
	3: {
		state: 3,
		stateClass: 'warning',
		labelKey: 'fs.common.approval.status.approval_cancelled',
	},
	4: {
		state: 4,
		stateClass: 'light',
		labelKey: 'fs.common.approval.status.not_requested',
	},
};

const EXPORT_DOC_FORMATS = [
	{
		fileType: 'pdf',
		labelKey: 'fs.tickets.post_incident_report.export.pdf',
	},
	{
		fileType: 'docx',
		labelKey: 'fs.tickets.post_incident_report.export.docx',
	},
];

const FREDDY_STATES = {
	NOT_INITIATED: 1,
	IN_PROGRESS: 2,
	COMPLETED: 3,
};

const FREDDY_CALLBACK_ERROR_RESPONSE = {
	TOO_MANY_REQUESTS:
		'fs.tickets.post_incident_report.freddy.errors.too_many_requests',
	BAD_REQUEST: 'fs.tickets.post_incident_report.freddy.errors.bad_request',
	BAD_GATEWAY: 'fs.tickets.post_incident_report.freddy.errors.bad_gateway',
	UNKNOWN_ERROR: 'fs.tickets.post_incident_report.freddy.errors.bad_request',
	RESPONSE_NOT_FOUND:
		'fs.tickets.post_incident_report.freddy.errors.bad_gateway',
	INVALID_DATA: 'fs.tickets.post_incident_report.freddy.errors.invalid_data',
	RESPONSIBLE_AI_POLICY_VIOLATION:
		'freddy_ai_common.errors.responsible_ai_policy_violation',
};

const FREDDY_ERROR_RESPONSE = {
	unknown: 'fs.tickets.post_incident_report.freddy.errors.bad_request',
	resource_not_found:
		'fs.tickets.post_incident_report.freddy.errors.bad_gateway',
};

const PIR_STATE = {
	draft: 1,
	published: 2,
};

const PIR_APPROVAL_API_URLS = {
	GROUP_CREATE: `{sourceModuleName}/{sourceId}/{moduleName}/{itemId}/approval-groups`,
	CANCEL: `{sourceModuleName}/{sourceId}/{module}/{item_id}/approvals/{id}/cancel`,
	RESEND: `{sourceModuleName}/{sourceId}/{module}/{item_id}/approvals/{id}/resend`,
	CANCEL_GROUP: `{sourceModuleName}/{sourceId}/{moduleName}/{displayId}/approval-groups/{approvalGroupId}/cancel`,
	CHAIN_UPDATE: `{sourceModuleName}/{sourceId}/{moduleName}/{displayId}/approval-chains/{id}`,
	GROUP_UPDATE: `{sourceModuleName}/{sourceId}/{moduleName}/{itemId}/approval-groups/{groupId}`,
	CHAIN_CANCEL: `{sourceModuleName}/{sourceId}/{moduleName}/{id}/approval-chains/{approvalChainId}/cancel`,
	UPDATE_APPROVAL_URL:
		'{sourceModuleName}/{sourceId}/{moduleName}/{displayId}/approvals/{id}',
	UPDATE_APPROVAL_MODULE_URL:
		'{sourceModuleName}/{sourceId}/{moduleName}/{displayId}/approvals/{id}',
	USERS_FETCH_URL: '{sourceModuleName}/{sourceId}/{moduleName}/reviewers',
	SHARE_URL: `{sourceModuleName}/{sourceId}/{moduleName}/{itemId}/sharers?fields=id`,
};

export {
	EXPORT_DOC_FORMATS,
	FREDDY_STATES,
	FREDDY_ERROR_RESPONSE,
	FREDDY_CALLBACK_ERROR_RESPONSE,
	PIR_APPROVAL_STATE_OPTIONS,
	PIR_STATE,
	PIR_STATE_DETAILS,
	PIR_APPROVAL_API_URLS,
};
