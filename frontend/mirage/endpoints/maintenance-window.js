import Response from "ember-cli-mirage/response";

import statusMaintenanceRoutesByChannel from 'freshservice/mirage/endpoints/status-page/maintenance';

const PER_PAGE = 30;
export default function maintenanceWindowsRoutes(server) {
	server.get(
		'/api/_/maintenance_windows/:id',
		(schema, request) => {
			const maintenance = schema.maintenanceWindows.find(request.params.id);
			return maintenance;
		}
	);

	server.get(
		'/api/_/maintenance_windows/:id/impacted-services',
		function (schema, request) {
			const allServices = schema.services.all();
			const perPage = parseInt(request.queryParams.perPage) || PER_PAGE;
			const page = parseInt(request.queryParams.page) || 1;
			const allServicesCount = allServices.length;
			const totalPages = Math.ceil(allServicesCount / perPage);
			let serializedServices = this.serialize(allServices)?.services;
			return { impacted_services: serializedServices, meta: { current_page: page, total_pages: totalPages, total_items: allServicesCount} }
		}
	);

	// Mock: GET /api/_/maintenance-windows/:mwId/pages/:statusPageId/status/publishable-services
	// Returns filtered services for ITAM mode
	server.get(
		'/api/_/maintenance-windows/:maintenanceWindowId/pages/:statusPageId/status/publishable-services',
		function () {
			// Mock response with hierarchical service components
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
						name: 'Database Service',
						type: 'Service',
						status: 10,
						group_id: 0,
						workspace_id: 2,
						active: true,
						components: []
					}
				]
			};
		}
	);

	server.post('/api/_/maintenance_windows', (schema, request) => {
		const changeData = JSON.parse(request.requestBody);
		const maintenanceWindowData = {
			...changeData.change_window,
			created_at: changeData.change_window.start_time,
			locked: false
		};
		const maintenanceWindow = server.create('maintenance-window', maintenanceWindowData);
		return maintenanceWindow;
	});

	server.put('/api/_/maintenance_windows/:id', (schema, request) => {
		if(server.apiFailed){
			return new Response(500, {}, {});
		}
		const maintenanceWindow = schema.maintenanceWindows.find(request.params.id);
		const mwData = JSON.parse(request.requestBody);
		maintenanceWindow.update(mwData);
		return maintenanceWindow;
	});

	statusMaintenanceRoutesByChannel(server, 'maintenance-windows');
}
