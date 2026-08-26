const RECEIVE_PO_TABLE_COLUMNS = [

	{
		label      : 'fs.purchase_orders.details.item_name',
		valuePath     : 'item_name',
		sortable      : false,
		width: '200px',
		cellComponent : 'module-purchase-orders/light-table-components/formated-cell',
	},
	{
		label      : 'fs.purchase_orders.list.status_map.received',
		valuePath     : 'currentReceived',
		hidden        : false,
		sortable      : false,
		width					:	"62px",
		cellComponent: 'module-purchase-orders/light-table-components/received-items-cell'
	},
	{
		label      : 'fs.purchase_orders.list.status_map.ordered',
		valuePath     : 'quantity',
		hidden        : false,
		sortable      : false,
		width					:	"60px",
		cellComponent : 'module-purchase-orders/light-table-components/formated-cell',
	},{
		label      : 'fs.purchase_orders.list.status_map.pending',
		valuePath     : 'pending',
		hidden        : false,
		sortable      : false,
		width					:	"60px",
		cellComponent : 'module-purchase-orders/light-table-components/pending-items-cell',
	}
];


export {
	RECEIVE_PO_TABLE_COLUMNS

};
