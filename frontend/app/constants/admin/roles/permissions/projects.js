const PROJECT = {
	id: "projects",
	info_banner: true,
	children: [{
		dom_type: "check_box",
		id: "view_projects",
		class: "nested",
		children: [{
				dom_type: "radio_button",
				id: "manage_own_projects",
				class: "nested manage",
				children: [{
					dom_type: "check_box",
					id: "delete_own_projects"
				}]
			},
			{
				dom_type: "radio_button",
				id: "manage_all_projects",
				class: "nested manage",
				children: [{
					dom_type: "check_box",
					id: "delete_all_projects"
				}]
			}
		]
	}]
};

export {
	PROJECT
}
