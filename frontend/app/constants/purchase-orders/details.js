const SR_STARTINGPAGE = 1;
const SR_PERPAGE = 30;

const FILTERS_LABELS = {
	active: 'fs.purchase_orders.details.associations_tab.active',
	archived: 'fs.purchase_orders.details.associations_tab.archived'
};

const ALL_ASSET = { 
	id: '-1',
	name: 'fs.assets.associate_assets.all_assets'
};

const PO_TABLE_COLUMNS = [
	{
		labelKey      : 'fs.purchase_orders.details.item_name',
		valuePath     : 'item_name',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-purchase-orders/light-table-components/formated-cell',
	},
	{
		labelKey      : 'fs.common.description',
		valuePath     : 'description',
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-purchase-orders/light-table-components/formated-cell'
	},
	{
		labelKey      : 'fs.purchase_orders.details.cost_per_item',
		valuePath     : 'cost',
		hidden        : false,
		sortable      : false,
		width					:	"180px",
		cellComponent : 'module-purchase-orders/light-table-components/formated-cell',
		isCurrencyField: true
	},
	{
		labelKey      : 'fs.purchase_orders.details.quantity',
		valuePath     : 'quantity',
		hidden        : false,
		sortable      : true,
		width					:	"140px",
		cellComponent : 'module-purchase-orders/light-table-components/formated-cell',
	},
	{
		labelKey      : 'fs.purchase_orders.details.ordered_vs_received',
		valuePath     : 'received',
		hidden        : true,
		sortable      : false,
		width					:	"180px",
		cellClassNames: 'grey-cell-bg',
		cellComponent : 'module-purchase-orders/light-table-components/ordered-vs-received',
	},
	{
		labelKey      : 'fs.purchase_orders.list.status_map.pending',
		valuePath     : 'pending',
		hidden        : true,
		sortable      : false,
		width					:	"100px",
		cellClassNames: 'grey-cell-bg',
		cellComponent : 'module-purchase-orders/light-table-components/pending-items-cell',

	},
	{
		labelKey      : 'fs.purchase_orders.details.tax_rate',
		valuePath     : 'tax_percentage',
		width					:	"140px",
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-purchase-orders/light-table-components/formated-cell'
	},
	{
		labelKey      : 'fs.purchase_orders.details.total',
		valuePath     : 'total_cost',
		width					:	"140px",
		hidden        : false,
		sortable      : false,
		cellComponent : 'module-purchase-orders/light-table-components/formated-cell',
		isCurrencyField: true
	}

];

const STATUSCODES ={

  5 :{
    key: "approved",
    value: ('fs.purchase_orders.list.status_map.approved')
  },
	10 :{
    key: "cancelled",
		value: ('fs.purchase_orders.list.status_map.cancelled')
	},
	15 :{
    key: "closed",
		value: ('fs.purchase_orders.list.status_map.closed')
  },
	20 :{
    key: "open",
		value: ('fs.purchase_orders.list.status_map.open')
	},
	25 :{
    key: "ordered",
		value: ('fs.purchase_orders.list.status_map.ordered')
	},
	30 :{
    key: "partially_received",
		value: ('fs.purchase_orders.list.status_map.partially_received')
  },
  35 :{
    key: "pending_approval",
		value: ('fs.purchase_orders.list.status_map.pending_approval')
  },
  40 :{
    key: "received",
		value: ('fs.purchase_orders.list.status_map.received')
	},
  45 :{
    key: "rejected",
		value: ('fs.purchase_orders.list.status_map.rejected')
	}
};

const APPROVALTYPES = {
  1 :{
    key: "all",
    value: ('fs.purchase_orders.details.approvalType.all')
  },
	2 :{
    key: "any",
		value: ('fs.purchase_orders.details.approvalType.any')
	},
	3 :{
    key: "majority",
		value: ('fs.purchase_orders.details.approvalType.majority')
  }
};

const APPROVALSTATUS = {
	requested: {
		icon: "arrow-right-circle",
		class: ""
	},
	approved: {
		icon: "checkmark-green",
		class: "approve"
	},
	rejected: {
		icon: "cross-red-bg",
		class: "reject"
	},
	cancelled: {
		icon: "close-grey",
		class: ""
	}
};

const APPROVALSTATUSBYKEY = {
	0: 'requested',
	1: 'approved',
	2: 'rejected',
	3: 'cancelled'
}

const APPROVALKEYBYSTATUS = {
	requested: 0,
	approved: 1,
	rejected: 2,
	cancelled: 3
}

const TICKETSTATUSCODE  = {
	2: {
		key: "open",
		value: ('fs.purchase_orders.list.status_map.open')
	},
	3: {
		key: "pending",
		value: ('fs.purchase_orders.list.status_map.pending')
	},
	4: {
		key: "resolved",
		value: ('fs.purchase_orders.list.status_map.resolved')
	},
	5: {
		key: "closed",
		value: ('fs.purchase_orders.list.status_map.closed')
	}
}
//Actions allowed based on status.This list gets hydrated with false for actions based on API response
const STATUSACTIONS = [
	"vendorUpdate"
	,"update"
	,"addAttachment"
	,"deleteAttachment"
	,"addApproval"
	,"deleteApproval"
	,"associations"
	,"statusUpdate"
];

const OPEN_STATUSCODE = 20;
const CLOSEDSTATUSCODE = 15;
const PARTLY_REC_STATUSCODE = 30;
const CANCELLED_STATUSCODE = 10;
const REJECTED_STATUSCODE = 45;
const ORDERED_STATUSCODE = 25;
const PENDING_APPROVAL_STATUSCODE = 35;
const APPROVED_STATUSCODE = 5;
const RECEIVED_STATUSCODE = 40;

const ALLOWED_STATUS = [15, 25, 30, 40];

// D42 Actions dropdown configuration
const D42_ACTIONS_CONFIG = {
	[ORDERED_STATUSCODE]: [
		{ key: 'receive_items', labelKey: 'fs.purchase_orders.details.receive_items' }
	],
	[PARTLY_REC_STATUSCODE]: [
		{ key: 'receive_items', labelKey: 'fs.purchase_orders.details.receive_items' },
		{ key: 'associate_items', labelKey: 'fs.purchase_orders.details.associate_items' }
	],
	[RECEIVED_STATUSCODE]: [
		{ key: 'associate_items', labelKey: 'fs.purchase_orders.details.associate_items' }
	]
};

export {
	PO_TABLE_COLUMNS,
	STATUSCODES,
	APPROVALTYPES,
	APPROVALSTATUSBYKEY,
	APPROVALKEYBYSTATUS,
	STATUSACTIONS,
	CLOSEDSTATUSCODE,
	PARTLY_REC_STATUSCODE,
	APPROVALSTATUS,
	TICKETSTATUSCODE,
	SR_STARTINGPAGE,
	SR_PERPAGE,
	CANCELLED_STATUSCODE,
	ALLOWED_STATUS,
	REJECTED_STATUSCODE,
	FILTERS_LABELS,
	ORDERED_STATUSCODE,
	OPEN_STATUSCODE,
	PENDING_APPROVAL_STATUSCODE,
	APPROVED_STATUSCODE,
	RECEIVED_STATUSCODE,
	D42_ACTIONS_CONFIG,
	ALL_ASSET
}
