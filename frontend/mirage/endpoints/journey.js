export default function journeyRoutes(server) {

	server.get('/api/_/journeys/requests/config/:id/form', function (schema, request) {
		const journeyId = request.params.id;
		const journey = schema.journeys.find(journeyId);

		return {
			response_data: {
				...journey.attrs,
			}
		};
	});

}