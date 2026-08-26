const FR_PM = {
	id: "frprojects",
	info_banner: true,
	children: [{
		dom_type: "check_box",
		privilege: "view_projects",
		id: "fr_view_projects",
		info_message: true,
		class: "nested",
		children: [{
			dom_type: "check_box",
			privilege: "work_on_projects",
			id: "fr_work_on_projects",
			info_message: true,
			class: "nested",
			children: [{
				dom_type: "check_box",
				privilege: "manage_own_projects",
				id: "fr_manage_own_projects",
				info_message: true
			}]
		}]
	}]
};

export {
	FR_PM
}
