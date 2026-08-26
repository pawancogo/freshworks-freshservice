import { A } from "@ember/array";

export default function userRoutes(server) {
	// Used in alert details page association tab
	server.get("/api/_/users/:id", (schema, request) => {
		const { id } = request.params;
		const user = A(schema.db.users).findBy("id", id);

		return { user };
	});

	server.get("/api/_/users", (schema, request) => {
		let users = schema.users.all();
		if(request.queryParams) {
			const ids = request.queryParams.id?.split(',');
			users = schema.users.where(user => ids.includes(user.id));
		}
		return users;
	});

	//User Avatar URL fetching request.
	server.get("/api/_/users/:id/profile_image_no_blank", (/*schema, request*/) => {
		return {"image_url":""};
	});

	server.get('/api/_/users/:id/my_info', (schema, request) => {
		const { id } = request.params;
		const user = A(schema.db.users).findBy('id', id);

		return { user };
	});
}
