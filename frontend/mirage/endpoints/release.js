import { A } from '@ember/array';
import { isPresent } from '@ember/utils';

import { getPCRPaginateFilterIndex} from '../helpers/paginate';
import releaseTableHeaders from 'freshservice/mirage/fixtures/release-table-headers';

const defaultReleaseFilters = [
	'my_open', 'unassigned', 'deleted', 'all'
];

const DEFAULT_PER_PAGE = 30;

export default function releaseRoutes(server) {
	server.post('/api/_/releases/filtered_index', (schema, request) => {
		return getPCRPaginateFilterIndex(schema, request, 'releases');
	});

	server.post('/api/_/releases', (schema, request) => {
		const releaseData = JSON.parse(request.requestBody);
		const releaseModel = schema.create('release', { ...releaseData });
		return releaseModel;
	});

	server.get('/api/_/releases/:id', (schema, request) => {
		const { include } = request.queryParams;
		let { id } = request.params;
		const release = A(schema.db.releases).findBy('id', id);

		if(include?.includes('requester')) {
			if(!release.requester) {
				release.requester = A(schema.db.requesters).findBy('id', release.requester_id?.toString());
			}

			// TODO: to check
			// if(release.workspace_id) {
			// 	release.workspace = A(schema.db.workspaces).findBy('id', release.workspace_id);
			// }

			if (include.includes('stats') && !release.due_by) {
				release.stats = { change_id: id };
			}

			if(release.department_id) {
				release.department = A(schema.db.departments).findBy('id', release.department_id);
			}
		}

		return { release };
	});

	server.put('/api/_/releases/:id', (schema, request) => {
		let record = schema.db.releases.find(request.params.id);
		let payload = JSON.parse(request.requestBody);

		if (+record.status === 5) { // If Completed already, just proceed with update
			if (payload.status) {
				return {
					release: schema.db.releases.update(request.params.id, {
						...payload,
						work_start_date: payload.planned_start_date || record.planned_start_date,
						work_end_date: payload.planned_end_date || record.planned_end_date
					})
				};
			}

			return {
				release: schema.db.releases.update(request.params.id, payload)
			};
		} else if (+payload?.status !== 5) {
			// If the request is not to mark as Completed, always sync work dates with planned dates
			return {
				release: schema.db.releases.update(request.params.id, {
					...payload,
					work_start_date: payload.planned_start_date || record.planned_start_date,
					work_end_date: payload.planned_end_date || record.planned_end_date
				})
			};
		} else {
			// If the request is to mark as Completed, proceed with update as it will have work dates
			return {
				release: schema.db.releases.update(request.params.id, payload)
			};
		 }
	});

	server.get('/api/_/releases/:id/tabs', () => {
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

	server.get('/api/_/releases/:id/watchers', () => {
		return { watcher_ids: [] };
	});

	server.get('api/_/releases/:release_id/adjacent-items', (schema, request) => {
		let res = null;
		let releases = schema.db.releases;

		const releaseId = request.params.release_id;

		releases.forEach((release, index, collection) => {
			if(release.id == releaseId) {
				let previousItem = collection[index - 1];
				let nextItem = collection[index + 1];
				res = { previous_item: previousItem?.id || null, next_item: nextItem?.id || null };
			}
		});

		return res;
	});

	server.get('/api/_/releases/:id/planning-fields', (/*schema, request*/) => {
		return { release_planning_fields: [] };
	});

	server.get('/api/_/release-filters/:id', (schema, request) => {
		const filterId = request.params.id;
		return { release_filter: A(schema.db.releaseFilters).findBy('id', filterId) };
	});

	server.get('/api/_/release-filters', (schema) => {
		let models = schema.releaseFilters.all().models;
		return {
			release_filters: models,
			meta: { editable_filter_ids: models.map((m) => m.id) },
		};
	});

	server.post('/api/_/release-filters', (schema, request) => {
		const filterData = JSON.parse(request.requestBody);
		return schema.create('release-filter', { ...filterData, visibility: 1, id: 3 }); // all agents visibility
	});

	server.put('/api/_/release-filters/:id', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const filter = schema.releaseFilters.find(request.params.id);
		filter.update(payload);
		return filter;
	});

	server.delete('/api/_/release-filters/:id', (schema, request) => {
		const filter = schema.releaseFilters.find(request.params.id);
		filter.destroy();
		return new Response(204, {}, {});
	});

	server.get('/api/_/releases/headers', () => {
		return { headers: releaseTableHeaders };
	});

	server.post('api/_/releases/headers', (schema, request) => {
		let { columns, frozen_columns = []} = JSON.parse(request.requestBody);

		const response = [];

		releaseTableHeaders.forEach((header) => {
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

	server.post('api/_/releases/export', async () => {
		return new Response(204, {}, {});
	});

	server.get('/api/_/releases', (schema, request) => {
		let filter = request.queryParams.filter;
		let queryHash = request.queryParams.query_hash;

		let allReleases = A(schema.db.releases);
		let validReleases = allReleases.filter(({ deleted }) => (!deleted));
		let releases = [];

		// Filter checks
		if (filter) {

			// Default filters
			switch (filter) {
				case 'deleted':
					releases = allReleases.filterBy('deleted', true); break;
				case 'all':
					releases = validReleases; break;
				case 'closed':
					releases = validReleases.filter(({ status }) => (status == 3)); break;
				case 'my_open':
					releases = validReleases.filter(({ status }) => (status == 1)); break;
				default:
					releases = validReleases; break;
			}

			// Custom filters or Hidden filters reach here
			if (!defaultReleaseFilters.includes(filter) && !queryHash) {
				let filterData = schema.db.releaseFilters.where(f => f.id === filter)[0];

				queryHash = filterData?.query_hash;
			}
		} else {
			releases = allReleases;
		}

		// Query hash checks
		if (queryHash) {
			let arr = typeof queryHash === 'string' ? JSON.parse(queryHash) : queryHash;

			let statusQuery = A(arr).findBy('condition', 'status');
			if (statusQuery) {
				releases = statusQuery.value.includes('1') ? A(releases).filterBy('status', 1) : releases; 		// Status = Open
			}

			let priorityQuery = A(arr).findBy('condition', 'priority');
			if (priorityQuery) {
				releases = priorityQuery.value.includes('4') ? A(releases).filterBy('priority', 4) : releases; // Priority = Urgent
			}

			let impactQuery = A(arr).findBy('condition', 'impact');
			if (impactQuery) {
				releases = impactQuery.value.includes('3') ? A(releases).filterBy('impact', 3) : releases; 		// Impact = High
			}
		}

		let orderBy = request.queryParams.order_by;
		let orderType = request.queryParams.order_type;

		function sortReleases(releases, by) {
			return orderType === 'desc' ? releases.sort((x, y) => y[by] - x[by]) : releases.sort((x, y) => x[by] - y[by]);
		}

		if (orderBy === 'priority') {
			releases = sortReleases(releases, orderBy)
		}

		let totalReleaseCount = releases.length;

		// Only count response
		if (request.queryParams.only == 'count') {
			return {
				releases: [],
				count: totalReleaseCount,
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

		releases = releases.slice(from, to);

		// Side load necessary data if required
		// Association ids need to be in underscore-case, just like any other model attr, for them to work as expected
		releases.forEach((_release, i) => {
			_release.agentId && (releases[i].responder = schema.agents.find(_release.agentId));
			_release.agent_id = _release.agentId;
			delete _release.agentId;

			_release.requesterId && (releases[i].requester = schema.requesters.find(_release.requesterId));
			_release.requester_id = _release.requesterId;
			delete _release.requesterId;

		});

		return {
			releases,
			meta: {
				count: totalReleaseCount,
				has_next: to < totalReleaseCount
			},
		};
	});

	server.put('/api/_/releases/:id/restore', {}, 204);

	server.delete('/api/_/releases/:id', {}, 204);

	server.delete('/api/_/releases/delete-forever', {}, 204);

	server.delete('/api/_/releases/delete-multiple', () => {}, 204);

	server.put('/api/_/releases/restore-multiple', () => {}, 204);

	server.delete('/api/_/releases/empty-trash', () => {}, 204);

	server.put('/api/_/releases/assign-multiple', () => {}, 204);

	server.put('/api/_/releases/pick-up', () => {}, 204);

	server.put('/api/_/releases/unwatch-multiple', () => {}, 204);

	server.put('api/_/releases/move-workspace', () => {}, 204);

	server.post('api/_/releases/export', async () => {
		return new Response(204, {}, {});
	});

	server.put('/api/_/releases/quick-action', async (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		let release = A(schema.db.releases).findBy('id', requestBody.id.toString());

		switch (requestBody.assign) {
			case 'priority':
				release.priority = requestBody.value;
				break;
			case 'status':
				release.status = requestBody.value;
				break;
			case 'agent_group':
				release.agent_id = requestBody.sub_value;
				break;
		}
		return { release };
	});

}
