import { isPresent } from '@ember/utils';
import Response from "ember-cli-mirage/response";
import faker from "faker";
import AMS from "../helpers/alerts";
import ALERT_ACTIVITIES from "freshservice/mirage/fixtures/alert_activities";
import AUTOMATED_GROUPING from "freshservice/mirage/fixtures/alert_intelligence";
import AUTOMATION_SETTINGS from "freshservice/mirage/fixtures/alert_automation_settings";
import ALERT_LOGS from "freshservice/mirage/fixtures/alert_logs";
import ALERT_FORM_FIELDS from "freshservice/mirage/fixtures/alert-form-fields";
import { getPaginatedData } from 'freshservice/mirage/helpers/paginate';

export default function amsRoutes(server) {
	server.put("/api/_/ams/alerts/:alert_id");
	server.get("/api/_/ams/alerts/:alert_id/notes", () => {
		//Created as dummy.Please change when writing alert notes test cases
		return { alert_notes: [], meta: {} };
	})
	server.get('/api/_/ams/alerts', AMS.getAlerts);
	server.get('/api/_/alert-management/tickets/:id/alerts', function(schema, request) {
		const alertRequest = {
			queryParams: {
				...request.queryParams,
				filter: JSON.stringify([{ condition: 'incident_id', operator: 'is', value: request.params.id }])
			}
		};
		return AMS.getAlerts.call(this, schema, alertRequest);
	});
	server.get('/api/_/ams/search/filter/alerts', AMS.getAlerts);
	server.get('/api/_/ams/alerts/:alert_id', AMS.getAlerts);

	server.delete('/api/_/ams/alerts', function (schema, request) {
		if (server.apiFalure) {
			return new Response(500, {}, {});
		}
		const { ids: alert_ids } = request.queryParams;
		JSON.parse(alert_ids).forEach((alert_id) => {
			let alert = schema.alerts.find(alert_id);
			alert.destroy();
		});
		return new Response(204, {}, {});
	})
	server.delete('/api/_/ams/alerts/:alert_id', function (schema, request) {
		if (server.apiFalure) {
			return new Response(500, {}, {});
		}
		let { alert_id } = request.params;
		let alert = schema.alerts.find(alert_id);
		alert.destroy();
		return new Response(204, {}, {});
	});
	server.get('/api/_/ams/alert-automation-settings', () => {
		return AUTOMATION_SETTINGS[0];
	});
	server.get('/api/_/ams/alert-intelligence', () => {
		return AUTOMATED_GROUPING[0];
	});
	server.get('/api/_/ams/search/suggest/resource', AMS.getFilterOptions);
	server.get('/api/_/ams/search/suggest/tags', AMS.getFilterOptions);
	server.post('/api/_/alerts/ticket', AMS.createNewTicketForAlert);
	server.put('/api/_/ams/alerts/bulk_update', AMS.bulkUpdate);
	server.get('/api/_/ams/alerts/:id/activities', (/** schema, request */) => {
		return ALERT_ACTIVITIES[0];
	});
	server.get('/api/_/ams/alerts/:id/logs', (/** schema, request */) => {
		return ALERT_LOGS;
	});
	server.get('/api/_/ams/integrations/:integration_id');
	server.delete('/api/_/ams/integrations/:integration_id', (schema, request) => {
		if (server.abortDelete) {
			const errorResponse = {
				errors: [{ accepted: true }],
			};

			// Return the error response with a status code of 500
			return new Response(500, {}, errorResponse);
		} else if (server.abortDeleteWithoutError) {
			throw Error({});
		}
		const integration = schema.integrations.findBy({ id: request.params.integration_id });
		integration.destroy();
		return new Response(204, {}, {});
	});
	server.put('/api/_/ams/integrations/:integration_id', function (schema, request) {
		if (server.apiFailed) {
			// Return an error response
			return new Response(500, {}, {});
		}
		let { integration_id } = request.params;
		let requestBody = {};
		if (request.requestBody) {
			requestBody = JSON.parse(request.requestBody);
		}
		const integration = schema.integrations.findBy({ id: integration_id });
		integration.update(requestBody);

		return integration;
	});
	server.get('/api/_/ams/integrations', function (schema, request) {

		let { per_page = 30, page = 1, filter } = request.queryParams;
		const integrationsList = schema.integrations.all().models;
		// Check if the filter query parameter exists
		if (filter) {
			// Parse the filter query parameter as JSON
			filter = JSON.parse(filter);
		}
		//TODO:ITOM Add filter support if needed
		const { data, meta } = getPaginatedData(integrationsList, per_page, page, filter);
		return {
			integrations: data,
			meta
		};
	});
	server.get('/api/_/ams/sources');
	server.get('/api/_/ams/sources/:source_id');
	server.get('/api/_/ams/alert_rules');
	server.get('/api/_/ams/alert_rules/:alert_rule_id');
	server.put('/api/_/ams/alerts/:id/detach', (/*schema, request */) => {
		if (server.detachAlertFailed) {
			return new Response(500, {}, {});
		}
		return {};
	});
	server.put('/api/_/ams/alerts/:id/unarchive', (schema, request) => {
		let { id } = request.params;
		let alert = schema.alerts.find(id);
		alert.update({ archived: false });
		return;
	});
	server.get('api/_/ams/alert-filters', function (schema) {
		const alertFilters = schema.alertFilters.all().models;

		return { alert_filters: alertFilters, meta: { editable_filter_ids: [] } };
	});
	server.post('api/_/ams/alert-filters', function (schema, request) {
		var requestBody = JSON.parse(request.requestBody || '{}');
		return server.create('alert-filter', 'isCustomView', requestBody);
	});
	server.get('api/_/ams/alert-filters/:id');
	server.get('/api/_/alert-management/services');
	server.get('/api/_/ams/alert-filters/headers', function (schema) {
		return schema.alertTableHeaders.all();
	});
	server.post('/api/_/ams/alert-filters/headers', function (schema, request) {
		let { columns, frozen_columns = [] } = JSON.parse(request.requestBody || '{}');
		const alertTableHeaders = schema.alertTableHeaders.all();

		alertTableHeaders.models.forEach((header) => {
			const headerName = header.name;
			if (columns[headerName]) {
				header.position = columns[headerName];
			}
			const isFixedOrFrozenColumn = frozen_columns.includes(headerName);
			header.selected = isPresent(columns[headerName]);
			header.frozen = isFixedOrFrozenColumn;
			header.fixed = isFixedOrFrozenColumn;

			if (header.nested) {
				header.nested = header.nested.map((nestedHeader) => {
					return {
						...nestedHeader,
						selected: isPresent(columns[nestedHeader.name]),
						frozen: frozen_columns.includes(nestedHeader.name),
					};
				});
			}
		});

		return alertTableHeaders;
	});

	server.put('/api/_/ams/alerts/:id/suppress', (schema, request) => {
		if(server.apiFailed) {
			return new Response(500, {}, {});
		}
		const alertId = request.params.id;
		let alert = schema.alerts.find(alertId);
		alert.update({ suppressed: true });
		return alert;
	});

	server.put('/api/_/ams/alerts/:id/unsuppress', (schema, request) => {
		const alertId = request.params.id;
		let alert = schema.alerts.find(alertId);
		alert.update({ suppressed: false });
		return alert;
	});

	server.get('/api/_/ams/alerts/:id/services', (schema, request) => {
		const alertId = request.params.id;
		const alert = schema.alerts.find(alertId);
		return schema.services.all().filter((service) => alert.assets.some((asset) => asset.id === +service.id));
	});

	server.get('/api/_/ams/alert-logs/headers', () => {
		return { headers: AMS.getAlertLogHeaders() };
	});

	server.put('/api/_/ams/alert-logs/headers', (schema, request) => {
		if (server.apiFailed) {
			return new Response(500, {}, {});
		}
		const { columns, frozen_columns = [] } = JSON.parse(request.requestBody || '{}');
		const alertLogTableHeaders = AMS.getAlertLogHeaders();

		const headers = alertLogTableHeaders.map((header) => {
			const isFrozenColumn = frozen_columns.includes(header.name);

			return {
				...header,
				frozen: isFrozenColumn,
				selected: isPresent(columns[header.name]),
				position: columns[header.name] || null,
			};
		});
		return { headers };
	});

	server.get('/api/_/ams/alerts/:id/logs/:log_id/payload', (schema, request) => {
			return {
				payload: {
					id: request.params.log_id,
					message: faker.lorem.sentence(),
					timestamp: faker.date.recent().toISOString()
				}
			}
		});

	server.get('/api/_/ams/ws/:id/alert-form-fields', () => {
		return ALERT_FORM_FIELDS;
	});

	server.get('/api/_/ams/service-health-statuses');
}
