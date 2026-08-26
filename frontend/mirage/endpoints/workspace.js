import Response from "ember-cli-mirage/response";
import { getPaginatedDataFromArray } from 'freshservice/mirage/helpers/paginate';

import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import clientListPage1 from "freshservice/mirage/fixtures/workspaces/client-list1";
import clientListPage2 from "freshservice/mirage/fixtures/workspaces/client-list2";
import workspaceTemplatesData from "freshservice/mirage/fixtures/workspaces/templates";
import workspaceEditData from "freshservice/mirage/fixtures/workspaces/edit";
import workspaceEditAgentsData from "freshservice/mirage/fixtures/workspaces/agents";
import workspaceEditAgentDetailsData from "freshservice/mirage/fixtures/workspaces/agent-details";
import elevatedRolesData from "freshservice/mirage/fixtures/workspaces/elevated-roles";
import agentGroupsMapping from "freshservice/mirage/fixtures/workspaces/agent-group-mappings";
import ticketDataMigration from "freshservice/mirage/fixtures/workspaces/ticket-data-migration";
import ticketFilterFields from "freshservice/mirage/fixtures/workspaces/filter-fields/tickets";
import taskFilterFields from "freshservice/mirage/fixtures/workspaces/filter-fields/tasks";

const ERRORS = [
	{
		description: "Validation failed",
		errors: [{ field: "name", message: "It should be a unique value", code: "duplicate_value"}]
	}
]

export default function workspaceRoutes(server) {

	server.get("/api/_/workspaces", async (schema, request) => {
		if(server.simulateWorkspaceListError) {
			return new Response(500, {}, {});
		}
		// If page parameter is provided, fetch paginated data - Specifically for msp clients
		if (request.queryParams.page) {
			// Extract query parameters
			// Default to page 1 if not provided
			const page = parseInt(request.queryParams.page || "1", 10);

			// Base data for pages
			let workspaceList = page === 2 ? [...clientListPage2.workspaces] : [...clientListPage1.workspaces];

			// Pagination metadata
			const metadata = {
				total_items: 60,
				current_page: page,
				total_pages: 2
			};

			// Return the paginated data
			return { workspaces: workspaceList, meta: metadata };
		} else {
			// existing workspace response
			return workspaceListData;
		}
	});

	server.get("/api/_/users/:id/workspaces", async () => {
		return workspaceListData;
	});

	server.get("/api/_/workspaces/meta", async () => {
		return workspaceTemplatesData;
	});

	server.get('/api/_/workspaces/show_import', async () => {
		return {
			"success": true,
			"import_running": false,
			"import_status": {
				"total": 0,
				"created": 0,
				"updated": 0,
				"failed": 0,
				"user": "samrudh",
				"started_at": "2025-01-10 17:14:04 +0530"
			}
		};
	})

	server.get("/api/_/workspaces/:id", async (schema, request) => {
		const id = Number(request.params.id);
		let data = workspaceEditData.find(WS => WS.workspace.id === id);
		return data;
	});

	server.put("/api/_/workspaces/:id", async (schema, request) => {
		const requestData = JSON.parse(request.requestBody);
		const id = Number(request.params.id);
		if(id == 24) {
			return new Response(409, {}, ERRORS[0]);
		}
		const results = workspaceListData.workspaces.find(workspace => workspace.id === id);
		return new Response(200, {}, Object.assign({ ...results }, requestData.workspace));
	});

	server.put("/api/_/workspaces/remove-section", async () => {
		return {"remove_templates": "true"};
	});

	server.post("/api/_/workspaces/signup-workspace", async () => {
		return new Response(200, {}, { success: true });
	});

	server.get("/api/_/workspaces/:id/agents", async() => {
		return workspaceEditAgentsData;
	});

	server.get("/api/_/agents/:user_id/get_user_roles_with_scope_of_workspace", async(schema, request) => {
		if (request.queryParams.workspace_id == 23 && request.params.user_id == 17) {
			return workspaceEditAgentDetailsData[2];
		} else if (request.queryParams.workspace_id == 12 && request.params.user_id == 17) {
			return workspaceEditAgentDetailsData[3];
		} else if(request.queryParams.workspace_id == 12) {
			return workspaceEditAgentDetailsData[1];
		}
		return workspaceEditAgentDetailsData[0];
	});

	server.get("/api/_/agents/:user_id/get_list_of_elevated_and_blocked_permission", async() => {
		return elevatedRolesData;
	});

	server.put("/api/_/agents/map_groups_and_roles_workspace_bulk_update", (schema, request) => {
		const requestData = JSON.parse(request.requestBody);
		let workspaceData = workspaceListData.workspaces.find((workspace) => workspace.id === requestData.api_agent.workspace_id);
		workspaceData.agent_ids.push(requestData.api_agent.workspace_id);
		return workspaceData;
	});

	server.put("/api/_/agents/:user_id/unmap_workspace", () => {
		return new Response(200, {}, { success: true });
	});

	server.put("/api/_/workspaces/:workspace_id/convert_to_non_restricted", () => {
		return new Response(200, {}, { success: true });
	});

	server.put("/api/_/workspaces/:workspace_id/convert_to_restricted", () => {
		return new Response(200, {}, { success: true });
	});

	server.get("/api/_/migrate_agent_workspace_mappings", () => {
		return agentGroupsMapping;
	});

	server.get("/api/_/data-migration-mappings", () => {
		return agentGroupsMapping;
	});

	let i = 4;
	server.post("/api/_/data-migration-mappings", (schema, request) => {
		const parsedBody = JSON.parse(request.requestBody);
		return {
			'data_migration_mapping': {
				id: i++,
				'created_at': new Date(),
				'updated_at': new Date(),
				'source_workspace_id': parsedBody.source_workspace_id,
				'target_workspace_id': parsedBody.target_workspace_id,
				'group_mappings': parsedBody.group_mappings,
			},
		}
	});



	server.put(
			'/api/_/data-migration-mappings/:id',
			() => {
				return new Response(200, {}, {});
			});

	server.delete(
			'/api/_/data-migration-mappings/:id',
			() => {
				return new Response(200, {}, {});
			});

	server.get('/api/_/workspaces/data_migration/ticket', () => {
		return ticketDataMigration;
	});

	server.get('/api/_/workspaces/data_migration/ticket/status', () => {
		return {
			"status": 3,
			"progress_percentage": 30
		}
	});

	server.get(
			'/api/_/ws/:workspaceId/ticket/filter_fields',
			() => {
				return ticketFilterFields;
			}
	);

	server.get(
		'/api/_/ws/:workspaceId/task/filter_fields',
		() => {
			return taskFilterFields;
		}
	)

	server.post('/api/_/workspaces/data_migration/ticket/validate',
			() => {
				return {
					fields: ['field 1', 'field 2', 'field 3']
				}
			}
	);

	server.post('/api/_/workspaces/data_migration', () => {
		return new Response(202, {}, {});
	});

	server.post('/api/_/workspaces/signup', () => new Response(200, {}, {}));

	server.get('/search/autocomplete/workspaces', async() => {
		return {
			results: workspaceListData.workspaces
		};
	});
	
	server.get('/api/_/workspaces/data-migration/status', {
		"status": 0,
		"progress_percentage": 0,
		"module": null,
		"target_workspace": null
	});

	server.get('/api/_/workspaces/data-migration/ticket/filter-condition', () => {});
	server.get('/api/_/workspaces/data-migration/task/filter-condition', () => {});

	server.get('/api/_/workspaces/data-migration/ticket', () => {
		return ticketDataMigration;
	});

	server.get('/api/_/portals/:portal_id/workspaces', (schema, request) => {
		const workspaces = schema.workspaces.all().models;
		const perPage = request.queryParams.per_page || 30;
		const page = request.queryParams.page || 1;
		const paginated = getPaginatedDataFromArray(workspaces, perPage, page);

		if (server.internalError) {
			return new Response(500, {}, { error: 'Internal Server Error' });
		}

		return {
			meta: {
				current: paginated.page,
				last: paginated.total_pages,
				next: paginated.has_next ? paginated.offset : paginated.page,
				prev: paginated.page <= 1 ? null : paginated.page - 1,
				total_count: paginated.total
			},
			workspaces: paginated.data,
		};
	});
}
