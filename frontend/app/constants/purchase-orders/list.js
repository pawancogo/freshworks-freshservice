const PURCHASE_ORDER_TABLE_COLUMNS = [
	{
		label: 'fs.purchase_orders.list.po_no',
		valuePath: 'poNumber',
		sortable: true,
		sortKey: 'id',
		cellComponent: 'module-purchase-orders/list/light-table-components/link',
		classNames: 'po-number-header',
		cellClassNames: 'ellipsis po-number',
		width: '200px'
	},
	{
		label: 'fs.purchase_orders.list.name',
		valuePath: 'name',
		sortable: true,
		sortKey: 'name',	
		cellComponent: 'module-purchase-orders/list/light-table-components/link',
		cellClassNames: 'text-semi-bold ellipsis',
		width: '150px'
	},
	{
		label: 'fs.purchase_orders.vendor',
		valuePath: 'vendor.name',
		sortable: false,
		cellClassNames: 'ellipsis',
		width: '150px'
	},
	{
		label: 'fs.purchase_orders.list.delivery_date',
		valuePath: 'expectedDeliveryDate',
		sortable: true,
		sortKey: 'expected_delivery_date',
		cellComponent: 'module-purchase-orders/list/light-table-components/delivery-date-cell',
		width: '172px',
		cellClassNames: 'ellipsis',
	},
	{
		label: 'fs.common.status',
		valuePath: 'poStatus',
		sortable: true,
		sortKey: 'status',
		width: '152px',
		cellClassNames: 'ellipsis',
	},
	{
		label: 'fs.purchase_orders.list.total_cost',
		valuePath: 'totalCost',
		sortable: true,
		sortKey: 'total_cost',
		classNames: 'total-cost-header',
		width: '176px',
		cellClassNames: 'ellipsis',
		cellComponent: 'module-purchase-orders/light-table-components/formated-cell',
		isCurrencyField: true
	}
];

const PURCHASE_ORDERS_PER_PAGE = 30;
const PO_ID_PREFIX = "#PO-";

const WORKSPACE_COLUMN = {
	label: 'fs.purchase_orders.workspace_id',
	valuePath: 'workspace',
	sortable: true,
	sortKey: 'workspace',
	cellComponent: 'module-purchase-orders/list/light-table-components/workspace',
	classNames: 'po-number-header',
	cellClassNames: 'ellipsis',
	width: '150px'
};

const EMPTY_STATE_CONFIG = {
	module: 'purchase-orders',
	module_key: 'purchase_order',
	title: 'fs.purchase_orders.empty_state.title',
	desc: 'fs.purchase_orders.empty_state.desc',
	img: "/a/assets/images/module-purchase-orders/empty-state.svg",
	cta: {
		type: 'button',
		url: 'purchase_orders.new',
		text: 'fs.purchase_orders.empty_state.cta',
		isEmberRoute: true
	},
};

export {
	PURCHASE_ORDER_TABLE_COLUMNS,
	PURCHASE_ORDERS_PER_PAGE,
	PO_ID_PREFIX,
	WORKSPACE_COLUMN,
	EMPTY_STATE_CONFIG
};
