export default function incidentNotificationRoutes(server) {
	server.get('api/_/oncall/incident-notifications/:id', (schema, request) => {
		let { id } = request.params;
		let incidentNotification = schema.incidentNotifications.find(id);
		return {
			incident_notifications: incidentNotification
		}
	});
}