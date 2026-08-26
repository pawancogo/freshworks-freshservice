import { A } from '@ember/array';
import { isPresent } from "@ember/utils";

import problem from 'freshservice/mirage/fixtures/problems';
import articles from 'freshservice/mirage/fixtures/articles';
import requester from 'freshservice/mirage/fixtures/requesters';
import problemSolutions from 'freshservice/mirage/fixtures/problem-solutions';
import problemTableHeaders from 'freshservice/mirage/fixtures/problem-table-headers';
import problemPlanningFields from 'freshservice/mirage/fixtures/problem-planning-fields';

import { filterKeysFromFixture } from 'freshservice/mirage/helpers/common';
import { getPCRPaginateFilterIndex } from 'freshservice/mirage/helpers/paginate';

const defaultProblemFilters = [
	'my_open', 'closed', 'unassigned', 'change_requested', 'deleted',
	'known_error', 'all'
];
const DEFAULT_PER_PAGE = 30;

export default function problemsRoutes(server) {

  // 1.
	server.get('/api/_/problems/:id/tickets', (schema, request) => {
		const { filter } = request.queryParams;
		if(filter === 'associated') return { tickets: [] };
		return { tickets: A(schema.db.tickets) }
	});

  // 2.
	server.get('/api/_/problems/tickets/search', (schema, request) => {
		const { q } = request.queryParams;
		return { tickets: A(schema.db.tickets).filter(ticket => ticket.subject.includes(q)) }
	});

  // 3.
	server.put('/api/_/problems/:id/tickets/associate', (schema, request) => {
		const { item_ids } = JSON.parse(request.requestBody);
		return {
			tickets: A(schema.db.tickets).filter(ticket => item_ids.includes(ticket.id))
		}
	});

	// 4.
	server.put('/api/_/problems/:id/changes/associate', () => {});

  // 5.
	server.get('/api/_/problems/:id/changes', (schema, request) => {
		const { filter } = request.queryParams;
		if(filter === 'associated') return { changes: [] };
		return { changes: A(schema.db.changes) }
	});

  // 6.
	server.post('/api/_/problems/filtered_index', (schema, request) => {
		return getPCRPaginateFilterIndex(schema, request, 'problems');
	});

  // 7.
	server.get('/api/_/problems/:id', (schema, request) => {
		const { include } = request.queryParams;
		let { id } = request.params;

		if(include?.includes('requester')) {
			const problem = A(schema.db.problems).findBy('id', id);
			if(!problem.requester) {
				problem.requester = A(schema.db.requesters).findBy('id', problem.requester_id?.toString());
			}

			if(problem.workspace_id) {
				problem.workspace = A(schema.db.workspaces).findBy('id', problem.workspace_id);
			}

			if(problem.department_id) {
				problem.department = A(schema.db.departments).findBy('id', problem.department_id);
			}

			return { problem };
		}

		return {
			problems: problem,
			requesters: requester
		}
	});

  // 8.
	server.get('/api/_/problems/:id/tabs', () => {
		return [
			{ name: 'notes', count: 0 },
			{ name: 'tasks', count:0 },
			{ name: 'assets', count: 0 },
			{ name: 'associations', count: 0, associated_modules: [] },
			{ name: 'activities' }
		]
	});

	server.get('/api/_/problems/:id/watchers', () => {});
	server.post('/api/_/problems/:id/watchers', () => {});
	server.delete('/api/_/problems/:id/unwatch', () => {});
	server.delete('/api/_/problems/:id/tickets/:ticketId', {}, 204);
	server.delete('/api/_/problems/:id/changes/:changeId', {}, 204);

	server.post('/api/_/problems/:id/notes', (schema, request) => {
		const noteData = JSON.parse(request.requestBody);
		const note = schema.create('note', { ...noteData });
		return note;
	});

  // 10.
	server.put('/api/_/problems/:id/notes/:note_id', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const note = schema.notes.find(request.params.note_id);
		note.update(payload);
		return note;
	});

  // 11.
	server.post('/api/_/problems', (schema, request) => {
		const problemData = JSON.parse(request.requestBody);
		const problemModel = schema.create('problem', { ...problemData });
		return problemModel;
	});

  // 12.
	server.get('/api/_/problems/:problemId/tasks', (schema, request) => {
		const { filter, q, qf } = request.queryParams;

		if (filter === 'autocomplete' && qf === 'title' && q) {
			return { tasks: schema.tasks.all().models.filter((task) => task.title.includes(q)) }
		}
		return { tasks: schema.tasks.all().models };
	});

	server.get('/api/_/problem_task_fields', (schema) => {
		let fields = A(schema.db.problemTaskFields);

		return {
			problem_task_fields: fields
		};
	});

  server.get('/api/_/problems/:id/tasks/:task_id', (schema, request) => {
    const task = A(schema.tasks.find(request.params.task_id));
    return { task };
  });

	server.put('/api/_/problems/:id/tasks/:task_id', (schema, request) => {
		const task = A(schema.tasks.find(request.params.task_id));
		const data = JSON.parse(request.requestBody);
		task.update(data);
		return { task };
	});

  server.delete('/api/_/problems/:id/tasks/:task_id', (schema, request) => {
    const task = A(schema.tasks.find(request.params.task_id));
    task.update({ deleted: true });
    return new Response(204, {}, {});
  });

  // 13.
	server.put('/api/_/problems/:id/move_workspace', (schema, request) => {
		let { id } = request.params;

		const problemData = JSON.parse(request.requestBody);

		const problem = A(schema.db.problems).findBy('id', id);
		problem.workspace_id = problemData.workspace_id;
		problem.agent_id = problemData.owner_id;
		problem.group_id = problemData.group_id;

		return { problem };
	});

  // 14.
	server.put('/api/_/problems/:id/restore', {}, 204);

  // 15.
	server.delete('/api/_/problems/:id', {}, 204);

  // 16.
	server.delete('/api/_/problems/delete-forever', {}, 204);

  // 17.
	server.put('/api/_/problems/:id', (schema, request) => {
		if(request.params.id == 500) {
			return new Response(500);
		}
		return { 'problem': schema.db.problems.update(request.params.id, JSON.parse(request.requestBody)) };
	});

  // 18.
	server.get('/api/_/problem-filters/:id', (schema, request) => {
		const filterId = request.params.id;
		return { problem_filter: A(schema.db.problemFilters).findBy('id', filterId) };
	});

	// 19.
	server.get('/api/_/problems/:id/planning-fields', () => {
		return {
			problem_planning_fields: problemPlanningFields
		}
	});

	// 20.
	server.get('/api/_/problems/:id/solutions', () => problemSolutions);

	// 21.
	server.get('/api/_/problems/:id/solutions/search', (schema, request) => {
		const articleType = parseInt(request.queryParams.article_type);
		const searchTerm = request.queryParams.search_key;

		let updatedArticles = articles.filter(article => article.article_type === articleType);

		if (searchTerm) updatedArticles = updatedArticles.filter(article => article.title.includes(searchTerm));

		return updatedArticles;
	});

	// 22.
	server.put('/api/_/problems/:id/solutions/:id', async (schema, request) => {
		const reqBody = JSON.parse(request.requestBody);
		if(reqBody.type === 'unlink') {
			return new Response(200);
		} else {
			let articleId = parseInt(request.url.split('solutions/')[1]);
			let articleToSend = articles.find(article => article.id === articleId);
			const keysToFilter = ['id', 'title', 'description', 'url', 'description_text', 'article_type', 'workspace_id', 'attachments', 'cloud_files'];

			articleToSend = filterKeysFromFixture(articleToSend, keysToFilter);

			return { article: articleToSend };
		}
	});

	// 23.
	server.get('/api/_/problem-filters', (schema) => {
		let models = schema.problemFilters.all().models;
		return {
			problem_filters: models,
			meta: { editable_filter_ids: models.map((m) => m.id) },
		};
	});

	// 24.
	server.post('/api/_/problem-filters', (schema, request) => {
		const filterData = JSON.parse(request.requestBody);
		return schema.create('problem-filter', { ...filterData, visibility: 1, id: 3 }); // all agents visibility
	});

	// 25.
	server.put('/api/_/problem-filters/:id', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const filter = schema.problemFilters.find(request.params.id);
		filter.update(payload);
		return filter;
	});

	// 26.
	server.delete('/api/_/problem-filters/:id', (schema, request) => {
		const filter = schema.problemFilters.find(request.params.id);
		filter.destroy();
		return new Response(204, {}, {});
	});

	// 27.
	server.get('/api/_/problems/headers', () => {
		return { headers: problemTableHeaders };
	});

	server.post('api/_/problems/headers', (schema, request) => {
		let { columns, frozen_columns = []} = JSON.parse(request.requestBody);

		const response = [];

		problemTableHeaders.forEach((header) => {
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
	})

	// 28.
	server.get('/api/_/problems', (schema, request) => {
		let filter = request.queryParams.filter;
		let queryHash = request.queryParams.query_hash;

		let allProblems = A(schema.db.problems);
		let validProblems = allProblems.filter(({ deleted }) => (!deleted));
		let problems = [];

		// Filter checks
		if (filter) {

			// Default filters
			switch (filter) {
				case 'deleted':
					problems = allProblems.filterBy('deleted', true); break;
				case 'all':
					problems = validProblems; break;
				case 'known_error':
					problems = validProblems.filter('known_error', true); break;
				case 'closed':
					problems = validProblems.filter(({ status }) => (status == 3)); break;
				case 'my_open':
					problems = validProblems.filter(({ status }) => (status == 1)); break;
				default:
					problems = validProblems; break;
			}

			// Custom filters or Hidden filters reach here
			if (!defaultProblemFilters.includes(filter) && !queryHash) {
				let filterData = schema.db.problemFilters.where(f => f.id === filter)[0];

				queryHash = filterData?.query_hash;
			}
		} else {
			problems = allProblems;
		}

		// Query hash checks
		if (queryHash) {
			let arr = typeof queryHash === 'string' ? JSON.parse(queryHash) : queryHash;

			let statusQuery = A(arr).findBy('condition', 'status');
			if (statusQuery) {
				problems = statusQuery.value.includes('1') ? A(problems).filterBy('status', 1) : problems; 		// Status = Open
			}

			let priorityQuery = A(arr).findBy('condition', 'priority');
			if (priorityQuery) {
				problems = priorityQuery.value.includes('4') ? A(problems).filterBy('priority', 4) : problems; // Priority = Urgent
			}

			let impactQuery = A(arr).findBy('condition', 'impact');
			if (impactQuery) {
				problems = impactQuery.value.includes('3') ? A(problems).filterBy('impact', 3) : problems; 		// Impact = High
			}

			let knownErrorQuery = A(arr).findBy('condition', 'known_error');
			if (knownErrorQuery) {
				problems = A(problems).filterBy('known_error', knownErrorQuery.value.includes('1') ? true : false);
			}
		}

		let orderBy = request.queryParams.order_by;
		let orderType = request.queryParams.order_type;

		function sortProblems(problems, by) {
			return orderType === 'desc' ? problems.sort((x, y) => y[by] - x[by]) : problems.sort((x, y) => x[by] - y[by]);
		}

		if (orderBy === 'priority') {
			problems = sortProblems(problems, orderBy)
		}

		let totalProblemCount = problems.length;

		// Only count response
		if (request.queryParams.only == 'count') {
			return {
				problems: [],
				count: totalProblemCount,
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

		problems = problems.slice(from, to);

		// Side load necessary data if required
		// Association ids need to be in underscore-case, just like any other model attr, for them to work as expected
		problems.forEach((_problem, i) => {
			_problem.agentId && (problems[i].responder = schema.agents.find(_problem.agentId));
			_problem.agent_id = _problem.agentId;
			delete _problem.agentId;

			_problem.requesterId && (problems[i].requester = schema.requesters.find(_problem.requesterId));
			_problem.requester_id = _problem.requesterId;
			delete _problem.requesterId;

		});

		return {
			problems,
			meta: {
				count: totalProblemCount,
				has_next: to < totalProblemCount
			},
		};
	});
	// 29.
	server.put('/api/_/problems/quick-action', async (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		let problem = A(schema.db.problems).findBy('id', requestBody.id.toString());

		switch (requestBody.assign) {
			case 'priority':
				problem.priority = requestBody.value;
				break;
			case 'status':
				problem.status = requestBody.value;
				break;
			case 'agent_group':
				problem.agent_id = requestBody.sub_value;
				break;
		}
		return { problem };
	});
	
	// 30.
	server.delete('/api/_/problems/delete-multiple', () => {}, 204);

	// 31.
	server.put('/api/_/problems/restore-multiple', () => {}, 204);

	// 32.
	server.delete('/api/_/problems/empty-trash', () => {}, 204);

	// 33.
	server.put('/api/_/problems/assign-multiple', () => {}, 204);

	// 34.
	server.put('/api/_/problems/pick-up', () => {}, 204);

	// 32.
	server.put('/api/_/problems/unwatch-multiple', () => {}, 204);

	// 33.
	server.put('api/_/problems/move-workspace', () => {}, 204);

	// 34.
	server.post('api/_/problems/export', async () => {
		return new Response(204, {}, {});
	});

	// 35.
	server.patch('/api/_/problems/:id', (schema, request) => {
		const problem = schema.db.problems.update(request.params.id, JSON.parse(request.requestBody));
		return { problem };
	});

	// 36.
	server.get('api/_/problems/:problem_id/adjacent-items', (schema, request) => {
		if(request.params.problem_id == 1) {
			return { previous_item: null, next_item: A(schema.db.problems)[1].display_id };
		} else {
			return { previous_item: 1, next_item: A(schema.db.problems)[2].display_id }
		}
	});
}
