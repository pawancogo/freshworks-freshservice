
const OPTIONS = {
	'app_name': 'Harvest',
	'auth_type': 'NoAuth',
	'content_type': 'application/json',
	'accept_type': 'application/json',
	'use_server_password': true
}

const HARVEST_FORM_SCHEMA = {
	formOptions: {
		name : 'harvest-timeentry',
		class: 'ember-form'
	},
	fields	: [
		{
			name           : 'client',
			label          : 'fs.integrations.time_entry_apps.client',
			optionValuePath: 'id',
			optionLabelPath: 'name',
			inputType      : 'power-select-field',
			editable       : true,
			renderInPlace  : true
		},
		{
			name           : 'project',
			label          : 'fs.integrations.time_entry_apps.project',
			optionValuePath: 'id',
			optionLabelPath: 'name',
			inputType      : 'power-select-field',
			editable       : true,
			renderInPlace  : true
		},
		{
			name           : 'task',
			label          : 'fs.integrations.time_entry_apps.task',
			optionValuePath: 'id',
			optionLabelPath: 'name',
			inputType      : 'power-select-field',
			editable       : true,
			renderInPlace  : true
		},
	]
};

const URL_END_POINTS = {
	addEntry: {
		rest_url: 'daily/add',
		method: 'post'
	},
	deleteTimeEntry: {
		rest_url : 'daily/delete/{remoteId}',
		method : 'delete',
	},
	updateTimeEntry: {
		rest_url : 'daily/update/{remoteId}',
		method : 'post'
	},
	createTask: {
		rest_url : '/projects/{projectId}/task_assignments/add_with_create_new_task',
		method : 'post'
	},
	fetchTask: {
		rest_url : '/tasks',
		method : 'get',
	},
	clientField: {
		rest_url : 'daily',
		method : 'get',
	},
	loginUrl: {
		rest_url: '{domain}/integrations/user_credentials?id=harvest',
		method : 'post'
	},
	toggleTimeEntry: {
		rest_url:'daily/timer/{remoteId}',
		method:'get'
	}

};

	export { HARVEST_FORM_SCHEMA, OPTIONS, URL_END_POINTS };