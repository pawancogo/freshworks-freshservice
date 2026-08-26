import ENV from 'freshservice/config/environment';
import { validator } from 'ember-cp-validations';
import { URL_REGEX } from 'freshservice/constants/app-constants';

const PURCHASE_DETAILS_TABLE_COLUMNS =[
	{
		label: '',
		sortable: false,
		width: '31px',
		syncArray: true,
		cellComponent: 'module-purchase-orders/purchase-order-form/po-rule/rule-remove'
	},
	{
		labelKey: 'fs.purchase_orders.details.item_name',
		valuePath: 'item_name',
		sortable: false,
		syncArray: true,
		cellComponent: 'module-purchase-orders/purchase-order-form/input-select'
	},
	{
		labelKey: 'fs.common.description',
		valuePath: 'description',
		sortable: false,
		cellComponent: 'module-purchase-orders/purchase-order-form/po-rule/inline-editor'
	},
	{
		labelKey: 'fs.purchase_orders.details.cost_per_item',
		valuePath: 'cost',
		sortable: false,
		cellComponent: 'module-purchase-orders/purchase-order-form/po-rule/inline-editor',
		isCurrencyField: true
	},
	{
		labelKey: 'fs.purchase_orders.details.quantity',
		valuePath: 'quantity',
		sortable: false,
		cellComponent: 'module-purchase-orders/purchase-order-form/po-rule/inline-editor'
	},
	{
		labelKey: 'fs.purchase_orders.details.tax_rate',
		valuePath: 'tax_percentage',
		sortable: false,
		cellComponent: 'module-purchase-orders/purchase-order-form/po-rule/inline-editor'
	},
	{
		labelKey: 'fs.purchase_orders.details.total',
		valuePath: 'total_cost',
		sortable: false,
		width: '137px',
		cellClassNames: 'total-item-cost',
		cellComponent : 'module-purchase-orders/light-table-components/formated-cell',
		isCurrencyField: true
	}
]

// Item Type Constants
const ITEM_TYPE = {
	PRODUCT: 1,
	SOFTWARE: 2,
	OTHER: 3,
	D42_HARDWARE: 11,
	D42_PART: 12,
	D42_SOFTWARE: 13
};

// Item Type Names for D42
const D42_ITEM_TYPE_NAMES = {
	HARDWARE_MODELS: 'hardwareModels',
	PART_MODELS: 'partModels',
	SOFTWARE: 'software'
};

const NEW_PURCHASE_ITEM = {
	item_type: ITEM_TYPE.OTHER, //integer ( 1 - product / 2 - software / 3- other / 11 - d42_hardware / 12 - d42_part / 13 - d42_software)
	item_name: '',
	description: '',
	cost: null,
	quantity: 1,
	tax_percentage: 0
}
//Currency cannot be changed in closed, partially(received) and pending approval status
const CURRENCYFREEZESTATUS = [15, 25, 30, 35, 40];

const VENDORS_PER_PAGE = 60;

const DEPARTMENT_FIELD = "department_id";
const DEPARTMENT_URL = ENV.environment === "development"
? `${ENV.APP.hostURL}/api/_/search/autocomplete/departments`
: `/api/_/search/autocomplete/departments`;

const DEPARTMENT_FORM_FIELD = {
	inputType: "auto-complete",
	editable: true,
	renderInPlace: true,
	optionLabelPath: "value",
	optionTargetPath: "results",
	optionValuePath: "id",
	name: DEPARTMENT_FIELD,
	searchEnabled: true,
	fieldOptions: {
		lookup_prefetch_url:DEPARTMENT_URL,
		allowClear: true
	},
	link: DEPARTMENT_URL
};

const CONTINENT_BY_CURRENCY_CODE = {
	'EUR':'Europe'
};

const CURRENCY_CODE = {
	'EURO': 'EUR'
};

const CUSTOM_FIELD_VALIDATION_MAP = {
	'text-field': validator('length', {
		max: 255
	}),
	'textarea-field': validator('length', {
		max: 65535
	}),
	'number-field': validator('number', {
		allowBlank: true,
		allowString: true,
		gte: -999999999,
		lte: 999999999
	}),
	'url-field': validator('format', {
		messageKey: 'fs.validation.invalid_url_format',
		allowBlank: true,
		type: 'url',
		regex: URL_REGEX
	})
}

export {
	NEW_PURCHASE_ITEM,
	PURCHASE_DETAILS_TABLE_COLUMNS,
	VENDORS_PER_PAGE,
	CURRENCYFREEZESTATUS,
	DEPARTMENT_FORM_FIELD,
	DEPARTMENT_FIELD,
	CONTINENT_BY_CURRENCY_CODE,
	CURRENCY_CODE,
	CUSTOM_FIELD_VALIDATION_MAP,
	ITEM_TYPE,
	D42_ITEM_TYPE_NAMES
};
