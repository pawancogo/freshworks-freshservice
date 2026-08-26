import { getPaginatedDataFromArray} from '../helpers/paginate';
export default function projectTasksRoutes(server) {
	server.get('/api/_/freshrelease/settings/filter_issues', (schema, request) => {
		let params = request.queryParams;
		let perPage = params['query_params[per_page]'];
		let page = params['query_params[page]'];
		let paginated = getPaginatedDataFromArray(schema.db.projectTasks, perPage, page )
		return {
			body: {
				issues: paginated.data,
				meta: {
					total: paginated.total,
					page: paginated.page,
					total_pages: paginated.total_pages
				}
			}
		}
	});
}
