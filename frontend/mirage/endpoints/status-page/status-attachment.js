import Response from 'ember-cli-mirage/response';

export default function statusAttachmentRoutes(server) {
	server.post('/api/_/status/pages/:id/attachments', (schema, request) => {
		if (server.networkError) {
			return new Response(
				500,
				{},
				{
					description: 'Error',
					errors: [{ message: 'error', code: 'error', status: '500' }],
				}
			);
		}
		let payload = JSON.parse(request.requestBody);
		return server.create('status-attachment', {
			...payload,
		});
	});
}
