export default function devopsRoutes(server) {
	server.get('/api/_/devops-platform/connections', (schema) => {
		return { connections: schema.db.connections };
	});

	server.put('/api/_/devops-platform/connections/:id', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const filter = schema.connections.find(request.params.id);
		filter.update(payload);
		return { connection: filter };
	});

	server.delete('/api/_/devops-platform/connections/:id', {}, 204);

	server.get('/api/_/devops-platform/recipes', (schema) => {
		return { recipes: schema.db.recipes };
	});

	server.post('/api/_/devops-platform/recipes', (schema, request) => {
		const recipeData = JSON.parse(request.requestBody);
		const recipe = schema.create('recipe', { ...recipeData });
		return { recipe: recipe };
	});

	server.post('/api/_/devops-platform/recipes/import', () => {
		return { success: true };
	});

	server.post('/api/_/devops-platform/recipes/export', () => {
		return { success: true };
	});

	server.get('/api/_/devops-platform/applications/installed', (schema, request) => {
		if (request.queryParams.installed_application_id) {
			return [
				{
					id: 1,
					application_id: 1,
					name: 'github_connector',
					label: 'Github',
					dashboard_url: 'test'
				}
			];
		}
		return [
			{
				id: 1,
				application_id: 1,
				name: 'github_connector',
				label: 'Github'
			},
			{
				id: 2,
				application_id: 2,
				name: 'azure_devops_connector',
				label: 'Azure DevOps'
			},
			{
				id: 3,
				application_id: 3,
				name: 'jira_connector_1',
				label: 'Jira'
			},
		];
	});
	server.get('/api/_/credentials/:id', (schema, request) => {
		return { credential: schema.credentials.find(request.params.id) };
	});

	server.post('/api/_/credentials/:id', (schema, request) => {
		return { credential: schema.db.credentials.find(request.params.id) };
	});

	server.put('/api/_/devops-platform/recipes/:id/start', () => {
		return { success: true };
	});

	server.get('/api/_/devops-platform/recipes/:id/edit', () => {
		return { edit_url: 'www.test.com' };
	});

	server.post('/api/_/devops-platform/connections', (schema, request) => {
		const connectionData = JSON.parse(request.requestBody);
		const connection = schema.create('connection', { ...connectionData });
		return { connection: connection };
	});

	server.get('/api/_/ws/:id/credentials/list', (schema) => {
		return schema.db.credentials;
	});

	server.get('/api/_/devops-platform/recipes/recipe-templates/:id', () => {
		return [
			{
				id: 1,
				application_id: 2,
				description:
					'when there is a trigger event, create freshservice devops change',
				title: 'create devops change on new work item',
				custom_field_template_key: ['testKey']
			},
		];
	});

	server.get('/api/_/changes/:id/:entity/associated-urls', () => {
		return { associated_entity_urls: [] };
	});

	server.post('/api/_/devops-platform/filter-index', (schema, request) => {
		const page = Number(request.queryParams?.page);
		return {
			results: schema.db.workItems.slice((page - 1) * 90, page * 90 + 1),
			next_page: schema.db.workItems.length > 90
		};
	});

	server.post('/api/_/changes/:id/work-items/associate', () => {
		return true;
	});

	server.post('/api/_/changes/:id/work-items/disassociate', () => {
		return true;
	});

	server.get('/api/_/changes/:id/:entity', (schema, request) => {
		const entity = request.params.entity;
		const page  = Number(request.queryParams?.page);
		const perPage = Number(request.queryParams?.per_page);
		if(entity === 'work-items') {
			const workItems = schema.db.workItems;
			return { work_items : workItems.slice((page - 1) * perPage, page * perPage), meta: { count : workItems.length} }
		}
		else if(entity === 'pull-requests') {
			return { pull_requests : [] }
		}
		return {
				pipeline_runs: [{
					"id": 1,
					"entity-created-time": '01-01-2024',
					"status": "failed",
					"entity-id": "1",
					"entity-web-url": "http://dummy-pipeline-job.com",
					"source": "Azure Devops",
					"parent-name": "dummy",
					"parent-web-url": "http://dummy-pipeline.com"
				}]
			}
	});

	server.get('/api/_/recipe_template_fields/missing_fields', () => {
		return [
			{
			  label: "azure_devops_id",
			  field_type: "custom_text",
			  model: "Helpdesk::Ticket"
			}
		];
	})

	server.post('/api/_/ws/2/form_fields', () => {
		return { success: true };
	})

	server.post('/api/_/devops-platform/applications/details', () => {
		return [
			{
			  "installed_application_id": 1,
			  "name": "jira_connector",
			  "connections_count": 3,
			  "recipes_count": 7
			  }
		  ]		  
	})
}
