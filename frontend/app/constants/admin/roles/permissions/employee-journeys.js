const EMPLOYEE_JOURNEYS = {
	id: "employee_journeys",
	children: [{
		dom_type: "check_box",
		id: "view_journey_requests",
		children: [{
			dom_type: "check_box",
			id: "edit_journey_requests",
			children: [{
				dom_type: "check_box",
				id: "cancel_journey_requests"
			}, {
				dom_type: "check_box",
				id: "delete_journey_requests"
			}]
		}]
	}]
};

export {
	EMPLOYEE_JOURNEYS
}
