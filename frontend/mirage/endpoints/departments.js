import { A } from "@ember/array";
import DEPARTMENTS from "freshservice/mirage/fixtures/departments";

export default function departments(server) {

	server.get("/api/_/departments", (schema, request ) => {
		const departments = A(DEPARTMENTS)[0];
		if (request.queryParams.workspace_id) {
			departments.meta = { total_items: departments.departments.length }
		}
		return departments;
	});

	server.get("/api/_/departments/:id", (schema, request) => ({
		department: DEPARTMENTS[0].departments.filter(({ id }) => id === +request.params.id)
	}));

	server.get('/api/_/search/autocomplete/departments', () => {
			const { id, name: value } = DEPARTMENTS[0].departments[0];
			return {
					results: [{ id, value }],
			};
	});

	server.get('/api/_/departments/search', (schema, request) => {
		const searchTerm = request.queryParams.q;
		return DEPARTMENTS[0].departments
			.filter(({ name }) => name.includes(searchTerm))
			.map(({ id, name }) => ({ id, value: name }));
	});

	server.get('/api/_/departments/:id/head-user', {}, 204);

	server.put("/api/_/departments/:id", (schema, request) => ({
		department: DEPARTMENTS[0].departments.filter(({ id }) => id === +request.params.id)
	}));

	server.delete('/api/_/departments/:id', {}, 204);
}
