import { AUDIENCE_STRINGS } from 'freshservice/constants/dashboard/announcement-widget';
const {
	EVERYONE,
	AGENTS_ONLY,
	GROUPED_VISIBILITY,
	REQUESTERS_ONLY,
	ALL,
	GROUPS,
	SPECIFIC_CLIENTS,
	NONE
} = AUDIENCE_STRINGS;

const INTL_ANNOUNCEMENTS_PREFIX = 'fs.dashboard.announcements.';

const VISIBILITY = {
	[ALL] : {
		[ALL]: EVERYONE,
		[NONE]: AGENTS_ONLY,
		[GROUPS]: GROUPED_VISIBILITY,
		[SPECIFIC_CLIENTS]: GROUPED_VISIBILITY
	},
	[GROUPS]: {
		[ALL]: GROUPED_VISIBILITY,
		[NONE]: GROUPED_VISIBILITY,
		[GROUPS]: GROUPED_VISIBILITY,
		[SPECIFIC_CLIENTS]: GROUPED_VISIBILITY
	},
	[NONE]: {
		[ALL]: REQUESTERS_ONLY,
		[NONE]: NONE,
		[GROUPS]: GROUPED_VISIBILITY,
		[SPECIFIC_CLIENTS]: GROUPED_VISIBILITY
	}
};

const MSP_AUDIENCE_FORM_SCHEMA = {
	fields: [
		{
			name: 'agents',
			inputType: 'radio-field',
			optionValuePath: 'value',
			optionLabelPath: 'label',
			getChoices: [
				{
					value: AUDIENCE_STRINGS.NONE,
					label: 'fs.common.none'
				}, {
					value: AUDIENCE_STRINGS.ALL,
					label: 'fs.common.all_agents'
				}, {
					value: AUDIENCE_STRINGS.GROUPS,
					label: `${INTL_ANNOUNCEMENTS_PREFIX}agent_groups`
				}
			],
			editable: true,
			label: 'fs.common.agents'
		},
		{
			name: 'agentGroupData',
			inputType: 'auto-complete',
			link: '/api/_/groups/autocomplete',
			optionTargetPath: 'groups',
			optionLabelPath: 'value',
			editable: true,
			renderInPlace: true,
			fieldOptions: {
				multiple: true
			},
			placeholder: `${INTL_ANNOUNCEMENTS_PREFIX}search_agent_groups`,
			fieldClasses: 'dependent-field'
		},
		{
			name: 'requesters',
			inputType: 'render-component',
			label: 'fs.modules.Contacts',
			fieldOptions: {
				componentPath: 'module-dashboard/announcement-widget/form/audience/contacts',
				specificClientsSchema	: {
					link: '/search/autocomplete/workspaces?state=active',
					label: 'fs.common.select_clients',
					placeholder: 'fs.common.search_clients',
					optionLabelPath: 'name',
					optionTargetPath: 'results',
					renderInPlace: true,
					required: true,
					fieldOptions: {
						componentPath: 'form-fields/autocomplete-control-model',
						optionsComponent: 'ui-components/dropdown/workspace/select-option',
						multiple: true,
						creatable: false
					}
				},
				options: [
					{
						value: AUDIENCE_STRINGS.NONE,
						label: 'fs.common.none'
					}, {
						value: AUDIENCE_STRINGS.ALL,
						label: 'fs.common.all_clients_contacts'
					}, {
						value: AUDIENCE_STRINGS.SPECIFIC_CLIENTS,
						label: 'fs.common.specific_clients_contacts'
					}, {
						value: AUDIENCE_STRINGS.GROUPS,
						label: 'fs.common.contact_groups'
					}
				]
			}
		}
	]
};

const MSP_CHANNEL_FORM_SCHEMA = {
	fields: [{
		name: 'portal',
		inputType: 'render-component',
		fieldOptions: {
			componentPath: 'module-dashboard/announcement-widget/form/channel/card/main'
		}
	}, {
		name: 'email',
		inputType: 'render-component',
		fieldOptions: {
			componentPath: 'module-dashboard/announcement-widget/form/channel/card/main'
		},
		fields: [
			{
				inputType: 'checkbox-field',
				label: `${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.all_selected_audience`,
				name: 'additionalConfig.email_all_audience',
				editable: true,
				renderInPlace: true,
				disableCamelize: true
			},
			{
				inputType: 'auto-complete',
				label: `${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.add_additional_email`,
				name: 'additional-emails',
				editable: true,
				renderInPlace: true,
				optionLabelPath: 'value',
				optionValuePath: 'value',
				placeholder: `${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.additional_email_placeholder`,
				fieldOptions: {
					multiple: true,
					creatable: true,
					allowCreateOnBlur: true,
					allowCommaSeparatedValues: true,
					searchMessage: `${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.search_email_message`
				}
		}]
	}]
}

export {
	VISIBILITY,
	MSP_AUDIENCE_FORM_SCHEMA,
	MSP_CHANNEL_FORM_SCHEMA
}
