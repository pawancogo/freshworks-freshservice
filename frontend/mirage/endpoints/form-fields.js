import Response from "ember-cli-mirage/response";
import EntityFormField from 'freshservice/mirage/constants/entity-form-fields';

let modules = ['problem', 'change', 'release'];

export default function formFieldsRoutes(server) {
	modules.forEach(module => {
		server.get(`/api/_/${module}_form_fields`, (schema) => {
			let fields = server.schema.db[`${module}FormFields`];
			fields.map(f => fields.remove(f));

			const config = server.fieldsConfig || {};

			if(config.throwError) return new Response(500);

			EntityFormField.populateFormFieldsConfigForModule({ module, server, config });

			server.fieldsConfig = undefined;

			return { [`${module}_fields`]: schema.db[`${module}FormFields`] };
		});
	});

	modules.forEach(module => {
		server.get(`/api/_/ws/:id/${module}_form_fields`, (schema, request) => {
			let fields = server.schema.db[`${module}FormFields`];
			fields.map(f => fields.remove(f));

			const wsId = +request.params.id;
			const config = server.fieldsConfig || {};

			if(config.throwError) return new Response(500);

			EntityFormField.populateFormFieldsConfigForModule({ module, server, config });

			server.fieldsConfig = undefined;

			return { [`${module}_fields`]: schema.db[`${module}FormFields`].filter(f => f.workspace_id === wsId || f.workspace_id === 1) };
		});
	});
}