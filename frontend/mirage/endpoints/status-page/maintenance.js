import MirageResponse from "ember-cli-mirage/response";
import Response from 'ember-cli-mirage/response';

const PER_PAGE = 30;

const ERRORS = {
	invalidError: {
		description: "Validation Failed",
		errors: [{ message: "invalid", code: 'invalid', field: "invalid" }]
	},
	maintenanceAlreadyPublishedError: {
		description: 'Validation Failed',
		errors: [
			{
				detail: {
					message: 'maintenance is already published in the status page',
					code: 'maintenance_already_published',
					field: 'external_display_id'
				}
			},
		],
	},
	server_error: {
		errors: 'Internal Server Error',
	},
};

export default function statusMaintenanceRoutesByChannel(server, channelName) {
	// urlForQuery (no statusPageId) — used by fetchStatusMaintenanceDetails after upsert
	server.get(`/api/_/${channelName}/:channelId/status-pages/maintenances`, (schema) => {
		const maintenances = schema.statusMaintenances.all();
		return maintenances;
	});

	server.get(
		`/api/_/${channelName}/:channelId/status-pages/:statusPageId/maintenances/:id`,
		(schema, request) => {
			let maintenance = schema.statusMaintenances.find(request.params.id);
			return maintenance;
		}
	);

	server.post(`/api/_/${channelName}/:channelId/status-pages/:statusPageId/maintenances`, (schema, request) => {
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.maintenanceAlreadyPublishedError);
		}

		const attrs = JSON.parse(request.requestBody);
		attrs.created_at = attrs.updated_at = new Date().toISOString();
		if (attrs.impacted_services) {
			attrs.impacted_services = attrs.impacted_services.map(id => ({ id }));
		}
		let maintenanceCreated
		if(attrs.notifications.length) {
			const notificationsArray = [];
			attrs.notifications.forEach(notification => {
				let notificationData = server.create('status-maintenance-notification', notification);
				notificationsArray.push(notificationData);
			});
			maintenanceCreated = server.create('status-maintenance', 'withNotifications', {...attrs, notifications:notificationsArray});
		}
		else {
			maintenanceCreated = server.create('statusMaintenance', attrs);
		}
		const maintenance = schema.statusMaintenances.find(maintenanceCreated.id);
		return maintenance;
	});

	server.get(`/api/_/${channelName}/:channelId/status-pages/:statusPageId/maintenances/:mId`, (schema, request) => {
		const maintenance = schema.statusMaintenances.find(request.params.mId);
		return maintenance;
	});

	server.put(`/api/_/${channelName}/:channelId/status-pages/:statusPageId/maintenances/:mId`, (schema, request) => {
		if(server.invalidError) {
			return new MirageResponse(422, {}, ERRORS.invalidError);
		}
		const attrs = JSON.parse(request.requestBody);
		attrs.updated_at = new Date().toISOString();
		if (attrs.impacted_services) {
			attrs.impacted_services = attrs.impacted_services.map(id => ({ id }));
		}
		if(attrs.ended_at) {
			attrs.ended_at = new Date().toISOString();
		}
		const notificationsArray = [];
		if(attrs?.notifications?.length) {
			attrs.notifications.forEach(notification => {
				let notificationData = server.create('status-maintenance-notification', notification);
				notificationsArray.push(notificationData);
			});
		}
		const maintenance = schema.statusMaintenances.find(request.params.mId);
		maintenance.update({...attrs, notifications:notificationsArray});
		return maintenance;
	});

	server.delete(`/api/_/${channelName}/:channelId/status-pages/:statusPageId/maintenances/:mId`, (schema, request) => {
		if(server.internalServerError) {
			return new Response(500, {}, {});
		}
		const maintenance = schema.statusMaintenances.find(request.params.mId);
		maintenance.destroy();
		return new Response(204, {}, {});
	});

	server.get(`/api/_/${channelName}/:channelId/status-pages/:statusPageId/maintenances/:mId/updates`, function(schema, request) {
		const maintenanceId = request.params.mId
		let maintenance_updates = schema.statusUpdates.where({ maintenanceId });
		const perPage = parseInt(request.queryParams.perPage) || PER_PAGE;
		const page = parseInt(request.queryParams.page) || 1;
		const allUpdatesCount = maintenance_updates.length;
		const lastPage = Math.ceil(allUpdatesCount / perPage);

		const meta = {
			current: page,
			last: lastPage,
			next: page < lastPage ? page + 1 : null,
			prev: page > 1 ? page - 1 : null,
			total_count: allUpdatesCount
		}
		if(server.isAllStatusUpdates) {
			maintenance_updates = schema.statusUpdates.all();
		}
		let pageUpdates = maintenance_updates.slice((page - 1) * perPage, page * perPage);
		let serializedPageUpdates = this.serialize(pageUpdates)?.status_updates;
		return { maintenance_updates: serializedPageUpdates , meta };
	})

	server.put(`/api/_/${channelName}/:channelId/status-pages/:statusPageId/maintenances/:mId/updates/:id`, (schema, request) => {
		return schema.statusUpdates
			.find(request.params.id)
			.update(JSON.parse(request.requestBody));
		}
	);

	server.delete(`/api/_/${channelName}/:channelId/status-pages/:statusPageId/maintenances/:mId/updates/:id`, (schema, request) => {
		if(server.internalServerError) {
			return new Response(500, {}, {});
		}
		const update = schema.statusUpdates.find(request.params.id);
		update.destroy();
		return new Response(204, {}, {});
	});

	server.post(`/api/_/${channelName}/:channelId/status-pages/:statusPageId/maintenances/:mId/updates`, (schema, request) => {
		const attrs = JSON.parse(request.requestBody);
		attrs.created_at = attrs.updated_at = new Date().toISOString();
		const maintenance_update = schema.statusUpdates.create(attrs);
		return { maintenance_update };
	});
}
