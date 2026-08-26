import ALERT_FORM_FIELDS from "freshservice/mirage/fixtures/alert-form-fields";

function getFilterOptions(db, request) {
	let json = this.serialize(db.alerts.all());
	let { context, term } = request.queryParams;
	let getOptions = name => json.alerts.map(a => a[name]).flat();
	let options = getOptions(context);
	if (term) {
		options = options.filter(o => o.toLowerCase().includes(term.toLowerCase()))
	}
	return { results: options };
}

function markAlertsAsResolved(db, request) {
	let alertIds = JSON.parse(JSON.parse(request.requestBody).ids);
	// --> state update part happens here <--
	let random = arr => arr[Math.floor(Math.random() * arr.length)];
	let success = { status: 'success' };
	let error = { status: 'error', ids: [random(alertIds)] };

	let responses = [success, error];
	return random(responses); // returns success / failure object randomly
}

function getAlerts(db, request) {

	// Get single alert
	if (request.params?.alert_id) {
		const alert = db.alerts.findBy({id : request.params['alert_id']})
		return alert;
	} else {	// Get all alerts
		let filteredAlerts = db.alerts.all()
		if (request.queryParams.view === 'archived') {
			filteredAlerts = filteredAlerts.filter(alert => alert.archived)
		} else {
			filteredAlerts = filteredAlerts.filter(alert => !alert.archived)
		}
		let results = this.serialize(filteredAlerts);
		let start = 0, end = results.alerts.length;
		let { page, per_page = 30, order_by, order_type, filter } = request.queryParams;

		//1. Calculate offsets for pagination
		if (page) {
			start = (parseInt(page) - 1) * parseInt(per_page);
			end = start + parseInt(per_page);
		}

		// 2. Sort on given order and field, if applicable
		if (order_by && order_type) {
			let sorter = (a, b) => ((order_type === 'asc' ? a[order_by] > b[order_by] : a[order_by] < b[order_by]) ? 1 : -1);
			results.alerts.sort(sorter);
		}

		// 3. Filter on first given fields, if applicable, for brevity
		if (filter) {
			filter = JSON.parse(decodeURIComponent(filter));
			filter = ((typeof filter === "string") ? JSON.parse(filter) : filter)[0];

			let filterByField = (field) => {
				if(field === "incident_id"){
					const fieldValue = filter.value
					results.alerts = results.alerts.filter((alert) => {
						return alert[field] === fieldValue;
					})
				} else if(field === "workspace_id"){
					//Do nothing
				} else if (field === "asset_id") {
					results.alerts = results.alerts.filter((alert) => alert.assets.some((asset) => `${asset.id}` === filter.value[0]));
				}	else if (filter.condition === field) {
					let fields = (typeof filter.value === "string") ? JSON.parse(filter.value) : filter.value;
					fields = fields.map(s => s.toLowerCase());
					results.alerts = results.alerts.filter((alert) => {
						return ((typeof alert[field] === 'string')
							? fields.includes(alert[field])
							: (alert[field].map(a => a.toLowerCase())).any(a => fields.includes(a)));
					});
				}
			};

			// 3.1 Filtering by dates is omitted for brevity
			filterByField(filter.condition);
		}

		// 4. Paginate the data and respond
		let response = {
			alerts: results.alerts.slice(start, end),
			meta  : { total_count: results.alerts.length }
		};
		return response;
	}
}

function createNewTicketForAlert(db, request) {
	return {
		"alert_ticket": {
			"id": 7011818507,
			"subject": request.params["subject"],
			"priority": request.params["priority"],
			"requester_id": request.params["requester_id"],
			"status": request.params["status"],
			"description": request.params["description"],
			"tags": [],
			"group_id": null,
			"display_id": 200415
		}
	}
}

function bulkUpdate( schema, request ) {
	let updatedData = {}
	const attrs = JSON.parse(request.requestBody);
	if (attrs.update_field === "state") {
		updatedData[attrs.update_field] = 'resolved';
		updatedData['acknowledgedAt'] = new Date().toISOString()
	}
	attrs.alerts.ids?.forEach((id) => {
		schema.db.alerts.update(id, updatedData);
	})
	return {
		failed_alert_ids: []
	};
}

function getAlertLogHeaders() {
	const staticHeaders = [
		{ name: 'display_id', key: 'display_id', label: 'Alert Id' },
		{ name: 'payload', key: 'uuid', label: 'Payload' },
	].map((header) => ({
		name: header.name,
		position: 1,
		selected: true,
		fixed: true,
		field_type: null,
		date_only: null,
		frozen: true,
		label: header.label,
		default: true,
		key: header.key,
	}));

	const formFields = ALERT_FORM_FIELDS.alert_form_fields.map((field, index) => {
		return {
			name: field.name,
			position: index + 2,
			selected: true,
			fixed: false,
			field_type: field.custom ? field.field_type : null,
			date_only: ['custom_date', 'default_occurrence_time'].includes(field.field_type) || null,
			frozen: false,
			label: field.label,
			default: !field.custom,
			key: field.custom ? `custom_fields.${field.name}` : field.name
		}
	});

	return [
		...staticHeaders,
		...formFields,
	];
}

export default {
	getAlerts,
	getFilterOptions,
	markAlertsAsResolved,
	createNewTicketForAlert,
	bulkUpdate,
	getAlertLogHeaders
}
