import { DATE_OPTIONS } from 'freshservice/constants/filter-fields-options';
import ENV from 'freshservice/config/environment';
import {jsonStringify} from "freshservice/utils/common";

const STATUSCODES = {
	0: {
		key: 'all_software',
		value: 'fs.applications.list.all_software',
	},
	1: {
		key: 'restricted',
		value: 'fs.applications.list.status_map.restricted',
	},
	2: {
		key: 'ignored',
		value: 'fs.applications.list.status_map.ignored',
	},
	3: {
		key: 'managed',
		value: 'fs.applications.list.status_map.managed',
	},
	5: {
		key: 'disabled',
		value: 'fs.applications.list.status_map.disabled',
	},
	4: {
		key: 'discovered',
		value: 'fs.applications.list.status_map.discovered',
	},
	6: {
		key: 'in review',
		value: 'fs.applications.list.status_map.in_review',
	},
};
const NUMBER_FIELD_CHOICES = [
	{ name: 'is', key: 'fs.applications.detail.user.filter.numeric_filter.equal' },
	{
		name: 'is_greater_than_or_equal',
		key: 'fs.applications.detail.user.filter.numeric_filter.greater_than_or_eql',
	},
	{
		name: 'is_less_than_or_equal',
		key: 'fs.applications.detail.user.filter.numeric_filter.less_than_or_eql',
	},
];
const SEARCHABLE_FIELDS = ['source', 'department_id', 'license_type', 'state', 'contract'];

const DISCOVERED = 'discovered';
const IN_REVIEW = 'in_review';
const CURRENT_SPEND = 'currentSpend';
const POTENTIAL_SAVINGS = 'potentialSavings';
const MANAGED = 'managed';

const USAGE_OVERVIEW_GRADIENT_COLOURS = [
	{
		linearGradient: {},
		// green gradient
		stops: [
			[0, 'var(--color-chart-category-01)'],
			[1, 'var(--color-chart-category-01)'],
		],
	},
	{
		linearGradient: {},
		// light red gradient
		stops: [
			[0, 'var(--color-chart-category-12)'],
			[1, 'var(--color-chart-category-12)'],
		],
	},
	{
		linearGradient: {},
		// dark red gradient
		stops: [
			[0, 'var(--color-chart-category-11)'],
			[1, 'var(--color-chart-category-11)'],
		],
	},
	{
		linearGradient: {},
		// yellow gradient
		stops: [
			[0, 'var(--color-chart-category-04)'],
			[1, 'var(--color-chart-category-04)'],
		],
	},
];

// TODO [CLEANUP_CLASSIC_UI]: Remove the below constant once classic ui is sunset
const CLASSIC_USAGE_OVERVIEW_GRADIENT_COLOURS = [
	{
		linearGradient: {},
		// green gradient
		stops: [
			[0, '#58D292'],
			[1, '#15BA97'],
		],
	},
	{
		linearGradient: {},
		// light red gradient
		stops: [
			[0, '#DC3939'],
			[1, '#EA4646'],
		],
	},
	{
		linearGradient: {},
		// dark red gradient
		stops: [
			[0, '#C82124'],
			[1, '#8E090B'],
		],
	},
	{
		linearGradient: {},
		// yellow gradient
		stops: [
			[0, '#FFB11F'],
			[1, '#FFDF53'],
		],
	},
];

const USAGE_OVERVIEW_CONFIG = {
	chart: {
		height: 270,
		width: 400,
		spacingBottom: 30,
	},
	subtitle: {
		text: 'fs.applications.detail.visuals.total_users',
	},
};

// TODO [CLEANUP_CLASSIC_UI]: Remove the below condition once classic ui is sunset
const USAGE_ACTIVE_OVERVIEW_CONFIG = {
	plotOptions: {
		pie: {
			borderColor: 'var(--color-boundary-border-inverse)',
			cursor: 'pointer',
			colors: window.mode === 'modern-ui' ? USAGE_OVERVIEW_GRADIENT_COLOURS : CLASSIC_USAGE_OVERVIEW_GRADIENT_COLOURS,
			states: {
				hover: {
					halo: {
						size: 10,
					},
				},
			},
		},
	},
};

const STATUS_CODES = {
	all: 'fs.applications.list.all_software',
	restricted: 'fs.applications.list.status_map.restricted',
	ignored: 'fs.applications.list.status_map.ignored',
	managed: 'fs.applications.list.status_map.managed',
	discovered: 'fs.applications.list.status_map.discovered',
	disabled: 'fs.applications.list.status_map.disabled',
	in_review: 'fs.applications.list.status_map.in_review',
};

const USER_VIEW_CODES = {
	all: 'fs.common.all',
	low_usage: 'fs.applications.list.status_map.low_usage_users',
	no_usage: 'fs.applications.list.status_map.inactive_users',
	no_usage_data: 'fs.applications.list.status_map.no_usage_users',
	active: 'fs.ams.states.active',
	unlicensed: 'fs.applications.detail.visuals.badge.no_contract',
	deactivated: 'fs.applications.list.status_map.deactivated_users',
};

const SAAS_USAGE_VIEW_CODES = {
	low_usage: 'fs.applications.list.status_map.low_usage_users',
	no_usage_data: 'fs.applications.list.status_map.no_usage_users',
	active: 'fs.ams.states.active',
	no_usage: 'fs.applications.list.status_map.inactive_users'
};

const SAAS_USER_VIEW_CODES = {
	non_stale_user: 'fs.ams.states.active',
	stale_user: 'fs.applications.list.status_map.inactive_users',
	unlicensed: 'fs.applications.detail.visuals.badge.no_contract',
	deactivated: 'fs.applications.list.status_map.deactivated_users'
};

const DEFAULT_SAAS_PARAMS = {
	page: 1,
	per_page: 20,
	view_name: 'non_stale_user',
	filter: jsonStringify([{
		condition: "state",
		value: "0",
		operator: "is_in",
		data: [{
			name: "0",
			value: "Active",
			selectType: "multi-select"
		}]
	}])
}

const USER_VIEW_USAGE_PERCENTAGE = {
	no_usage: {
		condition: "usage_percentage",
		value: 0,
		operator: "is"
	},
	low_usage: {
		condition: "usage_percentage",
		value: 30,
		operator: "is_less_than_or_equal"
	},
	active: {
		condition: "usage_percentage",
		value: 31,
		operator: "is_greater_than_or_equal"
	},
	non_stale_user: {
		condition: "state",
		value: "0",
		operator: "is_in",
		data: [{
			name: "0",
			value: "Active",
			selectType: "multi-select"
		}]
	},
	stale_user: {
		condition: "state",
		value: "1",
		operator: "is_in",
		data: [{
			name: "1",
			value: "Inactive",
			selectType: "multi-select"
		}]
	}
};

const COMPLIANCECODES = {
	0: {
		key: 'un_licensed',
		value: 'fs.applications.detail.visuals.unlicensed',
	},
	1: {
		key: 'compliant',
		value: 'fs.applications.detail.visuals.compliant',
	},
	2: {
		key: 'non_compliant',
		value: 'fs.applications.detail.visuals.non_compliant',
	},
};

const contractStatusMap = {
	1: {
		key: 'draft',
		value: 'fs.applications.detail.license.table.draft',
	},
	2: {
		key: 'pending',
		value: 'fs.applications.detail.license.table.pending',
	},
	3: {
		key: 'approved',
		value: 'fs.applications.detail.license.table.approved',
	},
	4: {
		key: 'active',
		value: 'fs.applications.detail.license.table.active',
	},
	5: {
		key: 'expired',
		value: 'fs.applications.detail.license.table.expired',
	},
	6: {
		key: 'rejected',
		value: 'fs.applications.detail.license.table.rejected',
	},
	7: {
		key: 'cancelled',
		value: 'fs.applications.detail.license.table.cancelled',
	},
	8: {
		key: 'pending_esign',
		value: 'fs.applications.detail.license.table.pending_esign',
	},
	9: {
		key: 'esigned',
		value: 'fs.applications.detail.license.table.esigned',
	},
	10: {
		key: 'decline_esign',
		value: 'fs.applications.detail.license.table.decline_esign',
	},
};

const licenseTypeMap = {
	1: {
		key: 'open_source',
		value: 'fs.applications.detail.license.table.open_source',
	},
	2: {
		key: 'commercial',
		value: 'fs.applications.detail.license.table.commercial',
	},
	3: {
		key: 'volume',
		value: 'fs.applications.detail.license.table.volume',
	},
	4: {
		key: 'enterprise',
		value: 'fs.applications.detail.license.table.enterprise',
	},
	5: {
		key: 'free',
		value: 'fs.applications.detail.license.table.free',
	},
	6: {
		key: 'trial',
		value: 'fs.applications.detail.license.table.trial',
	},
};

const PROPERTY_FIELDS = {
	application_type: {
		label: 'fs.common.type',
		value: 'applicationType',
		domType: 'text',
	},
	managedBy: {
		label: 'fs.common.managed_by',
		value: 'model.managedBy.name',
		imageUrl: 'model.managedBy.avatarUrl',
		domType: 'user',
	},
	manufacturer: {
		label: 'fs.applications.list.manufacturer',
		value: 'model.manufacturer.name',
		domType: 'url',
	},
	category: {
		label: 'fs.applications.list.software_category',
		value: 'model.category',
		domType: 'text',
	},
	notes: {
		label: 'fs.common.notes',
		value: 'model.notes',
		domType: 'paragraph',
	},
};

const PLAIN_FIELD_TYPES = {
	paragraph: true,
	big_number: true,
	decimal: true,
	text: true,
};

const SOFTWARE_TYPES = {
	saas: 'fs.common.saas',
	desktop: 'fs.common.desktop',
	mobile: 'fs.common.mobile',
};

const softwareContractTypeId = 3;

const INSIGHT_STATUS_BADGE_TYPE_MAP = {
	no_usage: 'ember-badge-error',
	low_usage: 'ember-badge-error',
	user_deactivated: 'ember-badge-info',
	no_license: 'ember-badge-info',
};

const INSIGHT_COUNT_TEXT = {
	no_usage: 'fs.applications.detail.visuals.no_usage',
	low_usage: 'fs.applications.detail.visuals.low_usage',
	user_deactivated: 'fs.applications.detail.visuals.user_deactivated',
	no_license: 'fs.applications.detail.visuals.badge.no_contract',
};

const SAVINGS_TEXT = {
	1: 'fs.applications.list.insights_savings_info.monthly',
	3: 'fs.applications.list.insights_savings_info.quarterly',
	6: 'fs.applications.list.insights_savings_info.half_yearly',
	12: 'fs.applications.list.insights_savings_info.annually',
	0: 'fs.applications.list.insights_savings_info.one_time_payment',
	null: 'fs.applications.list.insights_savings_info.one_time_payment',
};

const INSIGHT_CARD_QUERY_PARAMS = {
	no_usage: {
		page: 1,
		per_page: 20,
		view_name: 'no_usage',
	},
	low_usage: {
		page: 1,
		per_page: 20,
		view_name: 'low_usage',
	},
	user_deactivated: {
		page: 1,
		per_page: 20,
		view_name: 'deactivated',
	},
};

const INSIGHT_CARD_END_POINT = {
	no_usage: 'sam.show.application-user',
	low_usage: 'sam.show.application-user',
	user_deactivated: 'sam.show.application-user',
	no_license: 'sam.show.licenses',
	overview: 'sam.show.overview'
};

const INSIGHT_EMPTY_STATE = {
	compliances: '/a/assets/images/empty-states/no-compliance-insights.svg',
	usage: '/a/assets/images/empty-states/no-usage-insights.svg',
	operational: '/a/assets/images/empty-states/no-operational-insights.svg',
};

const DEFAULT_USER_SORT_COLUMNS = ['name', 'department','sources', 'license', 'staleness']

const DEFAULT_USER_COLUMNS = [
	{
		label: '',
		valuePath: 'isSelected',
		sortable: false,
		cellComponent: 'module-sam/light-table-components/checkbox-cell',
		width: '24px',
		cellClassNames: 'check-box-cell',
		sortKey: 'check',
		classNames: 'check-box-header',
	},
	{
		label: 'fs.applications.detail.name',
		valuePath: 'userName',
		sortKey: 'name',
		width: '150px',
		sortable: false,
		classNames: 'user-name-header',
		cellClassNames: 'user-name-cell',
		cellComponent: 'module-sam/light-table-components/link',
	},
	{
		valuePath: 'departmentName',
		sortable: false,
		sortKey: 'department',
		cellComponent: 'module-sam/light-table-components/link',
	},
	{
		label: 'fs.common.source',
		valuePath: 'sources',
		sortable: false,
		sortKey: 'sources',
		maxDisplayCount: 2,
		cellComponent: 'ui-components/ui-pills',
	},
	{
		label: 'fs.common.usage',
		valuePath: 'usageDataPercentage',
		sortable: true,
		sortKey: 'usage_data',
		cellComponent: 'module-sam/light-table-components/formated-cell',
	},
	{
		label: 'fs.common.first_seen',
		valuePath: 'firstUsed',
		sortable: true,
		sortKey: 'first_used',
		cellComponent: 'module-sam/light-table-components/date-field',
	},
	{
		label: 'fs.common.last_seen',
		valuePath: 'lastUsed',
		sortable: true,
		sortKey: 'last_used',
		cellComponent: 'module-sam/light-table-components/date-field',
	},
	{
		label: 'fs.common.assigned_date',
		valuePath: 'allocatedDate',
		classNames: 'user-assigned-date-header',
		cellClassNames: 'user-assigned-date-cell',
		sortable: true,
		sortKey: 'allocated_date',
		cellComponent: 'module-sam/light-table-components/date-field',
	},
	{
		label: 'fs.common.contract',
		valuePath: 'license.name',
		cellClassNames: 'user-license-cell',
		sortable: false,
		sortKey: 'license',
		cellComponent: 'module-sam/light-table-components/link',
	},
];

const DEFAULT_SAAS_USER_COLUMNS =
	{
		label: 'fs.common.state',
		valuePath: 'stalenessValue',
		width: '170px',
		sortable: false,
		sortKey: 'staleness',
		cellClassNames: 'stalenessValue',
		maxDisplayCount: 2,
		cellComponent: 'module-sam/light-table-components/formated-cell'
	};

const USERS_DEFAULT_FILTER = [];
const USERS_FILTER_FIELDS = [
	{
		name: 'department_id',
		selectType: 'multi-select',
		label: ENV.APP.mspEnabled ? 'department_msp' : 'department',
		remote: true,
		default: true,
		displayLable: true,
		hideNullInDropdown: true,
		choices: [],
		searchLink: 'departments/search',
		searchTarget: 'results',
		optionName: 'value',
		optionValue: 'id',
		fieldType: 'dropdown',
		dataSelectorKey: 'name',
		placeholder: ENV.APP.mspEnabled ? 'fs.common.placeholders.company_placeholder' : 'fs.common.placeholders.department_placeholder',
	},
	{
		name: 'usage_percentage',
		comboFilterField: true,
		selectType: 'select',
		translationKey: 'fs.common.usage',
		remote: false,
		choices: NUMBER_FIELD_CHOICES,
		default: true,
		fieldType: 'dropdown',
		dataSelectorKey: 'name',
	},
	{
		name: 'source',
		selectType: 'multi-select',
		label: 'source',
		remote: false,
		default: true,
		choices: [],
		optionName: 'name',
		fieldType: 'dropdown',
		dataSelectorKey: 'name',
		placeholder: 'fs.applications.detail.user.filter.placeholders.source',
	},
	{
		name: 'assigned_date',
		label: 'assigned_date',
		selectType: 'select',
		remote: false,
		choices: DATE_OPTIONS,
		default: DATE_OPTIONS[0],
		fieldType: 'date',
		dataSelectorKey: 'name',
	},

	{
		name: 'first_seen',
		selectType: 'select',
		label: 'first_seen',
		remote: false,
		choices: DATE_OPTIONS,
		default: true,
		fieldType: 'date',
		dataSelectorKey: 'name'
	},
	{
		name: 'last_seen',
		selectType: 'select',
		label: 'last_seen',
		remote: false,
		choices: DATE_OPTIONS,
		default: true,
		fieldType: 'date',
		dataSelectorKey: 'name'
	},
	{
		name: 'state',
		selectType: 'multi-select',
		label: 'state',
		remote: false,
		default: true,
		choices: [],
		optionName: 'name',
		fieldType: 'dropdown',
		dataSelectorKey: 'name',
	},
	{
		name: 'contract',
		selectType: 'multi-select',
		label: 'contract',
		remote: true,
		default: true,
		displayLable: true,
		hideNullInDropdown: true,
		choices: [],
		searchLink: 'contracts/search',
		searchTarget: 'contracts',
		optionName: 'name',
		optionValue: 'id',
		fieldType: 'dropdown',
		dataSelectorKey: 'name',
	}
];

const DATA_TYPE_FIELD_MAPPING = {
	df_number: {
		comboFilterField: true,
		selectType: 'select',
		fieldType: 'dropdown',
		choices: NUMBER_FIELD_CHOICES
	},
	df_string_array: {
		allowCustomOptions: true,
		fieldType: 'dropdown',
		selectType: 'multi-select'
	},
	df_string: {
		allowCustomOptions: true,
		fieldType: 'dropdown',
		selectType: 'multi-select'
	}
};

const SAAS_MANAGEMENT_PLANS = ["Estate", "Forest", "EstateFeb2018", "ForestFeb2018", "Pro", "Enterprise"];

const RELATIONSHIP_MAP_DEFAULT_LEVEL = 1;
const SAAS_MANAGEMENT_BASE_URL = '/admin/saas_management';
const SYNC_STATUS_TAB = '#sync_status';

const SYNC_STATUSES = {
	IN_PROGRESS: 'in_progress',
	FAILED: 'failed',
	INCOMPLETE: 'incomplete',
	SUCCESS: 'success',
};

const CARD_STRING_HEADER_BASE_KEY = 'fs.applications.new_insights';
const CARD_STRING_FOOTER_BASE_KEY = 'fs.applications.new_insights';
const SYNC_STATUSES_CARD_STRINGS = {
	[SYNC_STATUSES.IN_PROGRESS]: {
		type_1: {
			header: CARD_STRING_HEADER_BASE_KEY + '.sync_status_header.user_sync_progress',
			header_singular: CARD_STRING_HEADER_BASE_KEY + '.sync_status_header.user_sync_progress_singular',
			footer: CARD_STRING_FOOTER_BASE_KEY + '.sync_status_footer.sync_inprogress_msg_user_data'
		},
		type_2: {
			header: CARD_STRING_HEADER_BASE_KEY + '.sync_status_header.usage_sync_progress',
			footer: CARD_STRING_FOOTER_BASE_KEY + '.sync_status_footer.sync_inprogress_msg_usage_data',
		}
	},
	[SYNC_STATUSES.FAILED]: {
		header: CARD_STRING_HEADER_BASE_KEY + '.sync_status_header.sync_failed',
		footer: CARD_STRING_FOOTER_BASE_KEY + '.sync_status_footer.sync_failure_msg',
	},
	[SYNC_STATUSES.INCOMPLETE]: {
		header: CARD_STRING_HEADER_BASE_KEY + '.sync_status_header.sync_failed',
		footer: CARD_STRING_FOOTER_BASE_KEY + '.sync_status_footer.sync_failure_msg',
	},
	[SYNC_STATUSES.SUCCESS]: {
		header: CARD_STRING_HEADER_BASE_KEY + '.sync_status_header.sync_success',
		header_singular: CARD_STRING_HEADER_BASE_KEY + '.sync_status_header.sync_success_singular',
		footer: CARD_STRING_FOOTER_BASE_KEY + '.sync_status_footer.sync_success_msg',
	}
}

const EMPTY_STATE_CONFIG = {
	module: 'software',
	module_key: 'software',
	title: 'fs.applications.empty_state.title',
	desc: 'fs.applications.empty_state.desc',
	img: "/a/assets/images/module-sam/empty-state.svg",
	cta: {
		type: 'cards',
		cards: [
			{
				title: 'fs.applications.empty_state.cta.create_assets.title',
				desc: 'fs.applications.empty_state.cta.create_assets.desc',
				action: 'showSoftwareForm',
				icon: 'create',
			},
		],
	},
};

const EMPTY_STATE_DISCOVER_ASSETS_CONFIG = {
	title: 'fs.applications.empty_state.cta.discover_assets.title',
	desc: 'fs.applications.empty_state.cta.discover_assets.desc',
	url: '/itil/probes_ui',
	icon: 'settings-col-customizer',
}

export {
	PROPERTY_FIELDS,
	PLAIN_FIELD_TYPES,
	SOFTWARE_TYPES,
	STATUSCODES,
	STATUS_CODES,
	COMPLIANCECODES,
	softwareContractTypeId,
	contractStatusMap,
	licenseTypeMap,
	USER_VIEW_CODES,
	DEFAULT_SAAS_PARAMS,
	SAAS_USER_VIEW_CODES,
	SAAS_USAGE_VIEW_CODES,
	USER_VIEW_USAGE_PERCENTAGE,
	INSIGHT_STATUS_BADGE_TYPE_MAP,
	INSIGHT_COUNT_TEXT,
	SAVINGS_TEXT,
	DEFAULT_USER_SORT_COLUMNS,
	DEFAULT_USER_COLUMNS,
	DEFAULT_SAAS_USER_COLUMNS,
	INSIGHT_CARD_QUERY_PARAMS,
	INSIGHT_CARD_END_POINT,
	INSIGHT_EMPTY_STATE,
	USAGE_OVERVIEW_CONFIG,
	USAGE_ACTIVE_OVERVIEW_CONFIG,
	DISCOVERED,
	IN_REVIEW,
	POTENTIAL_SAVINGS,
	CURRENT_SPEND,
	MANAGED,
	RELATIONSHIP_MAP_DEFAULT_LEVEL,
	USERS_FILTER_FIELDS,
	DATA_TYPE_FIELD_MAPPING,
	USERS_DEFAULT_FILTER,
	SEARCHABLE_FIELDS,
	SAAS_MANAGEMENT_PLANS,
	SYNC_STATUS_TAB,
	SAAS_MANAGEMENT_BASE_URL,
	SYNC_STATUSES,
	SYNC_STATUSES_CARD_STRINGS,
	EMPTY_STATE_CONFIG,
	EMPTY_STATE_DISCOVER_ASSETS_CONFIG
};
