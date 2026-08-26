import Response from 'ember-cli-mirage/response';
import { getPaginatedDataFromArray } from '../helpers/paginate';

const PER_PAGE = 25;
const PAGE = 1;

const ERRORS = {
	duplicate_error: {
		description: 'Validation Failed',
		errors: [
			{
				field: 'name',
				message: 'It should be a unique value',
				code: 'duplicate_value',
			},
		],
	},
};

export default function postIncidentReportTemplateRoutes(server) {
	server.get('/api/_/ws/:id/post-incident-reports/templates', (schema) => {
		let allTemplates = schema.postIncidentReportTemplates.all().models;
		let paginated = getPaginatedDataFromArray(allTemplates, PER_PAGE, PAGE);

		return {
			meta: {
				total_count: paginated.total,
				page: paginated.page,
				offset: paginated.offset,
				next: paginated.has_next,
			},
			post_incident_report_templates: paginated.data,
		};
	});

	server.put(
		'/api/_/ws/:id/post-incident-reports/templates/mark-as-primary',
		(schema, request) => {
			if (server.markAsPrimaryError) {
				return new Response(500, {}, { error: 'Internal Server Error' });
			}
			let { id } = JSON.parse(request.requestBody);
			return schema.postIncidentReportTemplates.find(id).update({ primary: 1 });
		}
	);

	server.put(
		'/api/_/ws/:id/post-incident-reports/templates/:template_id',
		(schema, request) => {
			if (server.toggleTemplateError) {
				return new Response(500, {}, { error: 'Internal Server Error' });
			} else if (server.duplicateError) {
				return new Response(409, {}, ERRORS.duplicate_error);
			}
			let { template_id } = request.params;
			let attrs = JSON.parse(request.requestBody);
			return schema.postIncidentReportTemplates.find(template_id).update(attrs);
		}
	);

	server.post(
		'/api/_/ws/:id/post-incident-reports/templates/:template_id/export',
		() => {
			if (server.exportTemplateError) {
				return new Response(500, {}, { error: 'Internal Server Error' });
			}
			return new Response(202, {}, { success: true });
		}
	);

	server.delete(
		'/api/_/ws/:id/post-incident-reports/templates/:template_id',
		(schema, request) => {
			let { template_id } = request.params;
			let pirTemplate = schema.postIncidentReportTemplates.find(template_id);

			if (server.deleteTemplateError) {
				return new Response(500, {}, { error: 'Internal Server Error' });
			}
			if (pirTemplate) {
				pirTemplate.destroy();
				return new Response(204);
			}
		}
	);

	server.post(
		'/api/_/ws/:id/post-incident-reports/templates',
		(schema, request) => {
			if (server.internalError) {
				return new Response(500, {}, {});
			} else if (server.duplicateError) {
				return new Response(409, {}, ERRORS.duplicate_error);
			}
			let attrs = JSON.parse(request.requestBody);
			return schema.postIncidentReportTemplates.create(attrs);
		}
	);

	server.get(
		'/api/_/ws/:id/post-incident-reports/templates/:template_id',
		(schema, request) => {
			let { template_id } = request.params;
			return schema.postIncidentReportTemplates.find(template_id);
		}
	);

	server.get('/api/_/ws/:id/post-incident-reports/templates/fetch-transformed-content', () => {
		return {
			content_html: '<div>Sample</div>'
		}
	});
}
