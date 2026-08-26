import { getPaginatedDataFromArray} from '../helpers/paginate';

export default function timeEntries(server) {

	// Default + custom fields
	server.get('api/_/time_sheet_fields', () => ({
		'time_sheet_fields': [
			{
				'id': '2e42f489762a1bc0e63a1c0e709abf8c418f', 'name': 'task_id', 'default': true, 'position': 1, 'deleted': false, 'required': false,
				'visible': true, 'custom': false, 'label': 'Task', 'placeholder': '', 'type': 1003, 'fields': [], 'field_options': {}, 'dom_type': 'dropdown_blank',
				'column_name': null, 'choices': [], 'choices_hash': {}
			},
			{
				'id': '7977c4e78278b2432bb743612dc9473537ce', 'name': 'user_id', 'default': true, 'position': 2, 'deleted': false, 'required': true,
				'visible': true, 'custom': false, 'label': 'Agent', 'placeholder': '', 'type': 1003, 'fields': [], 'field_options': {}, 'dom_type': 'dropdown_blank',
				'column_name': null, 'choices': [], 'choices_hash': {}
			},
			{
				'id': 'f06884c9319fc570eda0d173c3425f0b800a', 'name': 'time_spent', 'default': true, 'position': 3, 'deleted': false, 'required': false,
				'visible': true, 'custom': false, 'label': 'Hours', 'placeholder': 'HH:MM', 'type': 1001, 'fields': [],
				'field_options': {}, 'dom_type': 'text', 'column_name': null, 'choices': [], 'choices_hash': {}
			},
			{
				'id': 'e28d373ae79fc12b81d648cd72688f708ed4', 'name': 'billable', 'default': true, 'position': 4, 'deleted': false, 'required': false,
				'visible': true, 'custom': false, 'label': 'Billable', 'placeholder': '', 'type': 1006, 'fields': [], 'field_options': {},
				'dom_type': 'checkbox', 'column_name': null, 'choices': [], 'choices_hash': {}
			},
			{
				'id': 'fd11e43d98e7a257e3b5d57a33cf14684d75', 'name': 'note', 'default': true, 'position': 5, 'deleted': false, 'required': false,
				'visible': true, 'custom': false, 'label': 'Note', 'placeholder': '', 'type': 1008, 'fields': [], 'field_options': {},
				'dom_type': 'paragraph', 'column_name': null, 'choices': [], 'choices_hash': {}
			},
			{
				'id': '35b073a9-f57b-40f9-bf87-c9d2a6971ca1', 'name': 'cf_custom_text_1', 'default': false, 'position': 6, 'deleted': false,
				'required': false, 'visible': true, 'custom': true, 'label': 'Custom Text 1', 'placeholder': 'Custom Text 1', 'type': 1001,
				'fields': [], 'field_options': { 'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true',
				'required_for_closure': 'false', 'visible_in_public': 'false' }, 'dom_type': 'text', 'column_name': 'cf_blob01', 'choices': [], 'choices_hash': {}
			},
			{
				'id': '6ccf4dbd-531c-4c17-b58f-9face413cf22', 'name': 'cf_custom_para_1', 'default': false, 'position': 7, 'deleted': false, 'required': false,
				'visible': true, 'custom': true, 'label': 'Custom Para 1', 'placeholder': 'Custom Para 1', 'type': 1008, 'fields': [],
				'field_options': { 'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true', 'required_for_closure': 'false',
				'visible_in_public': 'false' }, 'dom_type': 'paragraph', 'column_name': 'cf_blob16', 'choices': [], 'choices_hash': {}
			},
			{
				'id': '5e666684-49cf-43a5-b6e0-7386b72845ea', 'name': 'cf_custom_cb_1', 'default': false, 'position': 8, 'deleted': false, 'required': true,
				'visible': true, 'custom': true, 'label': 'Custom Cb 1', 'placeholder': '', 'type': 1006, 'fields': [],
				'field_options': { 'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true', 'required_for_closure': 'false',
				'visible_in_public': 'false' }, 'dom_type': 'checkbox', 'column_name': 'cf_boolean01', 'choices': [], 'choices_hash': {}
			},
			{
				'id': 'b53eace0c11d9173480b95230ace01e9ac83', 'name': 'executed_at', 'default': true, 'position': 9, 'deleted': false, 'required': true,
				'visible': true, 'custom': false, 'label': 'On', 'placeholder': '', 'type': 1018, 'fields': [], 'field_options': { 'date_only': 'true' },
				'dom_type': 'date', 'column_name': null, 'choices': [], 'choices_hash': {}
			},
			{
				'id': 'da1a1d13-b290-4060-b014-e9ba125f6edf', 'name': 'cf_custom_number_1', 'default': false, 'position': 10, 'deleted': false, 'required': false,
				'visible': true, 'custom': true, 'label': 'Custom Number 1', 'placeholder': 'Custom Number 1', 'type': 1021, 'fields': [],
				'field_options': {
					'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true', 'required_for_closure': 'false',
					'visible_in_public': 'false'
				}, 'dom_type': 'big_number', 'column_name': 'cf_bigint01', 'choices': [], 'choices_hash': {}
			},
			{
				'id': '8c464d87-73d0-4fa9-b875-3d4821e48eac', 'name': 'cf_custom_dd_1', 'default': false, 'position': 11, 'deleted': false, 'required': false,
				'visible': true, 'custom': true, 'label': 'Custom DD 1', 'placeholder': '', 'type': 1003, 'fields': [],
				'field_options': {
					'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true', 'required_for_closure': 'false',
					'visible_in_public': 'false'
				},
				'dom_type': 'dropdown_blank', 'column_name': 'cf_number01',
				'choices': [
					{ 'id': '1', 'account_id': 6957498, 'type': null, 'internal_name': null, 'value': 'First Choice', 'position': 1, 'editable': false, 'custom': false, 'dependent_ids': {}, 'field_id': '8c464d87-73d0-4fa9-b875-3d4821e48eac' },
					{ 'id': '2', 'account_id': 6957498, 'type': null, 'internal_name': null, 'value': 'Second Choice', 'position': 2, 'editable': false, 'custom': false, 'dependent_ids': {}, 'field_id': '8c464d87-73d0-4fa9-b875-3d4821e48eac' }
				],
				'choices_hash': { '1': 'First Choice', '2': 'Second Choice' }
			},
			{
				'id': '0cd9cdf0-5996-4700-83e8-79f3c061d548', 'name': 'cf_custom_datetime_1', 'default': false, 'position': 12, 'deleted': false, 'required': false,
				'visible': true, 'custom': true, 'label': 'Custom Datetime 1', 'placeholder': '', 'type': 1018, 'fields': [],
				'field_options': { 'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true', 'required_for_closure': 'false',
				'visible_in_public': 'false' }, 'dom_type': 'date', 'column_name': 'cf_date01', 'choices': [], 'choices_hash': {} },
			{
				'id': 'fa5feaaa-4573-4fb5-a8d8-d2d218590781', 'name': 'cf_custom_dateonly_1', 'default': false, 'position': 13, 'deleted': false, 'required': false,
				'visible': true, 'custom': true, 'label': 'Custom Dateonly 1', 'placeholder': '', 'type': 1018, 'fields': [],
				'field_options': { 'pdf': 'true', 'date_only': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true',
				'required_for_closure': 'false', 'visible_in_public': 'false' }, 'dom_type': 'date', 'column_name': 'cf_date02', 'choices': [], 'choices_hash': {}
			},
			{
				'id': 'efa9e390-9b33-4292-a7be-ac214adaa1f6', 'name': 'cf_custom_decimal_1', 'default': false, 'position': 14, 'deleted': false, 'required': false,
				'visible': true, 'custom': true, 'label': 'Custom Decimal 1', 'placeholder': 'Custom Decimal 1', 'type': 1010, 'fields': [],
				'field_options': { 'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true', 'required_for_closure': 'false',
				'visible_in_public': 'false' }, 'dom_type': 'decimal', 'column_name': 'cf_decimal01', 'choices': [], 'choices_hash': {}
			},
			{
				'id': '513d01b2-8ac1-4d57-b809-be1f144db45e', 'name': 'cf_custom_url_1', 'default': false, 'position': 15, 'deleted': false, 'required': false,
				'visible': true, 'custom': true, 'label': 'Custom URL 1', 'placeholder': 'https://www.freshservice.com', 'type': 1009, 'fields': [],
				'field_options': { 'pdf': 'true', 'required_for_create': 'false', 'visible_in_portal': 'true', 'required_for_closure': 'false',
				'visible_in_public': 'false' }, 'dom_type': 'url', 'column_name': 'cf_blob02', 'choices': [], 'choices_hash': {}
			}
		]
	}));

	// List
	server.get('/api/_/:moduleName/:entityId/time_entries', (schema, request) => {
		let { per_page: perPage = 30, offset = 0 } = request.queryParams; // 'page' is not used due to offset-based-infinity model
		let paginated = getPaginatedDataFromArray(schema.db.timeEntries, perPage, (offset/perPage)+1);

		return {
			time_entries: paginated.data.map(function (timeEntry) {
				!timeEntry.agent && (timeEntry.agent = schema.db.agents.find(timeEntry.agent_id));
				return timeEntry;
			})
		}
	});

	// Show
	server.get('/api/_/:moduleName/:entityId/time_entries/:timeEntryId', (schema, request) => {
		return {
			time_entry: schema.db.timeEntries.find(request.params.timeEntryId)
		}
	});

	// Create
	server.post('/api/_/:moduleName/:entityId/time_entries', (schema, request) => {
		let payload = JSON.parse(request.requestBody);
		payload.timer_running = true; // auto start timer on create as BE does

		return schema.create('time-entry', payload);
	});

	// Update
	server.put('/api/_/:moduleName/:entityId/time_entries/:timeEntryId', (schema, request) => {
		let payload = JSON.parse(request.requestBody);
		let timeEntry = schema.timeEntries.find(request.params.timeEntryId);
		timeEntry.update({...payload});

		return timeEntry;
	});

	// Delete
	server.delete('/api/_/:moduleName/:entityId/time_entries/:timeEntryId', () => {
		return new Response(204);
	});

	// Toggle
	server.put('/api/_/:moduleName/:entityId/time_entries/:timeEntryId/toggle-timer', (schema, request) => {
		let timeEntry = schema.timeEntries.find(request.params.timeEntryId);
		timeEntry.update({ timer_running: !timeEntry.timer_running });

		return timeEntry;
	});
}
