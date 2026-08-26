import Response from 'ember-cli-mirage/response';
import statusEmbedRoutes from './status-page/embed';
import disruptionStatusRoutes from './status-page/disruption-status';
import limitRoutes from './status-page/limit';
// import statusMaintenanceRoutes from './status-page/maintenance';
import serviceComponentRoutes from './status-page/service-component';
import statusAttachmentRoutes from './status-page/status-attachment';
import { getPaginatedDataFromArray } from '../helpers/paginate';

const ERRORS = {
	domainTakenError: {
		description: 'Validation Failed',
		errors: [
			{ message: 'has already been taken', code: 'taken', field: 'domain' },
		],
	},
	inValidIPRange: {
		description: 'Invalid ip range',
		errors: [
			{ message: 'Invalid ip range', code: 'invalid_ip_range', field: 'settings.ip_ranges.0' },
		],
	},
	server_error: {
		errors: 'Internal Server Error',
	},
};

const PER_PAGE = 30;

export default function statusPageRoutes(server) {
	// Mock api for post status_pages
	server.post('/api/_/ws/:id/status-pages', (schema, request) => {
		let body = JSON.parse(request.requestBody);
		if (server.domainAlreadyTakenError) {
			return new Response(422, {}, ERRORS.domainTakenError);
		}
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.server_error);
		}
		//creating status page
		return schema.statusPages.create(body);
	});

	// Mock get api - status pages
	server.get('/api/_/ws/:id/status-pages', (schema) => {
		if (server.returnEmptyResponse) {
			return {
				status_pages: [],
			};
		}
		server.createList('status-page', 3);
		return {
			status_pages: schema.db.statusPages,
			meta: { count: 3 },
		};
	});

	server.get('/api/_/status/pages/:id', function (schema, request) {
		const statusPage = schema.statusPages.find(request.params.id);
		return statusPage;
	});

	server.put('/api/_/status/pages/:id', (schema, request) => {
		if(server.updateError) {
			return new Response(500, {}, {});
		}
		if(server.inValidIPRange) {
			return new Response(422, {}, ERRORS.inValidIPRange);
		}
		const requestBody = JSON.parse(request.requestBody);

		//TODO:ITOM:SP handle child models before update
		if(requestBody?.favicon) {
			if(requestBody.favicon.id === null)
				delete requestBody.favicon;
			else
				requestBody.favicon = schema.statusAttachments.find(requestBody.favicon.id);
		}
		if(requestBody?.logo) {
			if(requestBody.logo.id === null)
				delete requestBody.logo;
			else
				requestBody.logo = schema.statusAttachments.find(requestBody.logo.id);
		}
		return schema.statusPages
			.find(request.params.id)
			.update(requestBody);
	});

	server.post('/api/_/status/pages/:id/attachments', (schema, request) => {
		let attachmentData = JSON.parse(request.requestBody);
		return server.create('status-attachment', {
			...attachmentData,
		});
	});

	server.get('/api/_/status-pages/services', function(schema, request) {
		const page = +request.queryParams.page || 1;

		let results = this.serialize(schema.services.all());
		let filteredServices = results.services;

		if (request.queryParams.query_hash) {
			try {
				const queryHash = JSON.parse(request.queryParams.query_hash);
				queryHash.forEach(condition => {
					if (condition.condition === 'workspace_id') {
						if (condition.operator === 'is_in' && Array.isArray(condition.value)) {
							filteredServices = filteredServices.filter(service => 
								condition.value.includes(service.workspace_id)
							);
						}
					}
				});
			} catch (error) {
				console.error('Error parsing query_hash:', error);
			}
		}

		const rows = getPaginatedDataFromArray(filteredServices, PER_PAGE, page);

		return {
			meta: {
				total_items: rows.total,
				total_pages: Math.floor(rows.total_pages),
				current_page: page
			},
			services: rows.data
		}
	});

	// mocked end points
	// statusMaintenanceRoutes(server);
	serviceComponentRoutes(server);
	statusAttachmentRoutes(server);
	statusEmbedRoutes(server);
	disruptionStatusRoutes(server);
	limitRoutes(server);
}
