const CMDB = {
	id: "cmdb_assets",
	children: [{
			dom_type: "check_box",
			id: "view_ci",
			class: "nested",
			children: [{
					dom_type: "check_box",
					id: "manage_ci",
					class: "manage"
				},
				{
					dom_type: "check_box",
					id: "delete_ci",
					class: "enable_manage"
				},
				{
					dom_type: 'check_box',
					id: 'export_ci',
					class: "enable_manage"
				}
			]
			
			},
		{
			dom_type: "check_box",
			id: "manage_cost"
		}
	],
	conditionalPermissions: (permission, account) => {
	}
};

export {
	CMDB
}
