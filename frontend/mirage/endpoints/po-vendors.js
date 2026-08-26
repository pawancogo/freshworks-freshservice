import vendors from 'freshservice/mirage/fixtures/po-vendors';

export default function poVendorRoutes(server) {
	server.get('/api/_/vendors', (/** schema, request */) => ({ vendors }));

	server.get('/api/_/vendors/:id', (schema, request) => ({ vendor: vendors.find(({ id }) => id === +request.params.id) }));

	// D42 vendor autocomplete endpoint
	server.get('/api/_/itam/vendor/autocomplete', (schema, request) => {
		// Store the request for testing purposes
		if (server._d42AutocompleteRequests) {
			server._d42AutocompleteRequests.push(request);
		} else {
			server._d42AutocompleteRequests = [request];
		}

		return {
			results: [
				{
					id: 'D42_001',
					text: 'Cisco Systems',
					url: '/admin/core/vendor/D42_001/'
				},
				{
					id: 'D42_002',
					text: 'Amazon Web Services',
					url: '/admin/core/vendor/D42_002/'
				},
				{
					id: 'D42_003',
					text: 'Microsoft Corporation',
					url: '/admin/core/vendor/D42_003/'
				}
			],
			pagination: {
				more: false
			}
		};
	});
}
