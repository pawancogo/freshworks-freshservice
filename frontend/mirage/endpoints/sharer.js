
import { A } from '@ember/array';
import autocompleteRequesters from 'freshservice/mirage/fixtures/autocomplete-requesters';

export default function sharerRoutes(server) {
	server.get('/api/_/:parentEntity/:parentId/sharers', (schema) => {
		return {
			sharers: schema.db.sharers
		}
	});

	server.post('/api/_/:parentEntity/:parentId/sharers', (schema, request) => {
		let { sharer_ids } = JSON.parse(request.requestBody);
		let requesters = A(autocompleteRequesters.requesters);
		let addedSharers = sharer_ids.split(',').map((id) => {
			let requester = requesters.findBy('id', id);
			return requester && Object.assign( {}, requester, { id: Math.floor(Math.random() *9573), name: requester.value, email_subscription: true })
		})
		return {
			sharers: addedSharers
		}
	});

	server.delete('/api/_/:parentEntity/:parentId/sharers/:sharerId', () => {
		return {
			success: true
		}
	});

	server.put('/api/_/:parentEntity/:parentId/sharers/:sharerId/email-notification', (schema, request) => {
		let { sharerId } = request.params;
		let { enabled } = JSON.parse(request.requestBody);
		let sharer = A(schema.db.sharers).findBy('id', sharerId)
		return {
			sharer: Object.assign({}, sharer, { email_subscription: enabled })
		}
	});

	server.get('/api/_/:parentEntity/:parentId/sharers/auto-suggest', (schema) => {
		return {
			users: schema.db.sharers
		}
	});
}
