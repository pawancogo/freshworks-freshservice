const ALERT = {
	id: "alerts",
	warning_banner: true,
	children : [{
		dom_type: "check_box",
		id: "view_alerts",
		class: "nested",
		dependent_parent: ['edit_ticket_properties'],
		children: [{
			dom_type: "check_box",
			id: "manage_alerts"
		}]
	}]
};

export {
	ALERT
}
