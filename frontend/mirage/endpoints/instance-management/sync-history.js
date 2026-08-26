import { getPaginatedDataFromArray} from '../../helpers/paginate';
export default function sandboxSyncHistoryRoutes(server) {
	server.get('/api/_/ws/:id/instance-management/config-sets/sync-history', (schema, request) => {
		let params = request.queryParams;
		let page = params['query_params[page]'];
		let paginated = getPaginatedDataFromArray(schema.db.syncHistories, 30, page);
		return {
			sync_history: paginated.data,
			meta: {
				per_page: 30,
				page: paginated.page,
				count: paginated.total,
				has_next: paginated.has_next
			}
		};
	});
}
