import CONFIG_SET_META from "freshservice/mirage/fixtures/instance-management/config-set-meta";
import CONFIG_SET_ITEMS from "freshservice/mirage/fixtures/instance-management/config-set-items";
import DEPENDENCIES from "freshservice/mirage/fixtures/instance-management/dependencies";
import REFERENCES from "freshservice/mirage/fixtures/instance-management/view-references";
import { getPaginatedDataFromArray} from '../../helpers/paginate';
export default function configSetsRoutes(server) {

	server.get('/api/_/ws/:id/instance-management/config-sets/', (schema, request) => {
		let params = request.queryParams;
		let page = params['query_params[page]'];
		let paginated = getPaginatedDataFromArray(schema.db.configSets, 30, page);
		return {
			config_sets: paginated.data,
			meta: {
				per_page: 30,
				page: paginated.page,
				count: paginated.total,
				has_next: paginated.has_next
			}
		};
	});

	server.get('/api/_/ws/:id/instance-management/config-sets/:id', (schema, request) => {
		return { config_set: schema.db.configSets.findBy(({ id }) => id === request.params.id) }
	});

	server.put('/api/_/ws/:id/instance-management/config-sets/:id', (schema, request) => {
		const id = request.params.id;
		const configSetData = JSON.parse(request.requestBody);
		const configSet = schema.db.configSets.update(id, { ...configSetData });
		return { config_set: configSet };
	});

	server.post('/api/_/ws/:id/instance-management/config-sets', (schema, request) => {
		const configSetData = JSON.parse(request.requestBody);
		const configSet = schema.create('config-set', { ...configSetData });
		return { config_set: configSet };
	});

	server.delete('/api/_/ws/:id/instance-management/config-sets/:id', () => ({
		success: true
	}));

	server.get('/api/_/ws/:id/instance-management/config-sets/:id/calculate-action-status-response', () => ({
		status: 'ok', message: 'action_status_completed'
	}));

	server.put('/api/_/ws/:id/instance-management/config-sets/:id/calculate-action-status', () => ({
		status: 'ok', message: 'action_status_initiated'
	}));

	server.put('/api/_/ws/:id/instance-management/config-sets/:id/calculate-dependencies', () => ({
		status: 'ok', message: 'dependency_initiated'
	}));

	server.get('/api/_/ws/:id/instance-management/config-sets/:id/missing-dependency-response', () => (DEPENDENCIES));

	server.get('/api/_/ws/:id/instance-management/config-sets/:id/view-references', () => (REFERENCES));

	server.get('/api/_/ws/:id/instance-management/config-sets/:id/config-items-meta', () => (CONFIG_SET_META));

	server.get('/api/_/ws/:id/instance-management/config-sets/:id/config-set-items', () => (CONFIG_SET_ITEMS));

	server.post('/api/_/ws/:id/instance-management/config-sets/:id/selective-sync', () => ({
		success: true
	}));
}
