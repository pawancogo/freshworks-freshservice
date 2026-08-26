import Response from 'ember-cli-mirage/response';

const ERRORS = {
	unprocessableEntity_error: {
		description: 'Validation Failed',
		errors: [
			{
				field: 'external_display_id',
				message: 'Ticket can not be published to the status page',
				code: 'invalid_ticket',
			},
		],
	},
};

const PER_PAGE = 30;

export default function statusIncidentRoutes(server) {
	server.get('/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:id', (schema, request) => {
		return schema.statusIncidents.find(request.params.id);
	});

	server.put(
		'/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:incident_id',
		(schema, request) => {
			if (server.internalServerError) {
				return new Response(422, {}, ERRORS.unprocessableEntity_error);
			}
			return schema.statusIncidents
				.find(request.params.incident_id)
				.update(JSON.parse(request.requestBody));
		}
	);

	server.post('/api/_/tickets/:ticket_id/status-pages/:id/incidents', (schema, request) => {
		let payload = JSON.parse(request.requestBody);
		if (server.internalServerError) {
			return new Response(422, {}, ERRORS.unprocessableEntity_error);
		}
		return server.create('status-incident', {
			...payload,
		});
	});

	server.get('/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:id/updates', function(schema, request) {
		const perPage = parseInt(request.queryParams.perPage) || PER_PAGE,
			page = parseInt(request.queryParams.page) || 1,
			incidentId = request.params.id,
			allUpdates = schema.statusUpdates.where({ incidentId }),
			allUpdatesCount = allUpdates.length,
			lastPage = Math.ceil(allUpdatesCount / perPage);

		let pageUpdates = allUpdates.slice((page - 1) * perPage, page * perPage);
		let serializedPageUpdates = this.serialize(pageUpdates)?.status_updates;

		return {
			incident_updates: serializedPageUpdates,
			meta: {
				current: page,
				prev: page > 1 ? page - 1 : null,
				next: page < lastPage ? page + 1 : null,
				last: lastPage,
				total_count: allUpdatesCount
			}
		};
	});
	
	server.put('/api/_/tickets/:ticket_id/status-pages/:id/incidents/:incident_id/updates/:id', (schema, request) => {
		if (server.internalServerError) {
			return new Response(422, {}, ERRORS.unprocessableEntity_error);
		}
		return schema.statusUpdates.find(request.params.id);
	});

	server.delete('/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:incident_id/updates/:id', function(schema, request) {
		if (server.updateDeleteError) {
			return new Response(500, {}, {});
		}
		const update = schema.statusUpdates.find(request.params.id);
		update.destroy();
		return new Response(204);
	});
	
	server.post('/api/_/tickets/:ticket_id/status-pages/:page_id/incidents/:incident_id/updates', function(schema, request) {
		if (server.internalServerError) {
			return new Response(422, {}, ERRORS.unprocessableEntity_error);
		}
		return schema.statusUpdates.create(JSON.parse(request.requestBody));
	});
}
