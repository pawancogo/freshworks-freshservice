import Response from 'ember-cli-mirage/response';
import { isPresent } from '@ember/utils';

import AMS from 'freshservice/mirage/helpers/alerts';
import ALERT_ACTIVITIES from 'freshservice/mirage/fixtures/alert_activities';
import ALERT_LOGS from 'freshservice/mirage/fixtures/alert_logs';

export default function (server) {
	server.put('/api/_/ams/alerts/:alert_id');
	server.get('/api/_/ams/alerts/:alert_id/notes', () => {
		return { alert_notes: [], meta: {} };
	});
	server.get('/api/_/ams/alerts', AMS.getAlerts);
	server.get('/api/_/ams/search/filter/alerts', AMS.getAlerts);
	server.get('/api/_/ams/alerts/:alert_id', AMS.getAlerts);
	//Can move to common file
	server.get('/api/_/ams/search/suggest/resource', AMS.getFilterOptions);
	server.get('/api/_/ams/search/suggest/tags', AMS.getFilterOptions);
	server.post('/api/_/alerts/ticket', AMS.createNewTicketForAlert);
	server.put('/api/_/ams/alerts/bulk_update', (schema, request) => {
		if (server.apiError) {
			return new Response(500, {}, {});
		}
		if (server.partialError) {
			const attrs = JSON.parse(request.requestBody);
			return new Response(200, {}, {
				failed_alert_ids: attrs.alerts.ids.length === 1 ? attrs.alerts.ids : [attrs.alerts.ids[0]]
			});
		}
		return AMS.bulkUpdate(schema, request)
	});
	server.get('/api/_/ams/alerts/:id/activities', () => {
		return ALERT_ACTIVITIES[0];
	});
	server.get('/api/_/ams/alerts/:id/logs', () => {
		return ALERT_LOGS;
	});
	server.put('/api/_/ams/alerts/:id/detach', () => {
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
	server.post('/api/_/alert-management/tickets', function (schema, request) {
		if (server.apiError) {
			return new Response(500, {}, {});
		}
		const ticket = schema.create('ticket', 'createTicket', request.requestBody);
		return {
			alert_ticket: ticket
		};
	})
}
