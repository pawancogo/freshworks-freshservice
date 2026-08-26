import { A } from '@ember/array';
import Response from 'ember-cli-mirage/response';

export default function freshidAuthenticationRoutes(server) {
	server.get('/api/_/admin/freshid/authentications', (schema) => {
		if (server.internalServerError) {
			return new Response(500, {}, {});
		}
		const authList = A(schema.db['freshid/authentications']);
		return { authentications: authList.firstObject };
	});
}
