import { DATE_OPTIONS } from 'freshservice/constants/filter-fields-options';
import { CUSTOM_DATE_OPTIONS, CHECK_BOX_OPTIONS } from 'freshservice/constants/filter-fields-options';
import { SAAS_MANAGEMENT_PLANS } from 'freshservice/constants/sam/sam-constants';

// Software filter constants
const FILTER_OPTIONS_STATUS = [
  { name: 'managed',      key: 'fs.applications.list.status_map.managed'      },
  { name: 'ignored',      key: 'fs.applications.list.status_map.ignored'      },
  { name: 'restricted',   key: 'fs.applications.list.status_map.restricted'   },
  { name: 'discovered', key: 'fs.applications.list.status_map.discovered' },
  { name: 'disabled',     key: 'fs.applications.list.status_map.disabled'     },
	{ name: 'in_review',     key: 'fs.applications.list.status_map.in_review'     }
];

const SAM_DASHBOARD_CARDS = [
	{
		name: 'discovered',
		label: 'discovered',
		key: 'fs.applications.list.status_map.discovered',
		infoKey: 'fs.applications.list.dashboard_cards_info.discovered'
	}, {
		name: 'inReview',
		label: 'in_review',
		key: 'fs.applications.list.status_map.in_review',
		infoKey: 'fs.applications.list.dashboard_cards_info.in_review'

	}, {
		name: 'managed',
		label: 'managed',
		key: 'fs.applications.list.status_map.managed',
		infoKey: 'fs.applications.list.dashboard_cards_info.managed'

	}, {
		name: 'currentSpend',
		label: 'current_spend',
		key: 'fs.applications.list.current_spend',
		infoKey: 'fs.applications.list.dashboard_cards_info.current_spend',

		showInList: true
	}, {
		name: 'potentialSavings',
		label: 'potential_savings',
		key: 'fs.applications.list.potential_savings',
		infoKey: 'fs.applications.list.dashboard_cards_info.potential_savings',

		showInList: true
	}, {
		name: 'ignored',
		label: 'ignored',
		key: 'fs.applications.list.status_map.ignored',
		infoKey: 'fs.applications.list.dashboard_cards_info.ignored',

		showInDiscovered: true

	}, {
		name: 'disabled',
		label: 'disabled',
		key: 'fs.applications.list.status_map.disabled',
		infoKey: 'fs.applications.list.dashboard_cards_info.disabled',

		showInDiscovered: true

	}, {
		name: 'restricted',
		label: 'restricted',
		key: 'fs.applications.list.status_map.restricted',
		infoKey: 'fs.applications.list.dashboard_cards_info.restricted',

		showInDiscovered: true
	},
]

const FILTER_OPTIONS_TYPE = [
  { name: 'saas',     key: 'fs.common.saas' },
  { name: 'desktop',  key: 'fs.common.desktop' },
  { name: 'mobile',   key: 'fs.common.mobile' }
];
const DEFAULT_CARD_FILTER = {"condition":"status_id","operator":"is_in","value":"discovered","view":"discovered"};

const EXISTING_FILTER_STATUS = ["managed", "restricted", "ignored", "discovered", "disabled", "in_review", null];
const SOFTWARES_DISCOVERED = [{condition:"status_id", operator:"is_in", value:"discovered"}];
const DEFAULT_FILTER = [{"condition": "status_id", "operator":"is_in", "value": "managed"}];
const DEFAULT_SAAS_FILTER = [{"condition": "status_id", "operator":"is_in", "value": "managed"}, {"condition": "application_type", "operator":"is_in", "value": "saas"}];
const DISCOVERED_VIEW_FILTER = {"condition": "status_id", "operator":"is_in"};
const DEFAULT_SELECTED_FILTER = [{ name: "managed", key: "fs.applications.list.status_map.managed", selectType: "multi-select" }];
const SEARCHABLE_FIELDS = ["category_id", "manufacturer_id", "user_id","source"];

const isDefaultFilter = (filter, currentAccount) => {
	return filter === getDefaultFilter(currentAccount);
}
function getDefaultFilter(currentAccount){
	if(currentAccount.hasAnyFeature('saas_app_management', 'saas_app_management_trial') && SAAS_MANAGEMENT_PLANS.includes(currentAccount.subscription.subscription_plan))
		return DEFAULT_SAAS_FILTER;
	return DEFAULT_FILTER;
}
const APPLICATION_FILTER_FIELDS = [
  {
    name: 'status_id',
    selectType: 'multi-select',
    remote: false,
    choices: FILTER_OPTIONS_STATUS,
    default: true,
    fieldType: 'dropdown',
    dataSelectorKey: 'name'
  },
  {
    name: 'application_type',
    selectType: 'multi-select',
    remote: false,
    choices: FILTER_OPTIONS_TYPE,
    default: true,
    fieldType: 'dropdown',
    dataSelectorKey: 'name'
  },
  {
    name: 'category_id',
    selectType: 'multi-select',
    remote: true,
    choices: [],
    default: true,
    searchLink: 'application_categories/suggest',
    searchTarget: 'application_categories',
    optionName: 'name',
    optionValue: 'id',
    fieldType: 'dropdown',
    dataSelectorKey: 'name'
  },
  {
    name: 'manufacturer_id',
    selectType: 'multi-select',
    remote: true,
    choices: [],
    default: true,
    searchLink: 'vendors/search',
    searchTarget: "vendors",
    optionName: 'name',
    optionValue: 'id',
    fieldType: 'dropdown',
    dataSelectorKey: 'name'
  },
  {
    name: 'user_id',
    selectType: 'multi-select',
    remote: true,
    choices: [],
    default: true,
    searchLink: 'search/autocomplete/requesters',
    searchTarget: "results",
    optionName: 'value',
    optionValue: 'id',
    fieldType: 'dropdown',
    dataSelectorKey: 'name'
  },
  {
    name: 'created_at',
    selectType: 'select',
    remote: false,
    choices: DATE_OPTIONS,
    default: true,
    fieldType: 'date',
    dataSelectorKey: 'name'
  },
  {
    name: 'updated_at',
    selectType: 'select',
    remote: false,
    choices: DATE_OPTIONS,
    default: true,
    fieldType: 'date',
    dataSelectorKey: 'name'
  }
];

const SOURCE_FILTER = {
		name: 'source',
		selectType: 'multi-select',
		label: 'source',
		remote: false,
		default: true,
		choices: [],
		optionName: 'name',
		fieldType: 'dropdown',
		dataSelectorKey: 'name',
		placeholder: 'fs.applications.detail.user.filter.placeholders.source'
};

const CUSTOM_FILTER_FIELDS_OPTIONS = {
  date: {
    selectType: 'select',
    remote: false,
    choices: CUSTOM_DATE_OPTIONS,
    fieldType: 'date',
    default: false,
    dataSelectorKey: 'name'
  },
  checkbox: {
    selectType: 'select',
    remote: false,
    choices: CHECK_BOX_OPTIONS,
    fieldType: 'checkbox',
    default: false,
    dataSelectorKey: 'name'
  },
  dropdown_blank: {
    selectType: 'multi-select',
    remote: false,
    choices: [],
    fieldType: 'dropdown',
    default: false,
    dataSelectorKey: 'id'
  }
};

export {
  APPLICATION_FILTER_FIELDS,
  SOURCE_FILTER,
  CUSTOM_FILTER_FIELDS_OPTIONS,
  DEFAULT_FILTER,
	DEFAULT_SAAS_FILTER,
  DEFAULT_SELECTED_FILTER,
  EXISTING_FILTER_STATUS,
  SEARCHABLE_FIELDS,
  SOFTWARES_DISCOVERED,
  DEFAULT_CARD_FILTER,
  DISCOVERED_VIEW_FILTER,
  SAM_DASHBOARD_CARDS,
	isDefaultFilter,
	getDefaultFilter
}
