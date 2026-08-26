import faker from 'faker';
import { A } from '@ember/array';
import { isPresent } from '@ember/utils';

import change from 'freshservice/mirage/fixtures/changes';
import requester from 'freshservice/mirage/fixtures/requesters';
import changeTableHeaders from 'freshservice/mirage/fixtures/change-table-headers';
import matchingWindows from 'freshservice/mirage/fixtures/matching-windows';
import changeStatuses from 'freshservice/mirage/fixtures/change-statuses';
import changePlanningFields from 'freshservice/mirage/fixtures/change-planning-fields';
import changeAssociationFields from 'freshservice/mirage/fixtures/change-association-fields';

import { getPCRPaginateFilterIndex } from 'freshservice/mirage/helpers/paginate';

import { deepCloneNestedObject } from 'freshservice/utils/common';

const defaultChangeFilters = [
	'my_open', 'closed', 'unassigned', 'release_requested', 'deleted', 'all'
];

import { APPROVAL_TYPE_BY_ID } from 'freshservice/constants/common/approvals';
import statusMaintenanceRoutesByChannel from 'freshservice/mirage/endpoints/status-page/maintenance';

const DEFAULT_PER_PAGE = 30;

const updateChange = (schema, request) => {
	const id = request.params.id;
	const changeBodyToUpdate = JSON.parse(request.requestBody);
	const updatedChangeModel = schema.db.changes.update(id, { ...changeBodyToUpdate });
	updatedChangeModel.maintenance_window = updatedChangeModel.change_window_id ? (schema.db.maintenanceWindows.find(updatedChangeModel.change_window_id) || null) : null;
	return { change: updatedChangeModel };
}

export default function changeRoutes(server) {

	server.post('/api/_/changes/filtered_index', function (schema, request) {
		return getPCRPaginateFilterIndex.call(this, schema, request, 'changes');
	});

	server.get('/api/_/changes/:id', (schema, request) => {
		const { include } = request.queryParams;
		let { id } = request.params;

		if(include?.includes('requester')) {
			const change = A(schema.db.changes).findBy('id', id);
			if(!change.requester) {
				change.requester = A(schema.db.requesters).findBy('id', change.requester_id?.toString());
			}

			if(include.includes('stats') && !change.due_by) change.stats = { change_id: id };

			if(change.change_window_id) {
				change.maintenance_window = A(schema.db.maintenanceWindows).findBy('id', change.change_window_id);
			}

			if(change.releaseId) {
				change.release = schema.db.releases.findBy({ id: change.releaseId });
			}

			return { change };
		}


		return {
			changes: change[0],
			requesters: requester,
		}
	});

	server.put('/itil/changes/multiple/assign.json', () => {
		return { errors: [] };
	});

	server.post('/api/_/changes', (schema, request) => {
		const changeData = JSON.parse(request.requestBody);
		changeData.display_id = undefined;
		const changeModel = schema.create('change', { ...changeData });
		changeModel.display_id = changeModel.id;
		return changeModel;
	});

	// Change update properties api
	server.put('/api/_/changes/:id', (schema, request) => updateChange(schema, request));

	server.patch('/api/_/changes/:id', (schema, request) => {
		if (server.internalServerError) {
			return new Response(500, {}, {});
		}
		return updateChange(schema, request)
	});

	// Details
	server.get('/api/_/changes/:id/planning-fields', (schema, request) => {
		const changeId = +request.params.id || 1;

		// Mapping change id to planning fields is important to make it valid.
		// This could have been avoided if the planning fields are seeded using factory
		// instead of fixtures, as it is hardcoded as `changeId: 1` for each field
		let clonedChangePlanningFields = deepCloneNestedObject(changePlanningFields);
		const mappedChangePlanningFields = clonedChangePlanningFields.map((field) => ((field.change_id = changeId) && field));

		return { change_planning_fields: mappedChangePlanningFields };
	});

	//Notes
	server.post('/api/_/changes/:id/notes', (schema, request) => {
		const noteData = JSON.parse(request.requestBody);
		const note = schema.create('note', { ...noteData });
		return note;
	});

	server.put('/api/_/changes/:id/notes/:note_id', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const note = schema.notes.find(request.params.note_id);
		note.update(payload);
		return note;
	});

	//Tasks
	server.get('/api/_/changes/:id/tasks', (schema, request) => {
		const { filter, q, qf } = request.queryParams;

		if (filter === 'autocomplete' && qf === 'title' && q) {
			return { tasks: schema.tasks.all().models.filter((task) => task.title.includes(q)) }
		}
		return { tasks: schema.tasks.all().models };
	});

	server.get('/api/_/change_task_fields', (schema) => {
		let fields = schema.entityTaskFields.all().models;
		return {
			change_task_fields: fields
		};
	});

	server.get('/api/_/changes/:id/tasks/:task_id', (schema, request) => {
		const task = A(schema.tasks.find(request.params.task_id));
		return { task };
	});

	server.post('/api/_/changes/:id/tasks', (schema, request) => {
		const taskData = JSON.parse(request.requestBody);
		if(taskData.agent === undefined) taskData.agent = {};
		const task = schema.create('task', { ...taskData, taskable_type: 'Itil::Change' });
		return task;
	});

	server.put('/api/_/changes/:id/tasks/:task_id', (schema, request) => {
		const task = A(schema.tasks.find(request.params.task_id));
		const data = JSON.parse(request.requestBody);
		task.update(data);
		return { task };
	});

	server.put('api/_/changes/:id/tasks/update', (schema, request) => {
		const requestBody = JSON.parse(request.requestBody);
		if (requestBody.action === 'create') {
			delete requestBody.reorder_params;
			delete requestBody.action;
			schema.create('task', requestBody);
		} else {
			const task = A(schema.tasks.find(requestBody.id));
			if (requestBody.action === 'delete') {
				task.update({ deleted: true });
			}
		}
		let allTasks = A(schema.db.tasks);
		return { tasks: allTasks.filter((t) => !t.deleted) };
	});

	server.delete('/api/_/changes/:id/tasks/:task_id', (schema, request) => {
		const task = A(schema.tasks.find(request.params.task_id));
		task.update({ deleted: true });
		return new Response(204, {}, {});
	});

	server.post('/api/_/change_windows/matching_windows', (schema, request) => {
		const workspaceId = JSON.parse(request.requestBody)?.itil_change?.workspace_id || 23;
		const workspaceMatchingWindows = matchingWindows[workspaceId];
		if(server.associateMaintenanceWindow) {
			return { change_windows: schema.db.maintenanceWindows }
		}
		return{ change_windows: workspaceMatchingWindows }
	});

	server.post('/api/_/change_management/matching_lifecycle', () => ({
		state_flow: {},
	}));

	server.post('/api/_/ws/:id/change_management/matching_lifecycle', () => ({
		state_flow: {},
	}));

	server.get('/api/_/change-filters/:id', (schema, request) => {
		const filterId = request.params.id;
		return { change_filter: A(schema.db.changeFilters).findBy('id', filterId) };
	});

	server.get('/api/_/change-filters', (schema) => {
		let models = schema.changeFilters.all().models;
		return {
			change_filters: models,
			meta: { editable_filter_ids: models.map((m) => m.id) },
		};
	});

	server.post('/api/_/change-filters', (schema, request) => {
		const filterData = JSON.parse(request.requestBody);
		return schema.create('change-filter', { ...filterData, visibility: 1, id: 3 }); // all agents visibility
	});

	server.put('/api/_/change-filters/:id', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const filter = schema.changeFilters.find(request.params.id);
		filter.update(payload);
		return filter;
	});

	server.delete('/api/_/change-filters/:id', (schema, request) => {
		const filter = schema.changeFilters.find(request.params.id);
		filter.destroy();
		return new Response(204, {}, {});
	});

	server.get('/api/_/changes/headers', () => {
		return { headers: changeTableHeaders };
	});

	server.post('api/_/changes/headers', (schema, request) => {
		let { columns, frozen_columns = []} = JSON.parse(request.requestBody);

		const response = [];

		changeTableHeaders.forEach((header) => {
			let temp = { ...header };
			if (columns[header.name]) {
				temp.position = columns[header.name];
			}
			temp.selected = isPresent(columns[header.name]);
			temp.frozen = frozen_columns.includes(header.name);
			temp.fixed = frozen_columns.includes(header.name);

			if (temp.nested) {
				temp.nested = temp.nested.map((nestedHeader) => {
					return {
						...nestedHeader,
						selected: isPresent(columns[nestedHeader.name]),
						frozen: frozen_columns.includes(nestedHeader.name),
					};
				});
			}

			response.push(temp);
		});

		return { headers: response };
	});

	server.get('/api/_/changes', (schema, request) => {
		let filter = request.queryParams.filter;
		let queryHash = request.queryParams.query_hash;

		let allChanges = A(schema.db.changes);
		let validChanges = allChanges.filter(({ deleted }) => (!deleted));
		let changes = [];

		// Filter checks
		if (filter) {

			// Default filters
			switch (filter) {
				case 'deleted':
					changes = allChanges.filterBy('deleted', true); break;
				case 'all':
					changes = validChanges; break;
				case 'closed':
					changes = validChanges.filter(({ status }) => (status == 3)); break;
				case 'my_open':
					changes = validChanges.filter(({ status }) => (status == 1)); break;
				default:
					changes = validChanges; break;
			}

			// Custom filters or Hidden filters reach here
			if (!defaultChangeFilters.includes(filter) && !queryHash) {
				let filterData = schema.db.changeFilters.where(f => f.id === filter)[0];

				queryHash = filterData?.query_hash;
			}
		} else {
			changes = allChanges;
		}

		// Query hash checks
		if (queryHash) {
			let arr = typeof queryHash === 'string' ? JSON.parse(queryHash) : queryHash;

			let statusQuery = A(arr).findBy('condition', 'status');
			if (statusQuery) {
				changes = statusQuery.value.includes('1') ? A(changes).filterBy('status', 1) : changes; 		// Status = Open
			}

			let priorityQuery = A(arr).findBy('condition', 'priority');
			if (priorityQuery) {
				changes = priorityQuery.value.includes('4') ? A(changes).filterBy('priority', 4) : changes; // Priority = Urgent
			}

			let impactQuery = A(arr).findBy('condition', 'impact');
			if (impactQuery) {
				changes = impactQuery.value.includes('3') ? A(changes).filterBy('impact', 3) : changes; 		// Impact = High
			}

			let changeWindowId = A(arr).findBy('condition', 'change_window_id');
			if (changeWindowId) {
				changes = A(changes).filter(change => changeWindowId.value.includes(+change.change_window_id));
			}
		}

		let orderBy = request.queryParams.order_by;
		let orderType = request.queryParams.order_type;

		function sortChanges(changes, by) {
			return orderType === 'desc' ? changes.sort((x, y) => y[by] - x[by]) : changes.sort((x, y) => x[by] - y[by]);
		}

		if (orderBy === 'priority') {
			changes = sortChanges(changes, orderBy)
		}

		let totalChangeCount = changes.length;

		// Only count response
		if (request.queryParams.only == 'count') {
			return {
				changes: [],
				count: totalChangeCount,
			};
		}

		// Pagination checks
		let per_page = request.queryParams.per_page || DEFAULT_PER_PAGE;
		let offset = request.queryParams.offset;
		let from, to;

		if (offset) {
			from = offset || 0;
			to = from + +per_page;
		} else {
			let pageNo = request.queryParams.page || 1;

			from = per_page * (pageNo - 1);
			to = per_page * pageNo;
		}

		changes = changes.slice(from, to);

		// Side load necessary data if required
		// Association ids need to be in underscore-case, just like any other model attr, for them to work as expected
		changes.forEach((_change, i) => {
			_change.agentId && (changes[i].responder = schema.agents.find(_change.agentId));
			_change.agent_id = _change.agentId;
			delete _change.agentId;

			if (_change.requester_id) {
				changes[i].requester = schema.requesters.find(_change.requester_id);
			} else if (_change.requesterId) {
				changes[i].requester = schema.requesters.find(_change.requesterId);
				_change.requester_id = _change.requesterId;
				delete _change.requesterId;
			}

			if(_change.change_window_id) {
				const maintenanceWindow = schema.maintenanceWindows.find(_change.change_window_id);
				if(maintenanceWindow) {
					_change.maintenanceWindow = maintenanceWindow;
				} else {
					delete _change.change_window_id;
				}
			}
		});

		return {
			changes,
			meta: {
				count: totalChangeCount,
				has_next: to < totalChangeCount
			},
		};
	});

	server.get('/api/_/changes/detect-collision', () => {
		return {
			'collision': true,
			'result': {
				"Andrea's Laptop": [1, 2]
			}
		}
	});

	server.put('/api/_/changes/quick-action', async (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		let change = A(schema.db.changes).findBy('id', requestBody.id.toString());

		switch (requestBody.assign) {
			case 'priority':
				change.priority = requestBody.value;
				break;
			case 'status':
				change.status = requestBody.value;
				break;
			case 'agent_group':
				change.agent_id = requestBody.sub_value;
				break;
		}
		return { change };
	});

	server.put('/api/_/changes/:id/move_workspace', (schema, request) => {
		let { id } = request.params;

		const changeData = JSON.parse(request.requestBody);

		const change = A(schema.db.changes).findBy('id', id);
		change.workspace_id = changeData.workspace_id;
		change.agent_id = changeData.owner_id;
		change.group_id = changeData.group_id;

		return { change };
	});

	server.get('/api/_/ws/:workspace_id/change_management/:id', (schema, request) => {
		const lifecycle = A(schema.changeLifecycles.find(request.params.id));
		return { state_flow: lifecycle };
	});

	server.get('/api/_/ws/:workspace_id/change-management/matching-lifecycle-info', (schema, request) => {
		let changeType = request.queryParams.change_type;
		// Considering lifecycle is disabled for change type 4 - Emergency
		if (changeType == 4) {
			return { state_flow: {} }
		}
		const lifecycle = schema.changeLifecycles.find(changeType);
		return { state_flow: lifecycle || {} };
	});

	server.get('/api/_/cab_meetings/:meeting_id/associated_changes', (/*schema, request*/) => {
		return {
			itil_changes: [
				{ id: 1, subject: 'Hello', title: '#CHN 1' },
				{ id: 2, subject: faker.lorem.sentences(), title: '#CHN 2' },
				{ id: 3, subject: 'World', title: '#CHN 3' },
			]
		}
	});

	server.get('/api/_/cab_meetings/:meeting_id/meeting_summary', (/*schema, request*/) => {
		return { subject: 'Subject', description: 'Description' };
	});

	server.put('/api/_/cab_meetings/:meeting_id/save_agenda_comment', (/*schema, request*/) => {
		return { comments: 'comment' };
	});

	server.get('/api/_/cab_meetings/:meeting_id/get_agenda_comment', (/*schema, request*/) => {
		return { comments: 'comment' };
	});

	server.post('/api/_/cab_meetings/:meeting_id/send_cab_summary', (/*schema, request*/) => {
		return { subject: 'Subject', description: 'Description' };
	});

	server.put('/api/_/changes/:id/restore', {}, 204);

	server.delete('/api/_/changes/:id', {}, 204);

	server.delete('/api/_/changes/delete-forever', {}, 204);

	server.delete('/api/_/changes/delete-multiple', () => {}, 204);

	server.put('/api/_/changes/restore-multiple', () => {}, 204);

	server.delete('/api/_/changes/empty-trash', () => {}, 204);

	server.put('/api/_/changes/assign-multiple', () => {}, 204);

	server.put('/api/_/changes/pick-up', () => {}, 204);

	server.put('/api/_/changes/unwatch-multiple', () => {}, 204);

	server.put('api/_/changes/move-workspace', () => {}, 204);

	server.post('api/_/changes/export', async () => {
		return new Response(204, {}, {});
	});

	server.get('/api/_/changes/:id/fetch_change_status_values', () => {
		return A(changeStatuses);
	});

	//Association endpoints
	server.get('/api/_/changes/:id/tickets', (schema, request) => {
		const { filter } = request.queryParams;
		let { id } = request.params;
		const change = schema.changes.find(id);
		if (filter === 'associated_tickets_caused') return { tickets: [] };
		else if (filter === 'list') return { tickets: A(schema.db.tickets) }
		else if(change && change.associated_incident_count > 0) {
			const tickets = schema.tickets.where(ticket => ticket.assoc_change_id == change.id)?.models || [];
			return {tickets}
		}
		return { tickets: [] };
	});

	server.get('/api/_/changes/:id/problems', (schema, request) => {
		const { filter } = request.queryParams;
		let { id } = request.params;
		const change = schema.changes.find(id);
		if (filter === 'list') return { problems: A(schema.db.problems) }
		else if(change && change.associated_problem_count > 0) {
			const problems = schema.problems.where(problem => problem.assoc_change_id == change.id)?.models || [];
			return {problems}
		}

		return { problems: [] };
	});

	server.get('/api/_/changes/:id/releases', (schema, request) => {
		const { filter } = request.queryParams;
		if (filter === 'list') return { releases: A(schema.db.releases) }

		return { releases: [] };
	});

	server.put('/api/_/changes/:id/tickets/associate', (schema, request) => {
		const { item_ids } = JSON.parse(request.requestBody);

		return {
			tickets: A(schema.db.tickets).filter(ticket => item_ids.includes(+ticket.id))
		}
	});

	server.put('/api/_/changes/:id/problems/associate', (schema, request) => {
		const { item_ids } = JSON.parse(request.requestBody);

		return {
			problems: A(schema.db.problems).filter(problem => item_ids.includes(+problem.id))
		}
	});

	server.get('/api/_/changes/:id/approvals/query-approval', (schema, request) => {
		const changeId = request.params.id;
		const resp = server.db.approvals.find(20);
		resp.change_id = changeId;

		return { approval: resp };
	});

	server.put('/api/_/changes/:id/releases/:id', (schema, request) => {
		return {
			release: schema.releases.find(request.params.id)
		}
	});

	server.get('/api/_/changes/:id/assets', (schema, request) => {
		const { filter } = request?.queryParams || {};
		if(filter === 'impacted_services') {
			const services = schema.db.services
			const impactedServices = services.map(item => ({
				id: item.id,
				service: item
			}));
			return { associated_impacted_services: impactedServices };
		}
		return { associated_assets: [] }
	});

	server.get('/api/_/change-association-fields', () => {
		return changeAssociationFields;
	});

	server.delete('/api/_/changes/:id/tickets/:ticketId', {}, 204);
	server.delete('/api/_/changes/:id/problems/:problemId', {}, 204);
	server.delete('/api/_/releases/:id', {}, 204);

	server.get('/api/_/changes/:id/tabs', () => {
		return [
			{ name: 'notes', count: 0 },
			{ name: 'tasks', count:0 },
			{ name: 'assets', count: 0 },
			{ name: 'impacted_services', count: 0 },
			{ name: 'associations', count: 0, associated_modules: [] },
			{ name: 'approvals', count: 0 },
			{ name: 'activities' }
		]
	});

	//change reviews
	server.get('/api/_/changes/:change_id/review', (schema, request) => {
		const changeId = +request.params.change_id;
		return { change_review: schema.db.changeReviews.filter(x => x.change_id == changeId)[0] }
	});

	server.post('/api/_/changes/:change_id/review', (schema, request) => {
		const data  = JSON.parse(request.requestBody);
		const changeReviewModel = schema.create('change-review', { ...data, change_id: request.params.change_id});
		return changeReviewModel;
	});

	server.put('/api/_/changes/:change_id/review/:id', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const changeReview  = schema.db.changeReviews.find(request.params.id);
		changeReview.update(payload);
		return changeReview;
	});

	server.delete('/api/_/changes/:change_id/review/:id', (schema, request) => {
		const changeReview = schema.db.changeReviews.find(request.params.id);
		changeReview.destroy();
		return new Response(204, {}, {});
	});

	//approvals
	server.get('/api/_/changes/:change_id/approvals', (schema) => {
		return {
			approvals: schema.db.approvals,
			meta: { triggerable_level: 1, approval_type: null }
		}
	});

	server.get('/api/_/cabs', (schema) => ({ cabs: schema.db.cabs }));

	server.get('/api/_/changes/:change_id/cab-members', (schema) => {
		return {
			approval_agents: schema.db.agents.map(agent => ({ ...agent, name: agent.value })),
		}
	});

	server.get('api/_/changes/:change_id/service-owners', (schema) => {
		return {
			approval_agents: schema.db.agents.map(agent => ({ ...agent, name: agent.value })),
		}
	});

	const adjacentChangesHandler = (schema, request) => {
		let res = { previous_item: null, next_item: null };
		let changes = schema.db.changes;

		const changeId = request.params.change_id;

		changes.forEach((change, index, collection) => {
			if(change.id == changeId) {
				let previousChange = collection[index - 1];
				let nextChange = collection[index + 1];
				res = { previous_item: previousChange?.id ?? null, next_item: nextChange?.id ?? null };
			}
		});

		return res;
	};

	server.get('api/_/changes/:change_id/get-adjacent-items', adjacentChangesHandler);

	server.post('/api/_/changes/:change_id/approvals', (schema, request) => {
		const data = JSON.parse(request.requestBody);
		const notifiedTo = data.notified_to[0];
		const agentData = schema.db.agents.find(notifiedTo);
		const agent = schema.create('agent', agentData);

		const approval = schema.create('approval', {
			change_id: request.params.change_id,
			level_id: 1,
			member_id: notifiedTo,
			user_id: notifiedTo,
			member: agent,
			user: agent,
			status: { id: 0, name: 'requested' },
			type: { id: data.approval_type, name: APPROVAL_TYPE_BY_ID[data.approval_type] }
		});

		return { approvals: [approval] };
	});

	server.get('/api/_/changes/:id/groups/:id/members', () => ({ approval_users: [] }));

	server.get('/api/_/changes/:id/requester-groups/:id/members', function (schema) {
		const agents = schema.db.agents;
		return {
			approval_users: agents.map(agent => ({ ...agent, name: agent.value })),
			meta: { page: 1, count: agents.length, per_page: 30 }
		};
	});

	server.get('/api/_/changes/:id/watchers ', (/*schema, request*/) => {
		return { watcher_ids: [] };
	});

	server.get('/api/_/change_windows', (/*schema, request*/) => {
		return { maintenance_windows: [] };
	});

	// Mock: GET /api/_/changes/:changeId/pages/:statusPageId/status/publishable-services
	// Returns filtered services for ITAM mode when no MW exists
	server.get(
		'/api/_/changes/:changeId/pages/:statusPageId/status/publishable-services',
		function () {
			// Mock response with hierarchical service components
			// Filtered by Change's impacted services
			return {
				service_components: [
					{
						id: 1,
						name: 'Email Service',
						type: 'Service',
						status: 20,
						group_id: 0,
						workspace_id: 2,
						active: true,
						components: []
					},
					{
						id: 2,
						name: 'API Gateway',
						type: 'Service',
						status: 1,
						group_id: 0,
						workspace_id: 2,
						active: true,
						components: []
					}
				]
			};
		}
	);

	statusMaintenanceRoutesByChannel(server, 'changes');
}
