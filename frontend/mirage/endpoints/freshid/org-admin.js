import { A } from '@ember/array';
import Response from 'ember-cli-mirage/response';

export default function freshidOrgAdminRoutes(server) {
	server.get('/api/_/admin/freshid/org-admins', (schema) => {
		if (server.internalServerError) {
			return new Response(500, {}, {});
		}
		const org_admins = A(schema.db['freshid/orgAdmins']);
		return { org_admins };
	});
}
