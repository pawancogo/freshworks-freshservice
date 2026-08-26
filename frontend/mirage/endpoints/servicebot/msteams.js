import configs from "freshservice/mirage/fixtures/service_bot/msteams";
import Response from "ember-cli-mirage/response";
import msteamsGroupParents from "freshservice/mirage/fixtures/servicebot/msteams-group-parents";
import msteamsGroups from "freshservice/mirage/fixtures/servicebot/msteam-groups";
import msteamsWhitelistedGroups from "freshservice/mirage/fixtures/servicebot/whitelisted-groups";
import msteams from "freshservice/mirage/fixtures/servicebot/msteams";

const ERRORS = [
	{
		description: "Validation failed",
		errors: [{ message: "Invalid attribute", code: "invalid_value"}]
	}
];

export default function msteamsRoutes (server) {
	server.get(`/api/_/servicebot/msteams-group-parents`, ()=>{
		return new Response(200, {}, {msteams_group_parents: msteamsGroupParents});
	})

	server.get(`/api/_/servicebot/msteams-groups`, (schema, request)=>{
		const parentId = request.queryParams.id;
		const res = msteamsGroups[parentId] || [];
		return new Response(200, {}, {msteams_groups: res});
	})

	server.get(`/api/_/servicebot/whitelisted-groups`, ()=>{
		return new Response(200, {}, {whitelisted_groups: msteamsWhitelistedGroups});
	})

	server.get(`/api/_/msteams`, ()=>{
		return new Response(200, {}, msteams);
	});

	server.put(`/api/_/msteams`,() => {
		return {
			configs: {
				ml_suggestions: true
			}
		}
	});

	server.put(`/api/_/collaboration-config`, (schema, request)=>{
		let requestData = JSON.parse(request.requestBody);

		for(let key in requestData){
			// eslint-disable-next-line no-prototype-builtins
			if(!configs.hasOwnProperty(key)){
				return new Response(400, {}, ERRORS[0]);
			}
		}

		return { configs: requestData };
	});

	server.delete('integrations/marketplace_apps/msteams-freshservice/uninstall', () => {}, 204);
}
