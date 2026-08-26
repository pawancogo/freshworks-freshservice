import moment from 'moment';
import ENV from 'freshservice/config/environment';
import { A } from '@ember/array';
import { isPresent } from '@ember/utils';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { getMinDate, getMaxDate } from 'freshservice/constants/date-time';
import { calculatePosition, calendarToggle } from 'freshservice/constants/common/form-callbacks/list';
import { getAutocompleteSearchUrl } from 'freshservice/utils/workspace';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const FORM_TABS = ['basics', 'configuration', 'channels'];

const TAB_INDEX_MAP = {}; //Tab name to Index mapping Eg: basics -> 1

FORM_TABS.forEach((tab, index)=> {
	TAB_INDEX_MAP[tab] = index;
});

const FORM_COMPONENT_PREFIX = 'admin/module-surveys/triggers/form/';
const CHANNEL_COMPONENT_PREFIX = 'admin/module-surveys/triggers/form/channels/';
const USER_FIELDS_FETCH_URL = `ws/{ws_id}/surveys/filter_component_source_data?modules[]=current_user&include[]=requester_groups`;
const DEFAULT_SCHEDULED_TIME = '10:00';
const DEFAULT_MONTH_CONFIG = 0; //JAN
const SURVEY_PLACEHOLDER_URL = `ws/{ws_id}/satisfaction-surveys/placeholders`;
const DELETE_CHANNEL_URL = `ws/{ws_id}/survey-triggers/delete-channels`;
const EMAIL_EMBED_SURVEY_URL = `ws/{ws_id}/satisfaction-surveys/{survey_id}/email-embed`;
const EMAIL_EMBED_REPLY_TEMPLATE = `ws/{ws_id}/survey-triggers/reply-template`;
const SUPPORT_PORTAL_ID = 'PORTAL';
const EMAIL_EMBED_ID = 'EMAIL_EMBED';
const MSP_AUTOCOMPLETE_OPTIONS_PATH = "ui-components/advanced-filter/advanced-filter-row/msp/autocomplete-option";
const MSP_AUTOCOMPLETE_SELECTED_ITEM_PATH = "ui-components/advanced-filter/advanced-filter-row/msp/autocomplete-selected";

const SERVICE_DESK_PLACEHOLDER = [{
	"id": "helpdesk",
	"name": "Service Desk",
	"options": [
		{
			"id": "helpdesk_name",
			"name": "fs.common.placeholder.modules.helpdesk.helpdesk_name",
			"placeholder": "{{service_desk_name}}"
		}
	]
}];

const TRIGGER_TYPES = {
	'transactional': 1,
	'scheduled': 2
};

const CHANNEL_INFO = {
	"EMAIL": {
		icon: "/a/assets/images/app-common/round-circle-email.svg",
		name: "fs.surveys.channels.tabs.email",
	},
	"TEAMS": {
		icon: "/a/assets/images/app-common/round-circle-msteams.svg",
		name: "fs.surveys.channels.tabs.teams",
	},
	"SLACK": {
		icon: "/a/assets/images/app-common/round-circle-slack.svg",
		name: "fs.surveys.channels.tabs.slack",
	},
	"PORTAL": {
		icon: "/a/assets/images/app-common/round-circle-portal.svg",
		name: "fs.surveys.channels.tabs.portal",
	},
	"EMAIL_EMBED": {
		icon: "/a/assets/images/app-common/round-circle-email.svg",
		name: "fs.surveys.channels.tabs.email",
	}
};

const NO_TRIGGER_CONFIGURED_EMPTY_STATE_SVG = '/a/assets/images/empty-states/no-trigger-configured.svg';
const NO_TRIGGER_FOUND_EMPTY_STATE_SVG = '/a/assets/images/empty-states/no-trigger-found.svg';

const BASICS_FORM_SCHEMA = (update, editable, triggerTypeChoices) => {
	return {
		fields: [
			{
				name: 'triggerType',
				inputType: 'render-component',
				fieldOptions: {
					componentPath: 'ui-components/radio-field-with-description',
					choices: triggerTypeChoices,
					propertyName: 'triggerType',
					labelComponentPath: 'ui-components/radio-field-with-description/label',
					label: 'fs.surveys.select_trigger_label',
					required: true,
					fields: [],
					update: update
				}
			},
			{
				inputType: 'text-field',
				name: 'name',
				editable: editable,
				label: 'fs.common.name',
				required: true,
				placeholder: 'fs.common.enter_name',
			}, {
				inputType: 'textarea-field',
				name: 'description',
				editable: editable,
				label: 'fs.common.description',
				required: false,
				placeholder: 'fs.surveys.description_hint_text',
			}
		]
	}
};

const CREATED_AT_DATE_RANGE = (dateFormat, currentUser, intl) => {
	return [{
		id: 'created_at_date_range',
		label: intl.t('fs.common.choose_range'),
		placeholder: `${dateFormat} - ${dateFormat}`,
		name: 'created_at_time_period',
		editable: true,
		inputType: 'date-range-field',
		disableCamelize: true,
		fieldOptions: {
			allowClear: false,
			calculatePosition,
			calendarToggle,
			positionClass: 'repositionfor-sidebar',
			translations: {
				cancel: intl.t('fs.common.cancel'),
				update: intl.t('fs.common.update'),
				clear: intl.t('fs.common.clear'),
				month: intl.t('fs.common.month'),
				year: intl.t('fs.common.year')
			},
			dateFormat: dateFormat,
			minDate: getMinDate(2011),
			maxDate: getMaxDate(),
			defaultValue: {
				from: currentUser.moment.moment().subtract(1, 'months').startOf('day').locale('en').toISOString(),
				to: currentUser.moment.moment().startOf('day').locale('en').toISOString()
			}
		},
		fields: [
			{
				name: 'from',
				fieldOptions: { isFromDate: true },
				fields: []
			},
			{
				name: 'to',
				fieldOptions: { isFromDate: false },
				fields: []
			}
		]
	}]
};

const FILTER_TRIGGER_FORM_SCHEMA = (agentsGroups, currentUser, currentAccount, intl, selectedWorkspaceId) => {
	let agentChoices = [];
	let dateFormat = helpdeskDateFormats[currentAccount.dateFormat];
	let workspaceAgents = agentsGroups.getMappedAllAgentsByWorkspace(selectedWorkspaceId, true, false, true, null, true);

	if (workspaceAgents.length) {
		agentChoices = A([...workspaceAgents]);
	} else {
		agentChoices = A([]);
	}

	// append me, deactivated at runtime using custom options list component
	if (agentChoices.length) {
		agentChoices.map((choice) => {
			if (choice.id === +currentUser.userId) {
				choice.value = `${choice.value} (${intl.t('fs.common.me')})`;
			}

			if (choice.deleted) {
				choice.value = `${choice.value} (${intl.t('fs.common.deactivated')})`;
			}
		});
	}

	// Update DATE_CHOICES replace with constant
	return {
		fields: [
			{
				name: 'trigger_type',
				label: 'fs.common.type',
				inputType: 'power-select-field',
				optionValuePath: 'id',
				optionLabelPath: 'value',
				getChoices: [{
					id: TRIGGER_TYPES['transactional'],
					value: 'fs.surveys.event_based_triggers'
				},
				{
					id: TRIGGER_TYPES['scheduled'],
					value: 'fs.surveys.scheduled'
				}],
				editable: true,
				renderInPlace: true,
				required: false,
				fieldOptions: { allowClear: true },
				disableCamelize: true
			},
			{
				name: 'trigger_created_by',
				label: 'fs.common.created_by',
				inputType: 'multi-select-dropdown-field',
				getChoices: agentChoices,
				optionValuePath: 'id',
				optionLabelPath: 'value',
				editable: true,
				renderInPlace: true,
				required: false,
				fieldOptions: { allowClear: false },
				disableCamelize: true
			},
			{
				name: 'created_at',
				label: 'fs.common.created_date',
				optionValuePath: 'id',
				optionLabelPath: 'label',
				inputType: 'power-select-dependent-field',
				getChoices: [
					{ id: '-1', label: 'fs.common.any' },
					{ id: '5', label: 'fs.common.date.within_five_minutes' },
					{ id: '15', label: 'fs.common.date.within_fifteen_minutes' },
					{ id: '30', label: 'fs.common.date.within_thirty_minutes' },
					{ id: '60', label: 'fs.common.date.within_one_hour' },
					{ id: '240', label: 'fs.common.date.within_four_hours' },
					{ id: '720', label: 'fs.common.date.within_twelve_hours' },
					{ id: '1440', label: 'fs.common.date.within_twentyfour_hours' },
					{ id: 'today', label: 'fs.common.date.today' },
					{ id: 'yesterday', label: 'fs.common.date.yesterday' },
					{ id: 'week', label: 'fs.common.date.this_week' },
					{ id: 'month', label: 'fs.common.date.this_month' },
					{ id: 'two_months', label: 'fs.common.date.last_two_months' },
					{ id: 'six_months', label: 'fs.common.date.last_six_months' },
					{ id: 'created_at_time_period', label: 'fs.common.date.time_period', dependentIds: { field: ['created_at_date_range'] } }
				],
				editable: true,
				renderInPlace: true,
				required: false,
				fieldOptions: { allowClear: false },
				disableCamelize: true,
				fields: CREATED_AT_DATE_RANGE(dateFormat, currentUser, intl)
			},
			{
				name: 'survey_id',
				label: 'fs.surveys.associated_survey',
				optionLabelPath: 'name',
				optionTargetPath: 'surveys',
				inputType: 'auto-complete',
				editable: true,
				renderInPlace: true,
				required: false,
				link: `/api/_/ws/${currentAccount.currentWorkspaceId}/satisfaction-surveys/search?page=1`,
				disableCamelize: true,
				fieldOptions: {
					multiple: true,
					allowClear: true,
					creatable: false,
					ignoreSearchUrlPath: true,
					optionValuePath: 'ui-components/dropdown/requester-autocomplete'
				},
			}
		]
	}
};

const TRIGGER_EVENT_FIELD_TYPES = (currentAccount) => {
	const isMsp = currentAccount.msp;

	const isServiceCatalogEnabled = currentAccount.hasFeature('service_catalog');
	return [
	  { name: 'status', visible: true },
	  { name: 'ticket_type', visible: (!isMsp || isServiceCatalogEnabled) },
	  { name: 'approval_status', visible: (!isMsp || isServiceCatalogEnabled) },
	  { name: 'group', visible: true },
	  { name: 'agent', visible: true },
	  { name: 'cf_major_incident_type', visible: true }
	];
  };

const TRIGGER_EVENT_REPLY_FIELD_TYPES = [
	{
		text: 'fs.surveys.event_changed.add_replies',
		value: 'add_replies',
		group: 2
	}
];

const AGENT_MANUALLY_ADD_SURVEY_OPTION = 'agent_manually';

const DEFAULT_AGENT_GROUP_CHOICE = {
	id: '',
	value: 'fs.common.none',
	skipEmptyValidation: true
};

const ANY_CHOICE = {
	value: '--',
	text: 'fs.common.any'
};

const LIST_VIEW_CHECK_BOX_OPTIONS = [
	{ name: 'fs.common.selected', id: 'selected' },
	{ name: 'fs.common.unselected', id: 'not_selected' }
];

const TRIGGERS_PER_SURVEY_LIMIT = 50;
const TRIGGERS_PAGE_LIMIT = 100;

const SURVEY_TRIGGER_FILTER_CONFIG = {
	module: 'survey_trigger',
	hideSearchField: true,
	workspaceNotApplicable: true
};

const SURVEY_TRIGGER_FILTER_TOP_CALC_INFO  = {
	dependentElements: [],
	additionalTopSpacing: 56 // height of tab navs
}

const FILTER_FIELD_TYPE_MAP = (currentAccount) => {
	return {
		default_subject: 'text-field',
		default_ticket_type: 'power-select-field',
		default_source: 'power-select-field',
		default_status: 'power-select-field',
		default_urgency: 'power-select-field',
		default_impact: 'power-select-field',
		default_priority: 'power-select-field',
		default_group: 'power-select-field',
		default_agent: 'power-select-field',
		default_department: currentAccount.hasFeature('department_search') ||  currentAccount.msp ? 'autocomplete' : 'power-select-field',
		default_category: 'power-select-field',
		nested_field: 'power-select-field',
		custom_text: 'text-field',
		custom_paragraph: 'para-field',
		custom_checkbox: 'checkbox',
		custom_number: 'number-decimal',
		custom_decimal: 'number-decimal',
		custom_dropdown: 'power-select-field',
		custom_multi_select_dropdown: 'multi-dropdown',
		custom_nested_dropdown: 'power-select-field',
		custom_lookup: 'autocomplete',
		custom_multi_lookup: 'autocomplete_multi'
	}
};

const USER_FIELD_TYPE_MAP = {
	default_first_name: 'text-field',
	default_last_name: 'text-field',
	default_job_title: 'text-field',
	default_email: 'text-field',
	default_phone: 'text-field',
	default_mobile: 'text-field',
	default_department_head: 'checkbox',
	default_change_department_head: 'checkbox',
	default_time_zone: 'power-select-field',
	default_time_format: 'power-select-field',
	default_language: 'power-select-field',
	default_vip_user: 'checkbox',
	default_location_id: 'power-select-field',
	ws_operator_list: 'multi-dropdown',
	choicelist: 'power-select-field',
	multiselect_choicelist: 'multi-dropdown',
	custom_text: 'text-field',
	custom_paragraph: 'para-field',
	custom_checkbox: 'checkbox',
	custom_number: 'number-decimal',
	custom_decimal: 'number-decimal',
	custom_dropdown: 'power-select-field',
	custom_phone_number: 'text-field',
	custom_url: 'text-field',
};

const TRIGGER_ADDITIONAL_FILTER_FIELDS = (intl, currentAccount) => {
	const serviceCatalogEnabled = currentAccount.hasFeature('service_catalog');
	const currentWorkspaceId = currentAccount.currentWorkspaceId;
	const isSharedCatalog = window.WorkspaceStrategiesUtils.isSharedCatalog({strategy: currentAccount.mode});
	return [
		{
			text: intl.t('fs.common.service_item'),
			value: 'requested_parent_catalog_item',
			domType: 'autocomplete',
			link: `/search/autocomplete/catalog_items${isSharedCatalog && currentWorkspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID ? `?workspace_id=${currentWorkspaceId}` : ''}`,
			options: [],
			operators: [
				{ value: 'includes', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'), domType: 'autocomplete' },
				{ value: 'does_not_include', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.does_not_include'), domType: 'autocomplete' },
			],
			group: 2,
			visible: serviceCatalogEnabled
		},
		{
			text: intl.t('fs.common.service_catalog'),
			value: 'requested_parent_catalog_category',
			domType: 'autocomplete',
			link: `/search/autocomplete/catalog_item_categories${isSharedCatalog && currentWorkspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID ? `?workspace_id=${currentWorkspaceId}` : ''}`,
			operators: [
				{ value: 'includes', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'), domType: 'autocomplete' },
				{ value: 'does_not_include', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.does_not_include'), domType: 'autocomplete' },
			],
			group: 2,
			visible: serviceCatalogEnabled
		},
		{
			text: intl.t('fs.tickets.resolution_summary.resolution_notes'),
			value: 'resolution_notes_data',
			domType: 'text-field',
			options: [],
			group: 1,
			visible: true
		}
	];
} 

const TRIGGER_WS_FILTER_FIELD = (intl, currentAccount) => {
	return {
		fieldType: 'default_workspace',
		text: intl.t('fs.common.workspace'),
		value: 'workspace_id',
		optionLabelPath: 'name',
		domType: currentAccount.msp ? 'autocomplete' : 'multi-dropdown',
		options: [],
		operators: [
			{ value: 'includes', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'), domType: 'multi-dropdown' },
			{ value: 'does_not_include', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.does_not_include'), domType: 'multi-dropdown' },
		],
		group: 1
	};
} 

const FIELD_TYPE_TO_OPERATORS_MAP = (intl) => {
	return {
		'checkbox': [
			{ value: 'is', text: intl.t('fs.common.module_views.advanced_view_query.operators.is'), domType: 'power-select-field' }
		],
		'power-select-field': [
			{ value: 'is', text: intl.t('fs.common.module_views.advanced_view_query.operators.is'), domType: 'power-select-field' },
			{ value: 'is_not', text: intl.t('fs.common.module_views.advanced_view_query.operators.is_not'), domType: 'power-select-field' },
			{ value: 'includes', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'), domType: 'multi-dropdown' },
			{ value: 'does_not_include', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.does_not_include'), domType: 'multi-dropdown' },
			{ value: 'is_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'), domType: 'empty' },
			{ value: 'is_not_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_not_empty'), domType: 'empty' }
		],
		'multi-dropdown': [
			{ value: 'includes', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'), domType: 'multi-dropdown' },
			{ value: 'does_not_include', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.does_not_include'), domType: 'multi-dropdown' },
			{ value: 'is_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'), domType: 'empty' },
			{ value: 'is_not_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_not_empty'), domType: 'empty' }
		],
		'autocomplete': [
			{ value: 'is', text: intl.t('fs.common.module_views.advanced_view_query.operators.is'), domType: 'autocomplete' },
			{ value: 'is_not', text: intl.t('fs.common.module_views.advanced_view_query.operators.is_not'), domType: 'autocomplete' },
			{ value: 'includes', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'), domType: 'autocomplete' },
			{ value: 'does_not_include', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.does_not_include'), domType: 'autocomplete' },
			{ value: 'is_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'), domType: 'empty' },
			{ value: 'is_not_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_not_empty'), domType: 'empty' }
		],
		'autocomplete_multi': [
			{ value: 'includes', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.includes'), domType: 'autocomplete' },
			{ value: 'does_not_include', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.does_not_include'), domType: 'autocomplete' },
			{ value: 'is_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'), domType: 'empty' },
			{ value: 'is_not_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_not_empty'), domType: 'empty' }
		],
		'text-field': [
			{ value: 'is', text: intl.t('fs.common.module_views.advanced_view_query.operators.is'), domType: 'text' },
			{ value: 'is_not', text: intl.t('fs.common.module_views.advanced_view_query.operators.is_not'), domType: 'text' },
			{ value: 'contains', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.contains'), domType: 'text' },
			{ value: 'does_not_contain', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.does_not_contain'), domType: 'text' },
			{ value: 'starts_with', text: intl.t('fs.surveys.operators.start_with'), domType: 'text' },
			{ value: 'ends_with', text: intl.t('fs.surveys.operators.end_with'), domType: 'text' },
			{ value: 'is_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'), domType: 'empty' },
			{ value: 'is_not_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_not_empty'), domType: 'empty' }
		],
		'para-field': [
			{ value: 'is', text: intl.t('fs.common.module_views.advanced_view_query.operators.is'), domType: 'text' },
			{ value: 'is_not', text: intl.t('fs.common.module_views.advanced_view_query.operators.is_not'), domType: 'text' },
			{ value: 'contains', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.contains'), domType: 'text' },
			{ value: 'does_not_contain', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.does_not_contain'), domType: 'text' },
			{ value: 'starts_with', text: intl.t('fs.surveys.operators.start_with'), domType: 'text' },
			{ value: 'ends_with', text: intl.t('fs.surveys.operators.end_with'), domType: 'text' }
		],
		'date': [
			{ value: 'on', text: intl.t('fs.common.module_views.advanced_view_query.operators.on'), domType: 'power-select-field' },
			{ value: 'is_in_the_range', text: intl.t('fs.common.module_views.advanced_view_query.operators.between'), domType: 'date-range-field' },
			{ value: 'in_the_last', text: intl.t('fs.common.module_views.advanced_view_query.operators.in_the_last'), domType: 'power-select-field' },
			{ value: 'in_the_next', text: intl.t('fs.common.module_views.advanced_view_query.operators.in_the_next'), domType: 'power-select-field' }
		],
		'number-decimal': [
			{ value: 'is', text: intl.t('fs.common.module_views.advanced_view_query.operators.equals'), domType: 'number-field' },
			{ value: 'is_not', text: intl.t('fs.common.module_views.advanced_view_query.operators.not_equals'), domType: 'number-field' },
			{ value: 'greater_than', text: intl.t('fs.common.module_views.advanced_view_query.operators.greater_than'), domType: 'number-field' },
			{ value: 'less_than', text: intl.t('fs.common.module_views.advanced_view_query.operators.lesser_than'), domType: 'number-field' },
			{ value: 'greater_than_or_eql', text: intl.t('fs.common.module_views.advanced_view_query.operators.greater_than_or_equal'), domType: 'number-field' },
			{ value: 'less_than_or_eql', text: intl.t('fs.common.module_views.advanced_view_query.operators.lesser_than_or_equal'), domType: 'number-field' },
			{ value: 'is_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_empty'), domType: 'empty' },
			{ value: 'is_not_empty', text: intl.t('fs.oncall_schedule.ep.show.condition.operators.is_not_empty'), domType: 'empty' }
		]
	}
};

const AUTOCOMPLETE_FIELD_CONFIG =  (currentAccount) => {
	return {
		default_department: {
			link: currentAccount.msp ? getAutocompleteSearchUrl({path: 'search/autocomplete/departments', workspaceId: currentAccount.currentWorkspaceId, currentAccount}) : '/search/autocomplete/departments' 
		},
		default_workspace : {
			link: '/search/autocomplete/workspaces' + (currentAccount.msp ? '?state=active' : '')
		},
		catalog_item_ids: {
			link: '/api/_/search/autocomplete/catalog_items',
		}
	}
};

const SCHEDULED_AUTOCOMPLETE_FIELD_CONFIG = {
	department_ids: {
		link: '/search/autocomplete/departments',
		operatorType: 'autocomplete_multi'

	},
	reporting_manager_id: {
		link: '/search/autocomplete/requesters',
		operatorType: 'autocomplete'
	}
};

const LOCATION_FIELDS = [
	'default_requester_location_id'
];

const DEFAULT_AUDIENCE_CHOICES = (currentAccount) => {
	return [
		{
			id: 'requester',
			name: ENV.APP.mspEnabled ? 'fs.modules.Contacts' : 'fs.common.requester',
			visible: true
		}, {
			id: 'requested_for',
			name: 'fs.common.requested_for',
			visible: !currentAccount.msp
		}
	]
};

const DEBOUNCE_TIMEOUT = 350;
const SEARCH_TERM_MIN_LENGTH = 2;

const SCHEDULED_AUDIENCE_CHOICES = [
	{
		id: 'users',
		label: 'fs.surveys.all_users'
	},
	{
		id: 'agents',
		label: 'fs.common.all_agents'
	},
	{
		id: 'requesters',
		label: ENV.APP.mspEnabled ? 'fs.common.all_contacts' : 'fs.common.all_requesters'
	},
];

const SCHEDULED_EVENT_CHOICES = [
	{
		id: 'month',
		label: 'fs.surveys.begin_of_month'
	},
	{
		id: 'quarter',
		label: 'fs.surveys.begin_of_quarter'
	},
	{
		id: 'year',
		label: 'fs.surveys.begin_of_year'
	},
	{
		id: 'custom',
		label: 'fs.surveys.custom'
	},
];

const EVENT_FREQUENCY_CHOICES = [
	{
		id: 'days',
		label: 'fs.common.days'
	},
	{
		id: 'weeks',
		label: 'fs.surveys.weeks'
	},
	{
		id: 'months',
		label: 'fs.surveys.months'
	},
];

const SCHEDULE_END_TIMING_CHOICES = [
	{
		id: 'never',
		label: 'fs.common.modules.tasks.notify.never'
	},
	{
		id: 'on',
		label: 'fs.common.on'
	},
	{
		id: 'after',
		label: 'fs.common.after'
	}
];

const WEEKDAYS_CHOICES = [
	{ id: 'SUNDAY', label: "fs.oncall_schedule.shift.roster.days.SUN", short_text_label: "fs.common.date.short_text.sunday" },
	{ id: 'MONDAY', label: "fs.oncall_schedule.shift.roster.days.MON", short_text_label: "fs.common.date.short_text.monday" },
	{ id: 'TUESDAY', label: "fs.oncall_schedule.shift.roster.days.TUE", short_text_label: "fs.common.date.short_text.tuesday" },
	{ id: 'WEDNESDAY', label: "fs.oncall_schedule.shift.roster.days.WED", short_text_label: "fs.common.date.short_text.wednesday" },
	{ id: 'THURSDAY', label: "fs.oncall_schedule.shift.roster.days.THU", short_text_label: "fs.common.date.short_text.thursday" },
	{ id: 'FRIDAY', label: "fs.oncall_schedule.shift.roster.days.FRI", short_text_label: "fs.common.date.short_text.friday" },
	{ id: 'SATURDAY', label: "fs.oncall_schedule.shift.roster.days.SAT", short_text_label: "fs.common.date.short_text.saturday" }
];

const WEEK_OCCURENCE_CHOICES = [
	{ id: '1', label: "fs.surveys.nth_day.1" },
	{ id: '2', label: "fs.surveys.nth_day.2" },
	{ id: '3', label: "fs.surveys.nth_day.3" },
	{ id: '4', label: "fs.surveys.nth_day.4" },
	{ id: 'last', label: "fs.surveys.nth_day.last" }
];

const DAYS_OF_WEEK = ["SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY"];

const INTERVAL_MAX_LIMITS = () => {
	const startOfYear = moment().startOf('year');
	const endOfYear = moment().endOf('year');

	const totalDaysInYear = endOfYear.diff(startOfYear, 'days') + 1;
	const weeks = Math.floor(totalDaysInYear / 7);

	return {
		'days': totalDaysInYear,
		'weeks': weeks,
		'months': 12
	}
};

const OCCURRENCE_MAX_LIMITS = {
	'days': 365,
	'weeks': 52,
	'months': 24
};

const DEFAULT_REMINDER_DAY = 2;
const DEFAULT_REGULATE_COUNT = 5;
const DEFAULT_EXPIRY_COUNT = 30;
const EXCLUDED_FILTER_FIELDS = ['requester_group_ids'];
const ACTIVE_TRIGGER_TYPE_CONDITION = [
	{
			condition: 'active',
			operator: 'is',
			value: true
	},
	{
			condition: 'trigger_type',
			operator: 'is',
			value: 1
	}
];

const isTeamsVersionSupported = (currentAccount) => {
	const { msteams } = currentAccount.installedApps || {};
	return !msteams || isPresent(msteams?.version);
}

const MSP_FIELDS_WITH_CLIENT_INFO = ['autocomplete', 'autocomplete-multi'];
const MSP_WORKSPACE_FIELDS = ['workspace_id', 'workspace_ids'];

const CHANNEL_TABS = (currentAccount, editable) => {
	return [
		{
			id: 'email',
			channelId: 'EMAIL',
			paneItemClass: 'email-nav-item',
			visible: true,
			tabNavImgUrl: '/a/assets/images/app-common/email.svg',
			tabSelected: false,
			formSaveEventId: 'survey_mfe:email-collector-form-save',
			tabEditable: editable
		},
		{
			id: 'teams',
			channelId: 'TEAMS',
			paneItemClass: 'teams-nav-item',
			visible: !!currentAccount.installedApps.msteams,
			tabNavImgUrl: '/a/assets/images/onboarding/ms-teams.svg',
			tabSelected: false,
			formSaveEventId: 'survey_mfe:teams-collector-form-save',
			tabEditable: editable && isTeamsVersionSupported(currentAccount),
			showWarning: !isTeamsVersionSupported(currentAccount)
		},
		{
			id: 'slack',
			channelId: 'SLACK',
			paneItemClass: 'slack-nav-item',
			visible: !!currentAccount.installedApps.service_bot_slack,
			tabNavImgUrl: '/a/assets/images/onboarding/slack.svg',
			tabSelected: false,
			formSaveEventId: 'survey_mfe:slack-collector-form-save',
			tabEditable: editable
		},
		{
			id: 'portal',
			channelId: 'PORTAL',
			paneItemClass: 'portal-nav-item',
			visible: true,
			tabNavImgUrl: '/a/assets/images/app-common/portal.svg',
			tabSelected: false,
			tabEditable: editable
		},
		{
			id: 'email-embed',
			channelId: 'EMAIL_EMBED',
			visible: false
		}
	];
}

const SUPPORTED_APPROVALS_STATUSES = [
	{
		id: 0,
		value: 'fs.common.approval.status.requested'
	},
	{
		id: 1,
		value: 'fs.common.approval.status.approved'
	},
	{
		id: 2,
		value: 'fs.common.approval.status.rejected'
	},
	{
		id: 3,
		value: 'fs.common.approval.status.cancelled_default'
	},
	{
		id: 4,
		value: 'fs.common.approval.status.not_requested'
	}
];

const TEAMS_SETTINGS_URL = `${window.location.origin}/a/admin/msteams`;
const SUPPORTED_AUDIENCE_FIELDS = ['users', 'agents', 'requesters'];
const TRIGGER_TYPE_OPTIONS = [
	{
		value: TRIGGER_TYPES['transactional'],
		label: 'fs.surveys.event_based_triggers',
		description: 'fs.surveys.event_based_triggers_label_text',
		availableInPlans: ['Sprout', 'Starter', 'Growth', 'Pro', 'Enterprise', 'Core'],
	},
	{
		value: TRIGGER_TYPES['scheduled'],
		label: 'fs.surveys.scheduled',
		description: 'fs.surveys.scheduled_label_text',
		availableInPlans: ['Pro', 'Enterprise'],
	}
];

const getAllTriggerTypeChoices = (plan, editable) => {
	// returns all choices with disabled attribute based on plan restriction
	return TRIGGER_TYPE_OPTIONS.map(({ value, label, description, availableInPlans }) => ({
		value,
		label,
		description,
		availableInPlans,
		disabled: !(editable && availableInPlans.includes(plan))
	}));
};

const getPlanBasedTriggerTypeChoices = (plan, editable) => {
	// returns filtered choices after plan restriction
	return getAllTriggerTypeChoices(plan, editable).filter(option => option.availableInPlans.includes(plan));
};

export {
	FORM_TABS,
	TAB_INDEX_MAP,
	FORM_COMPONENT_PREFIX,
	BASICS_FORM_SCHEMA,
	TRIGGER_EVENT_FIELD_TYPES,
	TRIGGER_EVENT_REPLY_FIELD_TYPES,
	AGENT_MANUALLY_ADD_SURVEY_OPTION,
	DEFAULT_AGENT_GROUP_CHOICE,
	LIST_VIEW_CHECK_BOX_OPTIONS,
	ANY_CHOICE,
	FILTER_FIELD_TYPE_MAP,
	FIELD_TYPE_TO_OPERATORS_MAP,
	AUTOCOMPLETE_FIELD_CONFIG,
	LOCATION_FIELDS,
	TRIGGER_WS_FILTER_FIELD,
	TRIGGER_ADDITIONAL_FILTER_FIELDS,
	DEFAULT_AUDIENCE_CHOICES,
	DEBOUNCE_TIMEOUT,
	SEARCH_TERM_MIN_LENGTH,
	SCHEDULED_AUDIENCE_CHOICES,
	SCHEDULED_EVENT_CHOICES,
	SCHEDULED_AUTOCOMPLETE_FIELD_CONFIG,
	USER_FIELD_TYPE_MAP,
	EVENT_FREQUENCY_CHOICES,
	SCHEDULE_END_TIMING_CHOICES,
	WEEKDAYS_CHOICES,
	WEEK_OCCURENCE_CHOICES,
	INTERVAL_MAX_LIMITS,
	EXCLUDED_FILTER_FIELDS,
	USER_FIELDS_FETCH_URL,
	DEFAULT_SCHEDULED_TIME,
	TRIGGER_TYPES,
	CHANNEL_INFO,
	TRIGGERS_PER_SURVEY_LIMIT,
	DEFAULT_MONTH_CONFIG,
	DAYS_OF_WEEK,
	OCCURRENCE_MAX_LIMITS,
	DEFAULT_REGULATE_COUNT,
	DEFAULT_EXPIRY_COUNT,
	DEFAULT_REMINDER_DAY,
	TRIGGERS_PAGE_LIMIT,
	FILTER_TRIGGER_FORM_SCHEMA,
	NO_TRIGGER_CONFIGURED_EMPTY_STATE_SVG,
	NO_TRIGGER_FOUND_EMPTY_STATE_SVG,
	SURVEY_TRIGGER_FILTER_CONFIG,
	SURVEY_TRIGGER_FILTER_TOP_CALC_INFO,
	ACTIVE_TRIGGER_TYPE_CONDITION,
	CHANNEL_TABS,
	isTeamsVersionSupported,
	CHANNEL_COMPONENT_PREFIX,
	SURVEY_PLACEHOLDER_URL,
	SERVICE_DESK_PLACEHOLDER,
	DELETE_CHANNEL_URL,
	EMAIL_EMBED_SURVEY_URL,
	EMAIL_EMBED_REPLY_TEMPLATE,
	EMAIL_EMBED_ID,
	SUPPORT_PORTAL_ID,
	TEAMS_SETTINGS_URL,
	SUPPORTED_AUDIENCE_FIELDS,
	SUPPORTED_APPROVALS_STATUSES,
	getPlanBasedTriggerTypeChoices,
	getAllTriggerTypeChoices,
	MSP_AUTOCOMPLETE_OPTIONS_PATH,
	MSP_AUTOCOMPLETE_SELECTED_ITEM_PATH,
	MSP_FIELDS_WITH_CLIENT_INFO,
	MSP_WORKSPACE_FIELDS
};
