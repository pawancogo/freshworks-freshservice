import WIDGET_DATA_FIXTURES from 'freshservice/mirage/fixtures/dashboard/widget-data';

export default function dashboardRoutes(server) {
	server.get('/api/_/dashboards', (schema) => ({ dashboards: schema.db.dashboards }));

	server.get('/api/_/dashboards/:id', (schema, request) => {
		const dashboard = request.params.id === 'default'
			? schema.db.dashboardDetails.findBy({ is_shared: false })
			: schema.db.dashboardDetails.find(+request.params.id);

		return {
			dashboard,
			meta: {},
			user: {
				id: schema.db.dashboards.find(dashboard.id).user_id,
				name: 'FD agent'
			},
		}
	});

	server.delete('/api/_/dashboards/:id', {}, 200);

	server.post('/api/_/dashboards/:id/clone', {}, 200);

	server.get('/api/_/dashboards/:id/widgets_data', () => ({
		widgets: WIDGET_DATA_FIXTURES.widgetRealData,
		last_dump_time: 1683228859,
		dashboard: { last_modified_since: 1683228842 }
	}));

	server.get('/api/_/dashboards/:id/widget_data_preview', (schema, request) =>
		WIDGET_DATA_FIXTURES.widgetFormData[request.queryParams.type]);

	server.get('/api/_/dashboards/:id/fetch_filter_data', (schema, request) => {
		return {
			preview_data: request.queryParams.fetch_details
				? WIDGET_DATA_FIXTURES.widgetPreviewDetailsData[request.queryParams.type]
				: WIDGET_DATA_FIXTURES.widgetPreviewData[request.queryParams.type],
		}
	});

	server.get('/api/_/dashboards/:id/fetch_task_parent_module_data', () => {
		return {
			category: [
				{ value: 'status', name: 'Status' },
				{ value: 'priority', name: 'Priority' }
			]
		}
	});
}
