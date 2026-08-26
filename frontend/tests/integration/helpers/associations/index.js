import Response from 'ember-cli-mirage/response';

const ERRORS = [
	{
		message: 'Internal server error',
		code: 'invalid_value',
	},
];

function associateChangesEndpoint() {
	this.server.put('/api/_/tickets/:id/changes/associate', (schema, request) => {
		let { item_ids } = JSON.parse(request.requestBody);

		if (this.server.invalidValueError) {
			return new Response(
				400,
				{},
				{
					errors: ERRORS,
				}
			);
		} else if (this.server.serverError) {
			return new Response(500);
		}
		return {
			changes: item_ids.map((id) => {
				return schema.changes.find(id);
			}),
		};
	});
}

export { associateChangesEndpoint, ERRORS };
