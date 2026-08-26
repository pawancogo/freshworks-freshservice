import { getPaginatedDataFromArray } from 'freshservice/mirage/helpers/paginate';
import Response from 'ember-cli-mirage/response';

export default function postIncidentReportTemplateRoutes(server) {
	server.get('/api/_/portals', (schema, request) => {
		let portals = schema.portals.all().models;
		const perPage = request.queryParams.per_page || 30;
		const page = request.queryParams.page || 1;

		if(request.queryParams.query?.length) {
			portals = portals.slice(0, 2);
		}
		const paginated = getPaginatedDataFromArray(portals, perPage, page);

		if (server.internalError) {
			return new Response(500, {}, { error: 'Internal Server Error' });
		}

		return {
			meta: {
				current: paginated.page,
				last: paginated.total_pages,
				next: paginated.has_next ? paginated.offset : paginated.page,
				prev: paginated.page <= 1 ? null : paginated.page - 1,
				total_count: paginated.total
			},
			portals: paginated.data,
		};
	});

	server.post('/api/_/portals', function (schema, request) {
		if (server.internalError) {
			return new Response(500, {}, { error: 'Internal Server Error' });
		}
		const body = JSON.parse(request.requestBody);
		const portalAttrs = body?.portal || {};
		const name = portalAttrs.name?.trim();
		if (!name) {
			return new Response(422, {}, {
				errors: [{ message: 'Name can\'t be blank' }]
			});
		}
		const existing = schema.portals.all().models.find(p => p.name === name);
		if (existing) {
			return new Response(422, {}, {
				errors: [{ message: 'Name has already been taken' }]
			});
		}
		const portal = schema.portals.create({
			name,
			portal_designer: false,
			main_portal: false
		});
		return {
			portal: {
				id: portal.id,
				name: portal.name,
				portal_designer: portal.portal_designer
			}
		};
	});

	server.delete('/api/_/portals/:portal_id', function (schema) {
		let portals = schema.portals.all().models;
		if (server.internalError) {
			return new Response(500, {}, {});
		}
		portals[0].destroy();
		return new Response(204, {}, {});
	});
}
