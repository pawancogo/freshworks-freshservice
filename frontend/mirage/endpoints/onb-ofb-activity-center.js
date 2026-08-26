import Response from 'ember-cli-mirage/response';
import formFields from 'freshservice/mirage/fixtures/onb-ofb-request-filter-fields';
import OnboardingOffboardingRequests from 'freshservice/mirage/fixtures/onboarding-offboarding-requests';
import { onbRequestTableHeaders, ofbRequestTableHeaders } from 'freshservice/mirage/fixtures/onb-ofb-request-table-headers';

export default function onbOfbActivityCenterRoutes(server) {
	// onboarding
	server.get('/api/_/onboarding_requests/headers', () => {
		return { headers: onbRequestTableHeaders };
	});
	server.get('/api/_/onboarding_request_filters', (schema) => {
		return { onboarding_request_filters: schema.db.onboardingRequestFilters };
	});
	server.get('/api/_/onboarding_request_filters/:id', (schema, request) => {
		return { onboarding_request_filter: schema.db.onboardingRequestFilters.find(request.params.id) };
	});
	server.get('/api/_/onboarding_request_form_fields', () => {
		return { onboarding_request_fields: formFields }
	});

	server.get('/api/_/onboarding_requests', (schema) => {
		if (server.initiatorEmpty) {
			let request = { ...OnboardingOffboardingRequests[0], initiator: {} }
			return { 
				onboarding_requests: [request]
			};
		}
		return { onboarding_requests: schema.db.onboardingRequests };
	});
	
	server.post('/api/_/onboarding_requests/:id/send_reminder', (schema, request) => {
		if(JSON.parse(request.requestBody)['actor'] === -1) {
			return new Response(500, {}, {});
		}
		return { message: "Reminder was sent via email successfully" };
	});

	// offboarding
	server.get('/api/_/offboarding_requests/headers', () => {
		return { headers: ofbRequestTableHeaders };
	});
	server.get('/api/_/offboarding_request_filters', (schema) => {
		return { offboarding_request_filters: schema.db.offboardingRequestFilters };
	});
	server.get('/api/_/offboarding_request_filters/:id', (schema, request) => {
		return { offboarding_request_filter: schema.db.offboardingRequestFilters.find(request.params.id) };
	});
	server.get('/api/_/offboarding_request_form_fields', () => {
		return { offboarding_request_fields: formFields }
	});
	server.get('/api/_/offboarding_requests', (schema) => {
		if (server.initiatorEmpty) {
			let request = { ...OnboardingOffboardingRequests[0], initiator: {} }
			return { 
				offboarding_requests: [request]
			};
		}
		return { offboarding_requests: schema.db.offboardingRequests };
	});
	server.post('/api/_/offboarding_requests/:id/send_reminder', (schema, request) => {
		if(JSON.parse(request.requestBody)['actor'] === -1) {
			return new Response(500);
		}
		return { message: "Reminder was sent via email successfully" };
	});

	const bulkStatusChangeHandler = () => {
		if(server.isError) {
			return new Response(500);
		} else if (server.isAccessDenied) {
			return new Response(403, {}, { code: 123, message: 'Access Denied' });
		} else if (server.isUnprocessable) {
			return new Response(422, {}, { code: 123, message: 'Invalid status change' });
		} else if(server.isPartialSuccess) {
			let errorPayload = {
				'success': 'partial',
				'total_count': 3,
				'success_count': 0,
				'failed_count': 3,
				'errors': [
					{
						'ids': [26, 27, 28],
						'code': 'invalid_status',
						'message': 'The following requests could not be closed because they are in Awaiting Information status'
					}
				]
			}
			return new Response(207, {}, errorPayload);
		}
		return new Response(207, {}, { success: true });
	}

	server.post('/api/_/onboarding_requests/close_multiple', bulkStatusChangeHandler);
	server.post('/api/_/onboarding_requests/cancel_multiple', bulkStatusChangeHandler);
	server.post('/api/_/offboarding_requests/close_multiple', bulkStatusChangeHandler);
	server.post('/api/_/offboarding_requests/cancel_multiple', bulkStatusChangeHandler);

	const inlineStatusChangeHandler = () => {
		if (server.isError) {
			return new Response(500);
		}
		return new Response(200, {}, {
			'onboarding_requests': {
				'id': 1,
				'display_id': 26,
				'status': 2,
				'status_name': 'Cancelled',
				'subject': 'Hari\'s Onboarding Request',
				'created_at': '2024-05-22T08:24:27-04:00',
				'stakeholders_info': [],
				'requester_id': 6,
			}
		});

	}
	server.put('/api/_/onboarding_requests/:id/cancel', inlineStatusChangeHandler);
	server.put('/api/_/onboarding_requests/:id/close', inlineStatusChangeHandler);
	server.put('/api/_/offboarding_requests/:id/cancel', inlineStatusChangeHandler);
	server.put('/api/_/offboarding_requests/:id/close', inlineStatusChangeHandler);

}
