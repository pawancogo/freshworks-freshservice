const appConstants = {
	'content_type': 'application/json',
	'accept_type': 'application/json',
	'app_name': 'jira',
	'method': 'get',
	'use_server_password': true
};

const URL_END_POINTS = {
	fetchProjectIssues:{
		rest_url: 'integrations/jira/projects',
		method: 'get'
	},
	linkExistingIssue:{
		rest_url: 'integrations/jira/link',
		method: 'post'
	},
	createSourceUrl:{
		rest_url: 'integrations/jira/issues',
		method: 'post'
	},
	deleteSourceUrl:{
		rest_url: 'integrations/jira/{id}',
		method: 'delete'
	},
	unlinkSourceUrl:{
		rest_url: 'integrations/jira/unlink',
		method: 'post'
	},
	fetchProjectsList: {
		request_type: 'fetch_projects'
	},
	fetchIssue: {
		request_type: 'fetch_issue'
	},
	fetchOnPremFieldsOfIssue: {
		request_type: 'fetch_onprem_fields_of_issue'
	},
	// this is the latest endpoint in the cloud version, above endpoint is deprecated for the cloud versions.
	fetchCloudFieldsOfIssue: {
		request_type: 'fetch_cloud_fields_of_issue'
	},
	getAssignableUsers: {
		request_type: 'get_assignable_users'
	}
};

const appOptions = {
	'app_name': 'jira',
	'auth_type': 'NoAuth'
};

const JIRA_FORM_SCHEMA = {
	formOptions: {
		name : 'jira-form',
		class: 'jira-create-form',
		allowRenderLikeSIC: false
	}
}

const DATA_TYPE = {
	'datetime': 'iso-date',
	'number-field': 'number',
	'date-time-split-field': 'iso-date',
	'text-field': 'string',
	'render-component': {}
}

const fieldsData = {
	'labels': {
		'originalEstimate': 'originalEstimate',
		'remainingEstimate': 'remainingEstimate'
	},
	'placeholders': {
		'arrayStringPlaceholder': 'label1, label2',
		'timetrackingPlaceholder': '1d 10h 20m'
	},
	'componentType': {
		'string': 'text-field',
		'number': 'number-field',
		'array': 'text-field',
		'priority': 'power-select-field',
		'date': 'date-field',
		'datetime': 'date-time-split-field',
		'timetracking': 'render-component',
		'option': 'text-field',
		'user': 'auto-complete',
		'account': 'text-field',
		'selectField': 'power-select-field',
		'reporter': 'auto-complete'
	},
	'optionLabelPath': {
		'name': 'name',
		'value': 'value',
		'displayName': 'displayName'
	},
	'optionValuePath': {
		'value': 'value',
		'name': 'name',
		'accountId': 'accountId',
		'id': 'id'
	},
	'fieldOptions': {
		'date': {
			allowClear: true
		},
		'datetime': {
			allowClear: true,
			required: true
		}
	},
	'defaultSelectOptions': {
		inputType: 'power-select-field',
		optionLabelPath: 'value',
	},
	'arrayStringAllowedOptions': {
		inputType: 'power-select-field',
		optionValuePath: 'id',
		placeholder: 'label1, label2',
	}
};


const TIME_TRACKING_FIELD = {
	name: 'timetracking',
	inputType: 'render-component',
	fieldOptions: {
		componentPath: 'app-components/native-integrations/jira/time-tracking-field'
	},
	fields: [{
		inputType: fieldsData.componentType['string'],
		name: 'timetracking.originalEstimate',
		placeholder: fieldsData.placeholders.timetrackingPlaceholder,	// Time Tracking is available only in english in jira
		label: 'fs.integrations.jira.original_estimate',
		editable: true,
		required: true,
		disableCamelize: true
	},
	{
		inputType: fieldsData.componentType['string'],
		name: 'timetracking.remainingEstimate',
		placeholder: fieldsData.placeholders.timetrackingPlaceholder,
		label: 'fs.integrations.jira.remaining_estimate',
		editable: true,
		required: true,
		disableCamelize: true
	}]
}

const LOCAL_ISSUE_DATA = `#{humanDisplayId} (https://{domain}/{modulePath}/{id}) - {subject}`;

const NON_MANDATORY_FIELDS = ['assignee', 'reporter', 'summary'];
const SUPPORTED_SCHEMA_TYPES = [ 'string', 'number', 'reporter', 'assignee', 'array', 'date', 'datetime', 'timetracking', 'option', 'user', 'account', 'priority'];

export { appConstants, appOptions, fieldsData, JIRA_FORM_SCHEMA, URL_END_POINTS, DATA_TYPE, TIME_TRACKING_FIELD, LOCAL_ISSUE_DATA, NON_MANDATORY_FIELDS, SUPPORTED_SCHEMA_TYPES };