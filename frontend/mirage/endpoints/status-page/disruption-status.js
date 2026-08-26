export default function disruptionStatusRoutes(server) {
	server.get(
		'/api/_/status/pages/:id/disruption-statuses',
		function (schema, request) {
			if (server.networkError) {
				return new Response(500, {}, {});
			}
			if (server.returnEmptyResponse) {
				return { statuses: [] };
			}
			let statuses = schema['statusPage/disruptionStatuses'].all();

			// Get the 'type' query parameter from the request
			let type = request.queryParams.type;

			// Apply filtering if 'type' is provided
			if (type) {
				statuses = statuses.models.filter((status) => status.type === type);
			}

			return statuses;
		}
	);

	server.post(
		'/api/_/status/pages/:id/disruption-statuses',
		function (schema, request) {
			let payload = JSON.parse(request.requestBody);

			// Fetch existing records from Mirage DB
			let existingRecords = schema['statusPage/disruptionStatuses'].all();
			let existingMap = new Map(
				existingRecords.models.map((record) => [record.id, record])
			);

			let processedIds = new Set();

			payload.forEach((item) => {
				if (item.id) {
					if (existingMap.has(item.id)) {
						// Update existing record
						existingMap.get(item.id).update(item);
						processedIds.add(item.id);
					}
				} else {
					// Create new record if ID is null
					schema['statusPage/disruptionStatuses'].create(item);
				}
			});

			// Remove records that are in DB but not in payload
			existingRecords.models.forEach((record) => {
				if (!processedIds.has(record.id)) {
					record.destroy();
				}
			});

			return schema['statusPage/disruptionStatuses'].all();
		}
	);
}
