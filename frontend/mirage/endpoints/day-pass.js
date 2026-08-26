export default function dayPassRoutes(server) {
	server.get('/api/_/admin/day-passes/activities', (schema) => {
		server.createList('day-pass-activity', 20);
		return schema.db.dayPassActivities;
	});
}
