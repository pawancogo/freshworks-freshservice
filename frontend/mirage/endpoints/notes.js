import { getPaginatedDataFromArray } from '../helpers/paginate';
import Response from 'ember-cli-mirage/response';

export default function noteRoutes(server) {
	function getNotes(schema, request) {
		let notes = [];
		let paginated;
		let has_next = false;

		if (+request.params.id === 2) {
			notes = [];
			has_next = false
		} else {
			notes = schema.db.notes;
			let attachments = schema.db.attachments;

			notes.forEach(note => {
				note.attachments = attachments;
			});

			let params = request.queryParams;
			let perPage = params.per_page;
			let page = params.page;
			paginated = getPaginatedDataFromArray(notes, perPage, page);
			has_next = paginated.has_next;
		}

		return {
			notes: paginated.data,
			meta: {
				has_next
			}
		}
	}

	server.get('/api/_/problems/:id/notes', (schema, request) => {
		return getNotes(schema, request)
	});

	server.post('/api/_/problems/:id/notes', (schema, request) => {
		let requestBody = JSON.parse(request.requestBody);
		requestBody.id = 12;
		schema.tasks.create(requestBody);

		return {
			note: { ...requestBody }
		};
	});

	server.delete('/api/_/problems/:id/notes/:noteId', () => {
		return new Response(204, {}, {});
	});

	server.get('/api/_/changes/:id/notes', (schema, request) => {
		return getNotes(schema, request)
	});

	server.post('/api/_/tickets/:id/communication-note', () => {
		return {
			communication: {
				id: 123,
				body: '<p>Test</p>',
				body_text: 'Test',
			},
		};
	});
}
