import templates from 'freshservice/mirage/constants/pir-templates';
import Response from 'ember-cli-mirage/response';
import { FREDDY_STATES } from 'freshservice/constants/post-incident-report';
import {
	MOCK_APPROVALS_MANDATE_TRUE,
	MOCK_APPROVALS_MANDATE_FALSE,
} from 'freshservice/mirage/constants/post-incident-reports';
import approvalChains from 'freshservice/mirage/fixtures/post_incident_report_approval_chains';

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

export default function PostIncidentRoutes(server) {
	// Mock get api - post-incident-report
	server.get(
		'/api/_/tickets/:ticket_id/post-incident-reports/:id',
		(schema, request) => {
			const reportId = request.params?.id;
			return schema.postIncidentReports.find(reportId);
		}
	);

	server.delete('/api/_/tickets/:ticket_id/post-incident-reports/:id', (schema, request) => {
		let reportId = request.params.id;
	
		let postIncidentReport = schema.postIncidentReports.find(reportId);
	
		if (postIncidentReport) {
			postIncidentReport.destroy();
			return new Response(204);
		} else {
			return new Response(404, {}, { error: 'Post-incident report not found' });
		}
	});

	server.post('/api/_/tickets/:ticket_id/post-incident-reports/:id/export', {'success':true}, 202);

	server.get(
		'/api/_/post-incident-reports',
		(schema, request) => {
			const currentPage = +request.queryParams.page;
			const perPage = +request.queryParams.per_page;
			const start = (currentPage-1) * 30;
			const end = start + perPage;
			const allItems = schema.postIncidentReports.all();
			const totalPages = Math.ceil(allItems.length / perPage);

			const items = schema.db.postIncidentReports.slice(start, end);

			return {
				post_incident_reports: items,
				meta: {
					total_count: allItems.length,
					current: currentPage,
					next: currentPage < totalPages ? currentPage + 1 : null,
					prev: currentPage > 0 ? currentPage - 1 : null,
					last: totalPages
				}
			};
		}
	);

	server.get('/api/_/post-incident-reports/headers', (schema) => {
		return {
			headers: schema.db.postIncidentReportTableHeaders
		}
	})

	server.post('/api/_/post-incident-reports/headers', (schema, request) => {
		let attrs = JSON.parse(request.requestBody);
		const selectedColumnNames = Object.keys(attrs.columns);

		schema.postIncidentReportTableHeaders.all().models.forEach((header) => {
			let headerSelected = {
				selected: false,
			};
			if (selectedColumnNames.includes(header.name)) {
				headerSelected.selected = true;
			}
			header.update(headerSelected);
		});

		return {
			headers: schema.postIncidentReportTableHeaders.all().models,
		};
	});

	server.post(
		'/api/_/tickets/:ticket_id/post-incident-reports',
		(schema, request) => {
			if (server.internalError) {
				return new Response(500, {}, {});
			}
			const payload = JSON.parse(request.requestBody);
			return schema.postIncidentReports.create(payload);
		}
	);

	server.post(
		'/api/_/tickets/:ticket_id/post-incident-reports/:id/export',
		{ success: true },
		202
	);

	server.get('api/_/tickets/:ticket_id/post-incident-reports/templates', () => {
		return {
			templates,
		};
	});

	server.post(
		'/api/_/tickets/:ticket_id/post-incident-reports/generate-summary',
		{ success: true },
		202
	);

	server.get('/api/_/tickets/:ticket_id/post-incident-reports/freddy-report-state', () => {
		return {
			post_incident_report: {
				report_state: FREDDY_STATES.COMPLETED
			}
		}
	});

	server.put(
		'/api/_/tickets/:ticket_id/post-incident-reports/:id',
		(schema, request) => {
			if (server.duplicateError) {
				return new Response(409, {}, ERRORS.duplicate_error);
			}
			let { id } = request.params;
			let attrs = JSON.parse(request.requestBody);
			return schema.postIncidentReports.find(id).update(attrs);
		}
	);

	server.get('/api/_/post-incident-reports/config', () => {
		return MOCK_APPROVALS_MANDATE_FALSE;
	});

	server.put('/api/_/post-incident-reports/config', () => {
		return MOCK_APPROVALS_MANDATE_TRUE;
	});

	// Approval Chains list of a PIR
	server.get(
		'/api/_/tickets/:id/post-incident-reports/:pir-id/approval-chains',
		() => {
			return { approval_chains: approvalChains };
		}
	);

	// Cancel approval chain of PIR
	server.put(
		'/api/_/tickets/:id/post-incident-reports/:pir-id/approval-chains/:id/cancel',
		() => {
			return { approval_chain: approvalChains[1] };
		}
	);

	// user search
	server.get('/api/_/tickets/1/post-incident-reports/reviewers', () => {
		return {
			reviewers: [
				{
					id: 1,
					value: 'Aaron',
					details: 'Aaron <aaron@yopmail.com>',
				},
				{
					id: 2,
					value: 'FS',
					details: 'FS <fs@freshworks.com>',
				},
			],
		};
	});

	// Approval Group - Create
	server.post(
		'/api/_/tickets/:id/post-incident-reports/:pir-id/approval-groups',
		() => {
			let approvalChain = approvalChains[0];
			approvalChain.id++;
			return { approval_chain: approvalChains[0] };
		}
	);

	// Approval Group - update
	server.put(
		'/api/_/tickets/:id/post-incident-reports/:pir-id/approval-groups/:id',
		() => {
			return { approval_chain: approvalChains[0] };
		}
	);

	// Update approval of PIR
	server.put(
		'/api/_/tickets/:id/post-incident-reports/:pir-id/approvals/:id',
		() => {
			const approvalChain = approvalChains[0];
			approvalChain.approval_status = 1;
			return { approval_chain: approvalChain };
		}
	);

	// Cancel approval of PIR
	server.put(
		'/api/_/tickets/:id/post-incident-reports/:pir-id/approvals/:id/cancel',
		() => {
			const approval = approvalChains[0].approval_groups[0].approvals[0];
			approval.status = { id: 3, name: 'cancelled' };
			return { approvals: [approval] };
		}
	);

}
