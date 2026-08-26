import GROUPS from "freshservice/mirage/fixtures/groups";
export default function groupRoutes(server) {
	server.get('/api/_/groups/:id', (schema, request) => {
		let { id } = request.params;
		let group = GROUPS.find(value => value.id === parseInt(id));

		return { group };
	});

	server.get('/api/_/groups');
}
