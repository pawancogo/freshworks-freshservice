import DEPARTMENT_FIELDS from "freshservice/mirage/fixtures/department_fields";

export default function departmentFields(server) {

	server.get("/api/_/department_fields", () => {
		const department_fields = DEPARTMENT_FIELDS;
		return department_fields;
	});
}