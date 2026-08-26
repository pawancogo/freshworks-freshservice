const ANNOUNCEMENT = {
	id: "announcements",
	children: [{
			dom_type: "check_box",
			id: "create_announcements",
			class: "nested",
			children: [{
					dom_type: "radio_button",
					id: "edit_announcements"
				},
				{
					dom_type: "radio_button",
					id: "edit_announcements_false",
					privilege: "0",
					class: "default_on_select"
				}
			]
		},
		{
			dom_type: "check_box",
			id: "delete_announcements"
		}
	]
};

export {
	ANNOUNCEMENT
}
