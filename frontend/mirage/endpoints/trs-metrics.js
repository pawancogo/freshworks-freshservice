export default function trsMetricsRoutes(server) {
	// TRS (Ticket Reply Suggester) metrics endpoint
	server.post('/api/_/metrics/response_suggester/click', () => {
		return new Response(204, {}, {});
	});
}
