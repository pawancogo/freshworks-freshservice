import ANNOUNCEMENTS from "freshservice/mirage/fixtures/announcements";
export default function announcementRoutes(server) {
	server.get('/api/_/announcements', (schema, request) => {
		let announcements = schema.db.announcements || ANNOUNCEMENTS;
		if (request.queryParams.state !== 'all') {
			announcements = announcements.filter(({ state, is_read }) => {
				if (request.queryParams.state === 'unread') {
					return !is_read;
				}
				return state === request.queryParams.state;
			});
		}
		if (request.queryParams.per_page === "1") {
			announcements = [announcements[Number(request.queryParams.page) - 1]]
		}
		return {
			announcements,
			meta: {
				current_page: 1,
				total_items: announcements.length,
				total_pages: 1,
			}
		}
	});

	server.post('/api/_/announcements', (schema, request) => {
		let payload = JSON.parse(request.requestBody);
		return server.create('announcement', {
			...payload,
		});
	});

	server.get('/api/_/announcements/:id', (schema, request) => {
		let { id } = request.params;
		let announcement = ANNOUNCEMENTS.find(value => value.id === parseInt(id));

		return { announcement };
	});

	server.post('api/_/announcements/:id/mark_as_read', () => {
		return {
			message: 'success'
		};
	});

	server.delete('/api/_/announcements/:id', {}, 204);
}
