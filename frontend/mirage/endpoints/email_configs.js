import { A } from "@ember/array";
import EMAIL_CONFIGS from "freshservice/mirage/fixtures/email-configs";
import Response from "ember-cli-mirage/response";

export default function emailConfigRoutes(server) {

	server.get("/api/_/email_configs", (schema) => {
		let email_configs = A(EMAIL_CONFIGS)[0];
		if (server.serverError) {
			return new Response(400, {}, {errors: []})
		}
		if (server.allEmailConfigs) {
			email_configs = A(EMAIL_CONFIGS);
			return new Response(200, {}, {'email_configs': email_configs})
		}
		if(server.useEmailConfigsFromFactory) {
			return schema.emailConfigs.all();
		}
		return email_configs;
	});

  server.get('/api/_/dkim-configs', (schema) => ({
    dkim_configs: schema.db.dkimConfigs,
    meta: {
      has_next: false,
    }
  }));

  server.delete('/api/_/dkim-configs/:id', {}, 200);
}
