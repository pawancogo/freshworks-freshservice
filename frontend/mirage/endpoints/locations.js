import { A } from '@ember/array';
import LOCATIONS from 'freshservice/mirage/fixtures/locations';

export default function departments(server) {

	server.get('/api/_/locations/hierarchy_list', () => {
		const locations = A(LOCATIONS);
		return { locations };
	});

	server.get('/api/_/locations/:id/meta', (schema, request) => {
		const location = A(schema.db.locations).findBy('id', request.params.id);
		return {
			location: { id: location.id, location_path: location.name, name: location.name }
		};
	});

	server.get('/api/_/locations', () => {
		const locations = A(LOCATIONS);
		return {locations, meta: { total_items: locations.length } };
	});

	server.get('/api/_/locations/:id', (schema, request) => ({
		location: LOCATIONS.filter(({ id }) => id === +request.params.id)
	}));

	server.put('/api/_/locations/:id', () => {
		return { location:  LOCATIONS[0]};
	});

	server.delete('/api/_/locations/:id', () => {
		return { location:  LOCATIONS[0]};
	});

	server.post('/api/_/locations', (schema, request) => {
		var requestBody = JSON.parse(request.requestBody || '{}');
		return server.create('location', requestBody);
	});
}