import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import { getMaxDate } from 'freshservice/constants/date-time';

const FORM_TABS = ['basics', 'schedule', 'audience', 'channel'];
const FORM_COMPONENT_PREFIX = 'module-dashboard/announcement-widget/form/';
const VISIBLE_TILL_HINT_COMPONENT_PATH = "module-dashboard/announcement-widget/form/end-date-hint";
const SLACK_PUBLISH_OPTIONS_HINT = "module-dashboard/announcement-widget/form/slack-publish-options-hint";
const WORKSPACE_HINT_COMPONENT_PATH = "module-dashboard/announcement-widget/form/managed-by-hint";
const SCHEDULE_MIN_INTERVAL = 15;
const SLACK_WS_ENDPOINT = 'slack/workspaces';
const SLACK_GROUPS_ENDPOINT = 'servicebot/slack-groups';
const SERVICEBOT_USER_ENDPOINT = 'servicebot/channel-user';
const INTL_ANNOUNCEMENTS_PREFIX = 'fs.dashboard.announcements.';

const TAB_INDEX_MAP = {}; //Tab name to Index mapping Eg: schedule -> 1
const ERROR_TABS_INIT = {}; //Tab name to hasError mapping Eg: schedule -> true (default to false)

FORM_TABS.forEach((tab, index)=> {
	TAB_INDEX_MAP[tab] = index;
	ERROR_TABS_INIT[tab] = false;
});

const BASICS_FORM_SCHEMA = {
	fields: [{
			inputType: 'text-field',
			name: 'title',
			editable: true,
			label: 'fs.common.title',
			required: true,
			placeholder: `${INTL_ANNOUNCEMENTS_PREFIX}form.title_placeholder`,
			fieldClasses: 'announcement-title-input'
	}, {
		inputType: 'textarea-field',
		name: 'bodyHtml',
		fieldOptions: { ...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions, height: 170 },
		editable: true,
		label: 'fs.common.description',
		required: true
	}]
};

const WORKSPACE_FIELD = (options, isEditable, isHidden, intl) =>({
	name: 'workspaceId',
	label: intl.t('fs.dashboard.announcements.form.managed_by'),
	placeholder: intl.t('fs.form.dropdown.select'),
	inputType: 'power-select-field',
	required: true,
	editable: isEditable,
	renderInPlace: true,
	hint: true,
	optionValuePath: 'id',
	optionLabelPath: 'name',
	fieldOptions: {
		optionsComponent: 'ui-components/dropdown/workspace/select-option',
		selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
	},
	getChoices: options,
	hidden: isHidden
})

const SCHEDULE_FORM_SCHEMA = (accountDateFormat, isTwentyFourHrFormat, intl, momentService) =>{
	let minDate = momentService.moment(momentService.moment().format('YYYY-MM-DD'));
	let maxDate = getMaxDate(5);

	return  {
		fields: [{
			inputType: 'date-time-split-field',
			name: 'visibleFrom',
			editable: true,
			label: intl.t('fs.common.start_date'),
			required: true,
			fieldOptions:{
				dateFormat: accountDateFormat,
				allowClear: true,
				minDate,
				maxDate,
				firstOption: '00:00',
				lastOption: '00:00',
				step: '00:15',
				twentyFourHrFormat: isTwentyFourHrFormat,
				placeholder: accountDateFormat
			}
		}, {
			inputType: 'date-time-split-field',
			name: 'visibleTill',
			editable: true,
			label: intl.t('fs.common.end_date'),
			hint: true,
			fieldClasses: "visible-till",
			fieldOptions:{
				dateFormat: accountDateFormat,
				allowClear: true,
				minDate,
				maxDate,
				firstOption: '00:00',
				lastOption: '00:00',
				step: '00:15',
				twentyFourHrFormat: isTwentyFourHrFormat,
				placeholder: accountDateFormat
			}
		}]
	}
}

const SLACK_PUBLISH_OPTIONS={
	'USER': 'user',
	'BOT': 'bot'
}

const CHANNEL_FORM_SCHEMA = (currentAccount) => {
	return {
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
			}, {
				name: 'slack',
				inputType: 'render-component',
				fieldOptions: {
					componentPath: 'module-dashboard/announcement-widget/form/channel/card/main'
				},
				fields:[{
					disableCamelize: true,
					required: true,
					name: 'additionalConfig.slack.workspace_id',
					label: 'fs.common.placeholders.workspace',
					inputType: 'power-select-field',
					fieldClasses: "va-groups",
					editable: true,
					optionValuePath: 'id',
					optionLabelPath: 'name',
					renderInPlace: true,
					getChoices:[]
			},{
				disableCamelize: true,
				name: 'additionalConfig.slack.channel_ids',
				label: `${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.post_in_slack_channel`,
				inputType: 'multi-select-dropdown-field',
				fieldClasses: "va-groups",
				editable: true,
				optionValuePath: 'id',
				optionLabelPath: 'realm_channel_name',
				renderInPlace: true,
				fieldOptions: {
						multiple: true,
						creatable: false
				},
				getChoices:[]
		},{
				name: 'additionalConfig.slack.publish_type',
				label: `${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.publish_type_label`,
				hint: true,
				optionValuePath : 'id',
				optionLabelPath : 'value',
				inputType: 'radio-field',
				disableCamelize: true,
				editable: false,
				getChoices: [{ id: SLACK_PUBLISH_OPTIONS.BOT, value: `${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.post_as_bot` }, { id: SLACK_PUBLISH_OPTIONS.USER, value: `${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.post_as_yourself` }]
			}]
		}]
	}
};

// visibility options and radio group values
const AUDIENCE_STRINGS = {
	EVERYONE: 'everyone',
	AGENTS_ONLY: 'agents_only',
	GROUPED_VISIBILITY: 'grouped_visibility',
	REQUESTERS_ONLY: 'requesters_only',
	SPECIFIC_CLIENTS: 'specific_clients',
	NONE: 'none',
	ALL: 'all',
	GROUPS: 'groups',
	ALL_AGENTS: 'all_agents',
	ALL_REQUESTERS: 'all_requesters'
};

const AUDIENCE_FORM_SCHEMA = {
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
			inputType: 'radio-field',
			optionValuePath: 'value',
			optionLabelPath: 'label',
			getChoices: [
				{
					value: AUDIENCE_STRINGS.NONE,
					label: 'fs.common.none'
				}, {
					value: AUDIENCE_STRINGS.ALL,
					label: 'fs.common.all_requesters'
				}, {
					value: AUDIENCE_STRINGS.GROUPS,
					label: `${INTL_ANNOUNCEMENTS_PREFIX}requester_groups`
				}
			],
			editable: true,
			label: 'fs.common.requesters'
		},
		{
			name: 'groupData',
			inputType: 'auto-complete',
			link: '/api/_/requester_groups/autocomplete',
			optionTargetPath: 'requester_groups',
			optionLabelPath: 'value',
			editable: true,
			renderInPlace: true,
			fieldOptions: {
				multiple: true
			},
			placeholder: `${INTL_ANNOUNCEMENTS_PREFIX}search_requester_groups`,
			fieldClasses: 'dependent-field'
		},
		{
			name: 'departmentData',
			inputType: 'auto-complete',
			link: '/api/_/departments/search',
			optionLabelPath: 'value',
			editable: true,
			renderInPlace: true,
			fieldOptions: {
				multiple: true
			},
			fieldClasses: 'departments-field'
		}
	]
};

const CHANNEL_STATE_MAP = {
	'portal': 'visibleInPortal',
	'email': 'sendEmail',
	'slack': 'additionalConfig.slack.enabled'
}

//workspace_id - need to be added
//*Model Attr -> tab name mapping
const MODEL_ATTR_TAB_NAME = {
	'workspaceId': 'basics',
	'title': 'basics',
	'bodyHtml': 'basics',
	'visibleFrom': 'schedule',
	'visibleTill': 'schedule',
	'visibility': 'audience',
	'groupedVisibilityOptions':'audience',
	'groupIds':'audience',
	'departmentIds': 'audience',
	'agentGroupIds' : 'audience',
	'additionalEmails': 'channel',
	'additionalConfig.slack.workspace_id':'channel',
	'additionalConfig.slack.channel_ids':'channel',
	'additionalConfig.slack.enabled':'channel',
	'additionalConfig.slack':'channel'
}

//*API Attr -> Model Attr mappings
const API_MODEL_ATTR_MAPPINGS = {
	'slack': 'additionalConfig.slack',
	'slack_enabled': 'additionalConfig.slack.enabled',
	"agent_groups": "agentGroupIds",
	"groups": 'groupIds',
	"departments": 'departmentIds'
}

//*Attr label mappings to display backend errors on toast messages.
const ATTR_LABEL_MAP = intl => ({
	'workspaceId': intl.t('fs.dashboard.announcements.form.managed_by'),
	'title': intl.t('fs.common.title'),
	'bodyHtml': intl.t('fs.common.description'),
	'visibleFrom': intl.t('fs.common.start_date'),
	'visibleTill': intl.t('fs.common.end_date'),
	'groupIds': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}requester_groups`),
	'departmentIds': intl.t('fs.common.departments'),
	'agentGroupIds': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}agent_groups`),
	'additionalEmails': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.add_additional_email`),
	'additionalConfig.slack.channel_ids': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.channel.slack_channel_ids`)
})

//*Custom error messages for backend errors
const ATTR_CUSTOM_ERROR_MSG = intl => ({
	'additionalConfig.slack': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.error_messages.slack_not_integrated`),
	'additionalConfig.slack.enabled': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.error_messages.slack_not_integrated`),
	'visibility': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.error_messages.invalid_audience`),
	'bodyHtml': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.error_messages.description_too_long`),
	'agentGroupIds': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.error_messages.agent_group_not_found`),
	'groupIds': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.error_messages.requester_group_not_found`),
	'departmentIds': intl.t(`${INTL_ANNOUNCEMENTS_PREFIX}multi_step_form.error_messages.department_not_found`)

})

export { FORM_TABS, FORM_COMPONENT_PREFIX, VISIBLE_TILL_HINT_COMPONENT_PATH,
	BASICS_FORM_SCHEMA, SCHEDULE_FORM_SCHEMA, SCHEDULE_MIN_INTERVAL,
	AUDIENCE_STRINGS, AUDIENCE_FORM_SCHEMA,
	CHANNEL_FORM_SCHEMA, SLACK_PUBLISH_OPTIONS_HINT, CHANNEL_STATE_MAP,
	SLACK_GROUPS_ENDPOINT, SERVICEBOT_USER_ENDPOINT, MODEL_ATTR_TAB_NAME,
	API_MODEL_ATTR_MAPPINGS, ATTR_LABEL_MAP, ATTR_CUSTOM_ERROR_MSG,
	SLACK_PUBLISH_OPTIONS, TAB_INDEX_MAP, ERROR_TABS_INIT, WORKSPACE_FIELD, WORKSPACE_HINT_COMPONENT_PATH, SLACK_WS_ENDPOINT };
