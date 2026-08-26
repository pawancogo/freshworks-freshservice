const URL_END_POINTS = {
	fetchStory: {
		rest_url: `services/v5/projects/{storyUrl}`,
		method: 'get'
	},
	fetchProjects: {
		rest_url: `services/v5/projects`,
		method: 'get'
	},
	createStory: {
		rest_url: `services/v5/projects/{projectId}/stories`,
		method: 'post'
	},
	getWebhooks: {
		rest_url: `services/v5/projects/{projectId}/webhooks`,
		method: 'get'
	},
	setWebhooks: {
		rest_url: `services/v5/projects/{projectId}/webhooks`,
		method: 'post'
	},
	updateConfig: {
		rest_url: `{domain}/integrations/pivotal_tracker/update_config?project_id={project_id}&story_id={story_id}&application_id={application_id}&ticket_id={ticketId}&story_name={name}&story_url={url}&project_name={project_name}&story_type={story_type}`,
		method: 'post'
	}
};

const APP_NAME = 'pivotal_tracker';
const APP_OPTIONS = {
	'app_name': APP_NAME,
	'use_server_password': 'true',
	'auth_type': 'NoAuth'
};

const WEBHOOK_VALUE = '/integrations/pivotal_tracker/pivotal_updates';

const PT_FORM_SCHEMA = {
	formOptions: {
		name : 'pt-form',
		class: 'pt-create-form'
	},
	fields: [
		{
			name           : 'project',
			label          : 'fs.integrations.pivotal_tracker.project',
			optionLabelPath: 'name',
			inputType      : 'power-select-field',
			editable       : true,
			required       : true,
			renderInPlace  : true
		},
		{
			name           : 'storyType',
			label          : 'fs.integrations.pivotal_tracker.story_type',
			optionValuePath: 'value',
			optionLabelPath: 'name',
			inputType      : 'power-select-field',
			editable       : true,
			required       : true,
			renderInPlace  : true,
			getChoices     : [
				{value: 'feature', name: 'fs.integrations.pivotal_tracker.feature'},
				{value: 'bug', name: 'fs.integrations.pivotal_tracker.bug'},
				{value: 'chore', name: 'fs.integrations.pivotal_tracker.chore'},
				{value: 'release', name: 'fs.integrations.pivotal_tracker.release'},
			]
		},
		{
			name           : 'name',
			label          : 'fs.integrations.pivotal_tracker.name',
			optionValuePath: 'id',
			optionLabelPath: 'name',
			inputType      : 'text-field',
			editable       : true,
			required       : true,
			renderInPlace  : true
		},
		{
			name           : 'description',
			label          : 'fs.integrations.pivotal_tracker.description',
			optionValuePath: 'id',
			optionLabelPath: 'name',
			inputType      : 'textarea-field',
			editable       : true,
			renderInPlace  : true
		}
	]
}

	export { APP_OPTIONS, PT_FORM_SCHEMA, URL_END_POINTS, WEBHOOK_VALUE};