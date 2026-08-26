import Response from 'ember-cli-mirage/response';

const ERRORS = {
	internalServerError: {
		message: 'Something went wrong',
		errors: [{ detail: { code: 'Internal server error' }, status: '500' }],
	},
};

export default function escalationPolicyRoutes(server) {
	server.get(
		'/api/_/oncall/schedules/:id/escalation-policies',
		(schema, request) => {
			if (request.params.id === '2') {
				return [];
			}
			return {
				escalation_policies: schema.db.escalationPolicies,
				meta: {
					total_items: schema.db.escalationPolicies.length,
				},
			};
		}
	);
	
	server.get('/api/_/oncall/ws/:id/schedules/:schedule_id/escalation-policies/:policy_id', (schema, request) => {
		return schema.escalationPolicies.find(request.params.policy_id);
	});
	
	server.post('/api/_/oncall/ws/:id/schedules/:schedule_id/escalation-policies', (schema, request) => {
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.internalServerError);
		}
		let payload = JSON.parse(request.requestBody);
		return server.create('escalation-policy', payload);
	});

	server.put(
		'/api/_/oncall/ws/:id/schedules/:schedule_id/escalation-policies/:policyId',
		(schema, request) => {
			if (server.internalServerError) {
				return new Response(500, {}, ERRORS.internalServerError);
			}
			let payload = JSON.parse(request.requestBody);
			const ep = schema.escalationPolicies.find(request.params.policyId);
			return ep.update(payload);
		}
	);

	server.delete(
		'/api/_/oncall/ws/:id/schedules/:schedule_id/escalation-policies/:policyId',
		(schema, request) => {
			if (server.internalServerError) {
				return new Response(500, {}, ERRORS.internalServerError);
			}
			const ep = schema.escalationPolicies.find(request.params.policyId);
			ep.destroy();
			return new Response(204, {}, {});
		}
	);

	server.put('/api/_/oncall/schedules/:id/escalation-policies/reorder', () => {
		return new Response(204, {}, {});
	});
}