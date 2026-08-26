import Response from 'ember-cli-mirage/response';

const badgeSchemaName = 'statusPage/badges';
const widgetSchemaName = 'statusPage/widgets';

const ERRORS = {
	nameTaken: {
		description: 'Validation Failed',
		errors: [
			{
				field: 'name',
				message: 'has already been taken',
				code: 'taken',
			},
		],
	},
	limitExceed: {
		description: 'Limit Failed',
		errors: [
			{
				field: 'base',
				message: 'Embed limit exceeded',
				code: 'embed_limit_exceeded',
			},
		],
	},
};

export default function statusEmbedRoutes(server) {
	server.get('/api/_/status/pages/:id/badges', function(schema) {
		if (server.networkError) {
			return new Response(500, {}, {});
		}
		if (server.returnEmptyResponse) {
			return {
				badges: [],
			};
		}
		return schema[badgeSchemaName].all();
	});

	server.get('/api/_/status/pages/:id/badges/:badge_id', function(schema, request) {
		if (server.networkError) {
			return new Response(500, {}, {});
		}
		return schema[badgeSchemaName].find(request.params.badge_id);
	});

	server.post('/api/_/status/pages/:id/badges', (schema, request) => {
		let payload = JSON.parse(request.requestBody);
		if (server.nameTakenError) {
			return new Response(422, {}, ERRORS.nameTaken);
		}
		if (server.limitExceedError) {
			return new Response(422, {}, ERRORS.limitExceed);
		}
		if(server.internalServerError) {
			return new Response(500, {}, {});
		}
		return server.create('status-page/badge', {
			...payload
		});
	});

	server.put('/api/_/status/pages/:id/badges/:badge_id', (schema, request) => {
			return schema[badgeSchemaName]
				.find(request.params.badge_id)
				.update(JSON.parse(request.requestBody));
		}
	);

	server.delete(
		'/api/_/status/pages/:id/badges/:badge_id',
		(schema, request) => {
			if (server.networkError) {
				return new Response(500, {}, {});
			}
			const badge = schema['statusPage/badges'].find(request.params.badge_id)
			badge.destroy();
			return new Response(204, {}, {});
		}
	);


	server.get('/api/_/status/pages/:id/widgets', function(schema) {
		if (server.networkError) {
			return new Response(500, {}, {});
		}
		if (server.returnEmptyResponse) {
			return {
				widgets: [],
			};
		}
		return schema[widgetSchemaName].all();
	});

	server.get('/api/_/status/pages/:id/widgets/:widget_id', function(schema, request) {
		if (server.networkError) {
			return new Response(500, {}, {});
		}
		return schema[widgetSchemaName].find(request.params.widget_id);
	});

	server.post('/api/_/status/pages/:id/widgets', (schema, request) => {
		if (server.nameTakenError) {
			return new Response(422, {}, ERRORS.nameTaken);
		}
		if (server.limitExceedError) {
			return new Response(422, {}, ERRORS.limitExceed);
		}
		if(server.internalServerError) {
			return new Response(500, {}, {});
		}

		const payload = JSON.parse(request.requestBody);
		return server.create('status-page/widget', payload);
	});

	server.put('/api/_/status/pages/:id/widgets/:widget_id', (schema, request) => {
			return schema[widgetSchemaName]
				.find(request.params.widget_id)
				.update(JSON.parse(request.requestBody));
		}
	);

	server.delete(
		'/api/_/status/pages/:id/widgets/:widget_id',
		(schema, request) => {
			if (server.networkError) {
				return new Response(500, {}, {});
			}
			const widget = schema['statusPage/widgets'].find(request.params.widget_id)
			widget.destroy();
			return new Response(204, {}, {});
		}
	);
}
