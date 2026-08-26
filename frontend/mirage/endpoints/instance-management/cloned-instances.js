export default function clonedInstancesRoutes(server) {
	// Gets all the sandboxes
	server.get('/api/_/instance-management/cloned-instances', (schema) => {
		return {
			cloned_instances: schema.db.clonedInstances,
			meta: {
				clone_limit: (server.sandbox_clone_limit || 1)
			}
		}
	});

	// Creates a new sandbox
	server.post('/api/_/instance-management/cloned-instances', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		return { cloned_instance: payload };
	});

	// Edits a sandbox
	server.put('/api/_/instance-management/cloned-instances/:id', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const [updatedInstances] = schema.db.clonedInstances.filter((item) => (item.id == request.params.id));
		Object.assign(updatedInstances, payload);
		return {
			cloned_instance: updatedInstances
		};
	});

	// Deletes a sandbox
	server.delete('/api/_/instance-management/cloned-instances/:id', () => ({
		success: true
	}));

	// Updates the preference for scheduled downgraded instances
	server.put('/api/_/instance-management/cloned-instances/update-scheduled-instances', () => ({
		status: 'ok'
	}));
}
