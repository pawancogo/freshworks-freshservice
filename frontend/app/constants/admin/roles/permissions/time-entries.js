const TIME_ENTRIES = {
	id: 'time_entries',
	children: [{
		dom_type: 'check_box',
		id: 'view_time_entries',
		class: 'nested',
		children: [{
				dom_type: 'radio_button',
				id: 'edit_time_entries'
			},
			{
				dom_type: 'radio_button',
				id: 'edit_time_entries_false',
				privilege: '0',
				class: 'default_on_select'
			}
		]},
	],
};

export {
	TIME_ENTRIES
}