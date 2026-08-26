import Response from 'ember-cli-mirage/response'
import { getPCRPaginateFilterIndex, getPaginatedData, getPaginatedDataFromArray } from '../helpers/paginate';

const PER_PAGE = 30;

function getAllServices(schema, request) {
	const searchTerm = (request.queryParams.search || '')?.toLowerCase();
	const page = +request.queryParams.page || 1;

	let services = schema.services.all();

	if (searchTerm) {
		services = services.filter((item) => item.name.toLowerCase().includes(searchTerm));
	}

	services = services.filter((item) => {
		const isItemIncluded = request.queryParams.trashed ? item?.deleted : !item?.deleted;
		if (searchTerm && item.name.toLowerCase().includes(searchTerm)) {
			return isItemIncluded;
		}

		return isItemIncluded;
	});

	const results = this.serialize(services);

	const rows = getPaginatedDataFromArray(results.services, PER_PAGE, page);

	return {
		meta: {
			total_items: rows.total,
			total_pages: Math.floor(rows.total_pages),
			current_page: page
		},
		services: rows.data
	}
}

function createService(schema, request) {
	return schema.services.create(JSON.parse(request.requestBody));
}

function restoreService(schema, request) {
	const idsQuery = request.queryParams.ids || request.params.id;
	const ids = idsQuery.split(',').map((id) => Number(id));

	ids.forEach((id) => {
		schema.services.find(`${id}`).update({ deleted: false });
	});

	return new Response(204, {}, {});
}

function deleteServiceForever(schema, request) {
	const idsQuery = request.queryParams.ids || request.params.id;
	const ids = idsQuery.split(',').map((id) => Number(id));
	ids.forEach((id) => {
		schema.services.find(`${id}`).destroy();
	});

	return new Response(204, {}, {});
}

function editService(schema, request) {
	const id = request.params.id;
	const body = JSON.parse(request.requestBody);
	const service = schema.services.find(`${id}`);
	body.attachments = (body.attachments || []).map((attachment) => schema.attachments.find(`${attachment}`));
	service.update(body);
	return service;
}

function getServiceIntegrations(schema, request) {
	const page = +request.queryParams.page || 1;
	const filter = JSON.parse(request.queryParams.filter || '[]');
	const assetCondition = filter.find((item) => item.condition === 'asset_id');
	const ids = request.queryParams.ids?.split(',') ;

	let integrations = schema.integrations.all()
	if(ids?.length) {
		integrations = integrations.filter((item) => ids.includes(`${item.id}`));
	}
	if (assetCondition) {
		integrations = integrations.filter((item) => item?.asset_mapping_settings?.asset_id === +assetCondition.value);
	}

	const results = this.serialize(integrations);

	const rows = getPaginatedDataFromArray(results.integrations, PER_PAGE, page);
	const lastPage = Math.floor(rows.total_pages);

	return {
		meta: {
			total_count: rows.total,
			current: page,
			next: page <  lastPage ? page + 1 : null,
			prev: page > 1 ? page - 1 : null,
			last: lastPage,
		},
		integrations: rows.data
	};
}

function getServiceAlerts(schema, request) {
	const { id } = request.params;
	const { page, per_page = 30 } = request.queryParams;

  let alerts = schema.alerts.all().filter((alert) => alert.assets.some((asset) => asset.id === id)).models;
	alerts.sort((a, b) => new Date(b.updatedAt) - new Date(a.updatedAt));

	alerts = getPaginatedData(alerts, per_page, page);

	return {
		alerts: alerts.data,
		meta: alerts.meta
	};
}

function getServiceItems(type, schema, request) {
	const condition = { value: [`${request.params.id}`], condition: 'service_id', operator: 'is_in' };
	const queryHash = JSON.parse(request.queryParams.query_hash);
	queryHash.push(condition);
	const associatedItemsResponse = getPCRPaginateFilterIndex.call(this, schema, {
		...request,
		queryParams: {
			...request.queryParams,
			data_hash: JSON.stringify(queryHash)
		}
	}, type);

	return {
		...associatedItemsResponse,
		[type]: associatedItemsResponse?.data
	}
}

export function getRelationships(schema) {
	const relationships = schema.db.relationshipMaps[0];

	return {
		relationships,
		meta: {
			edge_count: relationships.edge_count,
			max_relationships_per_level_reached: false,
			node_count: relationships.node_count
		}
	}
}

function getServices(schema, request) {
	const { integration_ids = '', alert_ids = '' } = request.queryParams;
	const integrationIds = integration_ids.split(',').map(Number);
	const alertIds = alert_ids.split(',');

	const alerts = schema.alerts.all().filter((alert) => {
		return alert.assets.some(() => alertIds.includes(alert.id));
	});


	const integrations = schema.integrations.all().filter((integration) => {
		return integrationIds.includes(integration?.asset_mapping_settings?.asset_id);
	});

	const services = [];

	const servicesById = schema.services.all().models.reduce((map, service) => {
		map[service.id] = service;
		return map;
	}, {});

	alerts.models.forEach((alert) => {
		alert.assets.forEach((asset) => {
			if (servicesById[asset.id]) {
				services.push(servicesById[asset.id]);
			}
		});
	});

	integrations.models.forEach((integration) => {
		if (integration.asset_mapping_settings?.asset_id) {
			const service = servicesById[integration.asset_mapping_settings?.asset_id];
			if (service) {
				services.push(service);
			}
		}
	});

	return { services };
}

export default function itomServicesRoutes(server) {
	server.get('/api/_/services', getAllServices);
	server.post('/api/_/services', createService);
	server.get('/api/_/services/:id');
	server.put('/api/_/services/:id', editService);
	server.delete('/api/_/services/:id', () => {});
	server.put('/api/_/services/bulk-restore', restoreService);
	server.put('/api/_/services/:id/restore', restoreService);
	server.delete('/api/_/services/bulk-delete-forever', deleteServiceForever);
	server.delete('/api/_/services/:id/delete-forever', deleteServiceForever);
	server.get('/api/_/services/:id/changes', function(schema, request) {
		return getServiceItems.call(this, 'changes', schema, request);
	});
	server.get('/api/_/services/:id/tickets', function(schema, request) {
		return getServiceItems.call(this, 'tickets', schema, request);
	});
	server.get('/api/_/ams/services/integrations', getServiceIntegrations);
	server.get('/api/_/alert-management/services/:id/integrations', function(schema, request) {
		request.queryParams.filter = JSON.stringify([{ condition: 'asset_id', value: request.params.id }]);
		return getServiceIntegrations.call(this, schema, request);
	});

	server.get('/api/_/alert-management/services/:id/alerts', function(schema, request) {
		if (server?.fail) {
			return new Response(400, {}, { errors: [{ detail: { code: 'invalid_value', field: 'body' } }] });
		}
		return getServiceAlerts.call(this, schema, request);
	});

	server.put('/api/_/ams/services/integrations/:id', function(schema, request) {
		const { id } = request.params;
		const integration = schema.services.find(id);
		try {
			integration.update(JSON.parse(request.requestBody));
		} catch (e) {
			return new Response(400, {}, { errors: [{ detail: { code: 'invalid_value', field: 'body' } }] });
		}
		return integration;
	});
	server.get('/api/_/services/:id/relationships', getRelationships);

	server.post('/api/_/ams/services/integrations', (_, request) => {
		if (server.apiFailed) {
			return new Response(500, {}, {});
		}
		return server.create('integration', JSON.parse(request.requestBody || '{}'));
	});

	server.get('/api/_/ams/services', getServices);
}
