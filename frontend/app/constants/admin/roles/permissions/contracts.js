const CONTRACT = {
	id: "contracts",
	children: [{
		dom_type: "check_box",
		id: "view_contracts",
		class: "nested",
		feature: "contract",
		children: [{
				dom_type: "check_box",
				id: "manage_contracts",
				class: "manage"
			},
			{
				dom_type: "check_box",
				id: "delete_contracts",
				class: "enable_manage"
			}
		]

	}]
};

export {
	CONTRACT
}
