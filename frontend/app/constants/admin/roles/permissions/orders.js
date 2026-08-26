const PURCHASE_ORDER = {
	id: "orders",
	children: [{
		dom_type: "check_box",
		id: "view_purchase_orders",
		class: "nested",
		children: [{
				dom_type: "check_box",
				id: "create_and_edit_purchase_orders"
			},
			{
				dom_type: "check_box",
				id: "delete_purchase_orders"
			}
		]
	}]
};

export {
	PURCHASE_ORDER
}
