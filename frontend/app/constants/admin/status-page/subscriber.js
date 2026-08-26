import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';

const TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	CELL_COMPONENTS_MAP: {
		channels: 'admin/status-page/subscribers/list/table/channels-cell',
		verified: 'admin/status-page/subscribers/list/table/status-cell',
		email: 'admin/status-page/subscribers/list/table/email-cell'
	},
	DEFAULT_QUERY_PARAM_VALUES: {
		'order_by': 'email',
		'order_type': 'asc'
	}
};

const TABLE_HEADERS = [
	{
		'id': 'email',
		'name': 'email',
		'position': 1,
		'nested': null,
		'selected': true,
		'fixed': true,
		'field_type': null,
		'date_only': null,
		'frozen': false,
		'label': 'fs.status_page.subscribers.list.email',
		'include': null,
		'isSortable': true,
		'default': true,
		'key': 'email'
	},
	{
		'id': 'verified',
		'name': 'verified',
		'position': 3,
		'nested': null,
		'selected': true,
		'fixed': true,
		'field_type': null,
		'date_only': null,
		'frozen': false,
		'label': 'fs.status_page.subscribers.list.status',
		'include': null,
		'default': true,
		'isSortable': true,
		'key': 'verified'
	}
];

const SUBSCRIBERS_MODULE_CONFIG = {
	module: 'subscriber',
	columnCustomizer: {
		skipHeaders: {}
	},
	perPage: 30,
	maxColSelection: 10
};

const CHANNELS_MAP = {
	1: {		
		icon: 'mail-box',
		name: 'fs.status_page.subscribers.list.email'
	}
};

const TABS_CONTENT = {
	'all': {
		message: 'fs.status_page.subscribers.empty_state.no_subscribers',
		hintText: 'fs.status_page.subscribers.empty_state.hint_subscribers'
	},
	'active': {
		message: 'fs.status_page.subscribers.empty_state.no_active',
		hintText: 'fs.status_page.subscribers.empty_state.hint_active',
		query: ['verified', 'equals', true]
	},
	'unverified': {
		message: 'fs.status_page.subscribers.empty_state.no_unverified',
		hintText: 'fs.status_page.subscribers.empty_state.hint_unverified',
		query: ['verified', 'equals', false]
	},
	'external': {
		message: 'fs.status_page.subscribers.empty_state.no_external',
		hintText: 'fs.status_page.subscribers.empty_state.hint_external',
		query: ['external', 'equals', true]
	}
};

// eslint-disable-next-line no-undef
const SUPPORT_URL = Support.email();

const SUBSCRIBER_SAMPLE_CSV_DOWNLOAD_DEVELOPMENT = 'https://assets.{domainSuffix}/api/public/status/downloads/subscribers-sample';

const SUBSCRIBER_SAMPLE_CSV_DOWNLOAD_PRODUCTION = 'https://assets.status.freshservice.com/api/public/status/downloads/subscribers-sample';

const SUBSCRIBER_CSV_FILE_SIZE =  5 * 1024 * 1024; // 5 MB

// Form field definitions per route /:type segment. Extend `fields` when adding more inputs.
const TYPE_FORM_SCHEMA = {
	subscriber: {
		fields: [
			{
				name: 'email',
				label: 'fs.status_page.subscribers.new.subscribers_email',
				inputType: 'email',
				placeholder: 'fs.status_page.subscribers.new.email_placeholder',
				maxLength: 255,
				required: true,
				editable: true,
				defaultField: true,
				allowNull: false,
				fieldClasses: '',
				parent_of: 'subscriber',
			},
		],
		meta: {
			titleKey: 'fs.status_page.subscribers.add_subscriber_title.subscriber',
			addButtonKey: 'fs.status_page.subscribers.new.add',
		},
	},
	stakeholder: {
		fields: [
			{
				name: 'email',
				label: 'fs.status_page.subscribers.new.subscribers_email',
				inputType: 'email',
				placeholder: 'fs.status_page.subscribers.new.email_placeholder',
				maxLength: 255,
				required: true,
				editable: true,
				defaultField: true,
				allowNull: false,
				fieldClasses: '',
				parent_of: 'stakeholder',
			},
		],
		meta: {
			titleKey: 'fs.status_page.subscribers.add_subscriber_title.stakeholder',
			addButtonKey: 'fs.status_page.subscribers.stakeholders.new.add',
		},
	},
	'stakeholder-group': {
		fields: [
			{
				inputType: 'auto-complete',
				autocompleteKind: 'requester-group',
				name: 'requesterGroup',
				required: true,
				editable: true,
				defaultField: true,
				allowNull: false,
				fieldClasses: 'subscriber-requester-group-field',
				label: 'fs.status_page.subscribers.new.stakeholder_group_label',
				placeholder: 'fs.status_page.subscribers.new.group_name_placeholder',
				parent_of: 'stakeholder-group',
			},
		],
		meta: {
			titleKey: 'fs.status_page.subscribers.add_subscriber_title.stakeholder_group',
			addButtonKey: 'fs.status_page.subscribers.new.add_stakeholder_group',
		},
	},
	'agent-group': {
		fields: [
			{
				inputType: 'auto-complete',
				autocompleteKind: 'agent-group',
				name: 'agentGroup',
				required: true,
				editable: true,
				defaultField: true,
				allowNull: false,
				fieldClasses: 'subscriber-agent-group-field',
				label: 'fs.status_page.subscribers.new.agent_group_label',
				placeholder: 'fs.status_page.subscribers.new.group_name_placeholder',
				parent_of: 'agent-group',
			},
		],
		meta: {
			titleKey: 'fs.status_page.subscribers.add_subscriber_title.agent_group',
			addButtonKey: 'fs.status_page.subscribers.new.add_agent_group',
		},
	},
	'requester-group': {
		fields: [
			{
				inputType: 'auto-complete',
				autocompleteKind: 'requester-group',
				name: 'requesterGroup',
				required: true,
				editable: true,
				defaultField: true,
				allowNull: false,
				fieldClasses: 'subscriber-requester-group-field',
				label: 'fs.status_page.subscribers.new.requester_group_label',
				placeholder: 'fs.form.dropdown.select',
				parent_of: 'requester-group',
			},
		],
		meta: {
			titleKey: 'fs.status_page.subscribers.add_subscriber_title.requester_group',
			addButtonKey: 'fs.status_page.subscribers.new.add_requester_group',
		},
	},
};

// Applied for all subscriber types in base-form.
// Toggle: left = switch, right = description text.
const SEND_VERIFICATION_EMAIL_SCHEMA = {
	titleKey: 'fs.status_page.subscribers.send_verification_email.title',
	propertyName: 'verificationRequired',
	descriptionKey: 'fs.status_page.subscribers.send_verification_email.description',
};

const ADD_SUBSCRIBER_TITLE_MAP = {
	subscriber: 'fs.status_page.subscribers.add_subscriber_title.subscriber',
	stakeholder: 'fs.status_page.subscribers.add_subscriber_title.stakeholder',
	'agent-group': 'fs.status_page.subscribers.add_subscriber_title.agent_group',
	'requester-group': 'fs.status_page.subscribers.add_subscriber_title.requester_group',
	'stakeholder-group': 'fs.status_page.subscribers.add_subscriber_title.stakeholder_group'
};

const STAKEHOLDER_SCHEMA = {
	titleKey: 'fs.status_page.subscribers.stakeholders.toggle.title',
	propertyName: 'isStakeholder',
	descriptionKey: 'fs.status_page.subscribers.stakeholders.toggle.description',
};

const SUBSCRIBER_TYPES = {
	EXTERNAL: 1,
	AGENT: 2,
	REQUESTER: 3,
	STAKEHOLDER: 4,
};

const SUBSCRIBER_FORM_TYPES = {
	EXTERNAL:         'external',
	AGENT:            'agent',
	REQUESTER:        'requester',
	SUBSCRIBER:       'subscriber',
	STAKEHOLDER:      'stakeholder',
	AGENT_GROUP:      'agent-group',
	REQUESTER_GROUP:  'requester-group',
	STAKEHOLDER_GROUP:'stakeholder-group',
};

const GROUP_TYPES = [
	SUBSCRIBER_FORM_TYPES.AGENT_GROUP,
	SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
	SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP,
];

const INDIVIDUAL_TYPE_MAP = {
	1: SUBSCRIBER_FORM_TYPES.EXTERNAL,
	2: SUBSCRIBER_FORM_TYPES.AGENT,
	3: SUBSCRIBER_FORM_TYPES.REQUESTER,
	4: SUBSCRIBER_FORM_TYPES.STAKEHOLDER,
};

const GROUP_TYPE_MAP = {
	1: SUBSCRIBER_FORM_TYPES.AGENT_GROUP,
	2: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
	3: SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP,
};

/** Reverse of GROUP_TYPE_MAP: formTypeKey → API numeric type */
const GROUP_NUMERIC_TYPE_MAP = {
	[SUBSCRIBER_FORM_TYPES.AGENT_GROUP]:      1,
	[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP]:  2,
	[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP]:3,
};

const INDIVIDUAL_TYPE_LABELS = {
	[SUBSCRIBER_FORM_TYPES.EXTERNAL]:    'fs.status_page.subscribers.type_name.external',
	[SUBSCRIBER_FORM_TYPES.AGENT]:       'fs.status_page.subscribers.type_name.agent',
	[SUBSCRIBER_FORM_TYPES.REQUESTER]:   'fs.status_page.subscribers.type_name.requester',
	[SUBSCRIBER_FORM_TYPES.STAKEHOLDER]: 'fs.status_page.subscribers.type_name.stakeholder',
};

const GROUP_TYPE_LABELS = {
	[SUBSCRIBER_FORM_TYPES.AGENT_GROUP]:      'fs.status_page.subscribers.type_name.agent_group',
	[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP]:  'fs.status_page.subscribers.type_name.requester_group',
	[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP]:'fs.status_page.subscribers.type_name.stakeholder_group',
};

const ALLOWED_SUBSCRIBER_TYPES = [
	SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
	SUBSCRIBER_FORM_TYPES.STAKEHOLDER,
	SUBSCRIBER_FORM_TYPES.AGENT_GROUP,
	SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
	SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP,
];

/** Values for React subscribers list URL query param `active_tab` */
const SUBSCRIBERS_LIST_ACTIVE_TAB = {
	SUBSCRIBERS: 'subscribers',
	SUBSCRIBER_GROUPS: 'subscriber-groups',
};

/** Autocomplete API paths for requester / agent group fields on the subscriber form */
const SUBSCRIBER_FORM_AUTOCOMPLETE_URL = {
	REQUESTER_GROUPS: '/api/_/requester_groups/autocomplete',
	AGENT_GROUPS: '/api/_/groups/autocomplete',
};

const SUBSCRIBER_STATUS_LABEL = {
	1: {'label': 'fs.status_page.subscribers.active', 'className': 'ember-badge-success'},
	2: {'label': 'fs.status_page.subscribers.unverified', 'className': 'ember-badge-error'},
	3: {'label': 'fs.status_page.subscribers.deactivated', 'className': 'ember-badge-grey'},
};

/** Shared subscribed-services count bounds for subscriber + subscriber-group models */
const SUBSCRIBER_SERVICE_SELECTION_LIMITS = {
	min: 1,
	max: 120,
};

const SUBSCRIBER_GROUP_STATUS_LABEL = {
	1: {'label': 'fs.status_page.subscribers.active', 'className': 'ember-badge-success'},
	2: {'label': 'fs.status_page.subscribers.deactivated', 'className': 'ember-badge-grey'},
};

//TODO: ITOM: Remove subscribers_old once the itom_sp_asm feature flag is removed.
const SIDEBAR_CONTEN_OLD = [
	{
		title: 'fs.status_page.side_bar.subscriber.title',
		description: [
			{
				text: 'fs.status_page.side_bar.subscriber.help_text',
			}
		]
	}
];

const SIDEBAR_CONTENT = [
	{
		title: 'fs.status_page.side_bar.subscriber.title',
		description: [
			{
				text: 'fs.status_page.side_bar.subscriber.help_text_new',
			}
		]
	},
	{
		title: 'fs.status_page.side_bar.stakeholder.title',
		description: [
			{
				text: 'fs.status_page.side_bar.stakeholder.help_text',
			}
		]
	}
];


export {
	TABLE_CONFIG,
	TABLE_HEADERS,
	SUBSCRIBERS_MODULE_CONFIG,
	CHANNELS_MAP,
	TABS_CONTENT,
	SUPPORT_URL,
	SUBSCRIBER_SAMPLE_CSV_DOWNLOAD_DEVELOPMENT,
	SUBSCRIBER_SAMPLE_CSV_DOWNLOAD_PRODUCTION,
	SUBSCRIBER_CSV_FILE_SIZE,
	TYPE_FORM_SCHEMA,
	SEND_VERIFICATION_EMAIL_SCHEMA,
	ADD_SUBSCRIBER_TITLE_MAP,
	STAKEHOLDER_SCHEMA,
	ALLOWED_SUBSCRIBER_TYPES,
	SUBSCRIBER_TYPES,
	SIDEBAR_CONTENT,
	SIDEBAR_CONTEN_OLD,
	SUBSCRIBER_STATUS_LABEL,
	SUBSCRIBER_GROUP_STATUS_LABEL,
	SUBSCRIBER_FORM_TYPES,
	INDIVIDUAL_TYPE_MAP,
	INDIVIDUAL_TYPE_LABELS,
	GROUP_TYPE_MAP,
	GROUP_NUMERIC_TYPE_MAP,
	GROUP_TYPE_LABELS,
	GROUP_TYPES,
	SUBSCRIBERS_LIST_ACTIVE_TAB,
	SUBSCRIBER_FORM_AUTOCOMPLETE_URL,
	SUBSCRIBER_SERVICE_SELECTION_LIMITS,
}