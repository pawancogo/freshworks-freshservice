const TASK_ACTIVITY = {
	object_type: 'Helpdesk::Ticket',
	actions: [{
		type: 'task_new',
		content: {
			comment_id: 1000827142,
			comment_type: 'task',
			parent_id: 43370,
			parent_type: 'Helpdesk::Ticket',
			task_id: 'TSK-923',
			task_name: 'xx'
		}
	}]
}

export default function integrationsRoutes(server) {
	server.get('/api/_/helpdesk/activities', (schema) => {
		server.createList('recent-activity', 30);
		const activities = schema.db.recentActivities;
		Object.assign(activities[0], TASK_ACTIVITY);
		return { activities }
	});

	server.get('/api/_/tickets/:id/activities', (schema) => {
		server.createList('activity', 30);
		return {
			activities: schema.db.activities,
			next_page_url: 'mock_url'
		};
	});

	server.get('/api/_/tickets/:id/export_activities', () => {
		return new Response(204, {}, {});
	});
}
