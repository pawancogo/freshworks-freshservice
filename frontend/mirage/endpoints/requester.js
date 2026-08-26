import { A } from "@ember/array";

const EXT_USER_SEARCH = [
	{
		display_attr: 'Andrea',
		ext_map_attr: 'Andrea',
		field_type: 'default_first_name'
	},
	{
		display_attr: 'Rohit',
		ext_map_attr: 'Rohit',
		field_type: 'default_first_name'
	}
]

export default function requesterRoutes(server) {
  server.get("/api/_/requesters/:id", (schema, request) => {
		const { id } = request.params;
		const requester = A(schema.db.requesters).findBy("id", id);

		return { requester };
	});

	// user search for external lookup
	server.get('/requested_for_choices', (schema, request) => {
		const { q } = request.queryParams;

		let res = EXT_USER_SEARCH.filter(user => user.display_attr.toLocaleLowerCase().includes(q));

		return {
			results: res
		};
	});

	server.get('/api/_/ext_lookup_search/index', (schema, request) => {
		const { query } = request.queryParams;
		let firstName = query.split(':')[1]?.trim().replaceAll("'",'');

		let res = A(schema.db.requesters).filter(req => req.name.toLocaleLowerCase().includes(firstName?.toLocaleLowerCase()))
		res = res.map(req => {
			return {...req, primary_email: req.email}
		});

		return {
			requesters: res
		};
	});

	server.get('/api/_/freshid/user_info', (schema, request) => {
		const { new_email } = request.queryParams;
		const requester = A(schema.db.requesters).findBy('email', new_email);

		return {
			existing_user: !requester?.isUserExistInOrg,
			org_admin: true,
			user_info : requester,
			user_alias_taken: requester?.userAliasTaken
		};
	});
}
