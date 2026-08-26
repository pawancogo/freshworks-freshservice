import { getPaginatedData } from 'freshservice/mirage/helpers/paginate';
import Response from 'ember-cli-mirage/response';

export default function (server) {
	server.get('/api/_/ams/integrations/:integration_id', (schema, request) => {
		const integration = schema.integrations.find(request.params.integration_id);
		if (server.payloadConfigState) {
			integration.update({ payload_configuration_state: server.payloadConfigState });
		}
		if (server.pendingPayload) {
			integration.update({ pending_payload: server.pendingPayload });
		}
		return { integration };
	});
	server.get('/api/_/ams/integrations/autocomplete', function (schema, request) {
		const integrationName = request.queryParams.q;
		return schema.integrations.findBy({ name: integrationName });
	});

	server.delete('/api/_/ams/integrations/:integration_id', (schema, request) => {
		if (server.abortDelete) {
			const errorResponse = {
				errors: [{ accepted: true }],
			};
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
			return new Response(500, {}, {});
		}
		if(server.apiFailedWithMessage) {
			// Return an error response with a message
			return new Response(422, {}, { message: 'Failed to update integration' });
		}
		if (server.sameNameError) {
			return new Response(422, {}, { code: 'ams_name_already_taken' });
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
		if (filter) {
			filter = JSON.parse(filter);
		}
		const { data, meta } = getPaginatedData(integrationsList, per_page, page, filter);
		return {
			integrations: data,
			meta
		};
	});

	server.post('/api/_/ams/integrations', (_, request) => {
		return server.create('integration', JSON.parse(request.requestBody || '{}'));
	});

	server.get('/api/_/ams/sources');
	server.get('/api/_/ams/sources/:source_id');
	server.get('/api/_/debug-logs', (schema, request) => {
		const { model_id } = request.queryParams;
		if (server.apiFailed) {
			return new Response(500, {}, {});
		}
		let debugLogs = schema.debugLogs.all().models;
		if (model_id) {
			debugLogs = debugLogs.filter(log => log.payload.model_properties.id === model_id);
		}
		return { results: debugLogs, cursor: {} }
	});

	server.get('/api/_/alert-management/services')
}
