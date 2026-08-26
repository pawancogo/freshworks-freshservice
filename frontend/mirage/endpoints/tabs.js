const ERRORS = {
	server_error: {
		errors: 'Internal Server Error',
	},
};

export default function integrationsRoutes(server) {
	server.loadFixtures('tabs');

	server.get('/api/_/tickets/:id/tabs', (schema) => {
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.server_error);
		}
		let tabs = schema.db.tabs.find(1).tabs;
		return tabs;
	});
}
