export default function limitRoutes(server) {
	server.get(
		'/api/_/status/pages/:id/disruption-statuses/quotas',
		function (schema) {
			if (server.networkError) {
				return new Response(500, {}, {});
			}

			if (server.returnEmptyResponse) {
				return { data: [] };
			}
			
			return schema['statusPage/limits'].all();
		}
	);
}
