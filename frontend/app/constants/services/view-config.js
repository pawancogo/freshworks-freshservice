const SERVICE_VIEW_DEFAULT = 'all';
const SERVICE_VIEW_TRASH = 'deleted';

const SERVICE_LIST_VIEWS = {
	all: {
		id: 'all',
		name: 'fs.common.module_views.default_views.all',
		default: true,
		params: {},
		query_hash: [],
		order_by: 'health',
		order_type: 'asc',
	},
	deleted: {
		id: 'deleted',
		name: 'fs.common.module_views.default_views.deleted',
		default: false,
		// `params` Not need when Backend supports views CRUD via API
		params: { trashed: true },
		query_hash: [],
		order_by: 'name',
		order_type: 'desc',
	}
};

export { SERVICE_VIEW_DEFAULT, SERVICE_VIEW_TRASH, SERVICE_LIST_VIEWS };
