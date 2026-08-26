import ticketsFields from 'freshservice/mirage/fixtures/workspaces/filter-fields/tickets';
import groups from "freshservice/mirage/fixtures/autocomplete-groups";

export default function assignmentPoliciesRoutes(server) {
	server.get('/api/_/assignment-policies', (schema, request) => {
		let page = Number(request.queryParams.page) || 1;
		let perPage = 2;
		let allPolicies = schema.db.assignmentPolicies || [];
		let start = (page - 1) * perPage;
		let end = start + perPage;
		return {
			policies: allPolicies.slice(start, end),
			meta: { total_entries: allPolicies.length },
		};
	});

	server.put('/api/_/assignment-policies/:id/toggle', {}, 201);

	server.delete('/api/_/assignment-policies/:id', {}, 204);
	server.get(
		'/api/_/assignment-policies/filter_component_source_data',
		ticketsFields,
		200
	);
	server.get("/api/_/search/autocomplete/agent_groups", () => ({
		results: groups.groups,
	}))
	server.get('/api/_/assignment-policies/:id', () => ({
		meta: {
			department_id: { 2 : 'Test Team' },
			locations: { 1 : 'Test Location', 2: 'Test Location 2' },
			email: { 1 : 'Test requester'}
		},
		policies: {
			name: 'Test Policy',
			description: 'Test Desc',
			data: {
				assignment_config: {
					availability: true,
					load_score: 100,
					skill_score: 0,
				},
				conditions: { all: [
					{
						name: 'status',
						operator: 'is',
						value: 2,
						evaluate_on: 'ticket',
					},
					{
						name: 'department_id',
						operator: 'is',
						value: 2,
						evaluate_on: 'ticket',
					},
					{
						name: 'gf_lf_bigint_01',
						operator: 'includes',
						value: ['1' , '2'],
						evaluate_on: 'ticket',
						data_source: 'locations',
					},
					{
						name: 'it_check_4',
						operator: 'selected',
						evaluate_on: 'ticket',
					},
					{
						name: 'custom_check_date_6',
						operator: 'is_in_the_range',
						value: ['23 Aug 2025', '30 Aug 2025'],
						evaluate_on: 'ticket',
					},
					{
						name: 'ticket_type',
						operator: 'includes',
						value: ['Incident'],
						evaluate_on: 'ticket',
					},
					{
						name: 'group_id',
						operator: 'includes',
						value: ['16', '17'],
						evaluate_on: 'ticket',
					},
					{
						name: 'subject',
						operator: 'is',
						value: 'test',
						evaluate_on: 'ticket',
					},
					{
						name: 'email',
						operator: 'is',
						value: 1,
						evaluate_on: 'ticket',
					},
					{
						name: 'requested_parent_catalog_category',
						operator: 'includes',
						value: ['2898', '2900'],
						evaluate_on: 'ticket',
					},
					{
						name: 'custom_multi_select_7',
						operator: 'includes',
						value: ['1', '2'],
						evaluate_on: 'ticket',
					},
					{
						name: "approval_status",
						operator: 'includes',
						value: ['1', '2'],
						evaluate_on: 'ticket',
					}]
				},
			},
		},
	}));
	server.post('/api/_/assignment-policies', {}, 201);
	server.put('/api/_/assignment-policies/:id', {}, 201);

	server.get('/api/_/agents', (schema, request) => {
		let page = Number(request.queryParams.page) || 1;
		let perPage = 2;
		let allAgents = schema.db.agents;
		let start = (page - 1) * perPage;
		let end = start + perPage;
		return {
			agents: allAgents.slice(start, end),
			meta: { total_count: allAgents.length },
		};
	});
	server.get('/api/_/skills', () => {
		return {
			skills: [
				{ id: 1, intent: "Request", entities: "tax" },
				{ id: 2, intent: "Request", entities: "billing" },
				{ id: 3, intent: "Issue", entities: "Network" },
				{ id: 4, intent: "Notification", entities: "Maintenance" }
			],
			meta: { has_next: false }
		};
	});
	server.put('/api/_/skills/agent-skills/associate', () => {
		return {
			successful_count: 2,
			failed: [{
						agent_id: 1,
						skill_id: 1,
						error: "Skill already associated with agent"
					}]
		};
	});

	server.put('/api/_/agents/bulk-update', {}, 200);

	// Preview assignment policy endpoint
	server.post('/api/_/ws/:workspaceId/assignment-policies/preview', (schema, request) => {
		const policyConfig = JSON.parse(request.requestBody);
		const allAgents = schema.agents.all().models.filter((agent) => agent.preview_policy).slice(0, 3);
		// Default response structure
		const baseResponse = {
			filters: {
				available: { count: allAgents.length },
				load: { ids: [] },
				skill: { ids: [] }
			},
			selected_agent: allAgents[0].id,
			meta: { agents: allAgents }
		};

		const assignmentConfig = policyConfig.data?.assignment_config || {};

		// Handle skill filtering
		if (assignmentConfig.skill_score > 0) {
			baseResponse.filters.skill.ids = allAgents.map(agent => agent.id);
		}

		// Handle load filtering
		if (assignmentConfig.load_score > 0) {
			baseResponse.filters.load.ids = allAgents.map(agent => agent.id);
		}

		return baseResponse;
	});
	server.put('/api/_/agents/:id', {}, 200);

	server.put('/api/_/assignment-policies/reorder_policies', {}, 201);
}
