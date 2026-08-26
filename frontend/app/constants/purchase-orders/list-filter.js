import ENV from 'freshservice/config/environment';

// Purchase order filter constants
const FILTER_OPTIONS_STATUS = [
  { name: 'approved',      key: 'fs.purchase_orders.list.status_map.approved', id: "5" },
  { name: 'cancelled',      key: 'fs.purchase_orders.list.status_map.cancelled', id: "10" },
  { name: 'closed',      key: 'fs.purchase_orders.list.status_map.closed', id: "15" },
  { name: 'open',      key: 'fs.purchase_orders.list.status_map.open', id: "20" },
  { name: 'ordered',      key: 'fs.purchase_orders.list.status_map.ordered', id:"25" },
  { name: 'partially_received',      key: 'fs.purchase_orders.list.status_map.partially_received', id: "30" },
  { name: 'pending_approval',      key: 'fs.purchase_orders.list.status_map.pending_approval', id: "35" },
	{ name: 'received',      key: 'fs.purchase_orders.list.status_map.received', id: "40" },
	{ name: 'rejected',      key: 'fs.purchase_orders.list.status_map.rejected', id: "45" }
];

const PO_DATE_OPTIONS = [
	{ name: 'any_time',      	key: 'fs.common.any_time'				},
	{ name: 'today', 		 	key: 'fs.common.date.today'				},
	{ name: 'yesterday', 	 	key: 'fs.common.date.yesterday'			},
	{ name: 'week',          	key: 'fs.common.date.this_week'			},
	{ name: 'month', 	     	key: 'fs.common.date.this_month'		},
	{ name: 'two_months',    	key: 'fs.common.date.last_two_months'	},
	{ name: 'six_months',    	key: 'fs.common.date.last_six_months'	},
	{ name: '-1',    	key: 'fs.common.none'	}
];

const PO_DATE_OPTIONS_WITHOUT_NONE = PO_DATE_OPTIONS.slice(0,-1); // Removing None option for created date filter
const DEFAULT_FILTER = [];
const SEARCHABLE_FIELDS = ["status_id", "raised_by", "user_id","vendor_id", "department_id"];

const PO_FILTER_FIELDS = [
  {
    name: 'vendor_id',
		selectType: 'multi-select',
    remote: true,
    choices: [],
    default: true,
    searchLink: 'vendors/search',
    searchTarget: "vendors",
    optionName: 'name',
    optionValue: 'id',
    fieldType: 'dropdown',
		dataSelectorKey: 'name',
		placeholder: 'fs.purchase_orders.placeholders.vendor_placeholder'
  },
	{
    name: 'created_at',
    selectType: 'select',
    remote: false,
    choices: PO_DATE_OPTIONS_WITHOUT_NONE,
    default: true,
    fieldType: 'date',
    dataSelectorKey: 'name'
  },
  {
    name: 'expected_delivery_date',
    selectType: 'select',
    remote: false,
    choices: PO_DATE_OPTIONS,
    default: true,
    fieldType: 'date',
    dataSelectorKey: 'name'
  },
  {
    name: 'user_id',
    selectType: 'multi-select',
    remote: true,
    choices: [],
    default: true,
    searchLink: 'search/autocomplete/agents',
    searchTarget: "results",
    optionName: 'value',
    optionValue: 'user_id',
    fieldType: 'dropdown',
		dataSelectorKey: 'name',
		placeholder: 'fs.purchase_orders.placeholders.raised_by_placeholder'
	},
	{
    name: 'status_id',
    selectType: 'multi-select',
    remote: false,
    choices: FILTER_OPTIONS_STATUS,
		default: true,
		optionName: 'value',
    optionValue: 'id',
    fieldType: 'dropdown',
		dataSelectorKey: 'id',
		placeholder: 'fs.purchase_orders.placeholders.status_placeholder'
	},{
    name: 'department_id',
    selectType: 'multi-select',
    label: ENV.APP.mspEnabled ? 'department_msp' : 'department',
    remote: true,
		default: true,
    choices: [],
    searchLink: 'departments/search',
    searchTarget: "results",
    optionName: 'value',
    optionValue: 'id',
    fieldType: 'dropdown',
		dataSelectorKey: 'name',
    placeholder: ENV.APP.mspEnabled ? 'fs.common.placeholders.company_placeholder' : 'fs.common.placeholders.department_placeholder',
    displayLable: true
  }
	//, COMMENTING THIS FOR NOW, will be added in future
	// {
  //   name: 'total_cost',
  //   remote: false,
  //   choices: [],
  //   default: true,
  //   fieldType: 'text',
  //   dataSelectorKey: 'value'
	// }

];

export {
  PO_FILTER_FIELDS,
  DEFAULT_FILTER,
  SEARCHABLE_FIELDS
}
