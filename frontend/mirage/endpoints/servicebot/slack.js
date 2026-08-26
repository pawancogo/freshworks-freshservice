import Response from "ember-cli-mirage/response";

export default function slackRoutes (server) {

	server.get(`/api/_/slack`, (schema)=>{
		const channelList = schema.db.channelGroups;
		const whitelistChannels = channelList.filter(channel => channel.is_whitelisted);
		const notification = schema.db.slackNotifications;
		const slackRespons = {
			feature_configs: [
				{
					name: 'virtual_agent',
					configs: {
						whitelisted_groups: whitelistChannels,
						notifications: notification,
						mandate_business_rules: true
					}
				}
			]
		}
		return new Response(200, {}, slackRespons);
	});

	server.delete('/api/_/slack', () => {}, 204);
	server.put('/api/_/slack', () => {}, 200);

	server.get(`/api/_/servicebot/slack-groups`, (schema, request)=>{
		const groups = schema.db.channelGroups;
		const workspaceGroups = groups.filter(group => group.workspaceId === request.queryParams.workspace_id);
		return new Response(200, {}, { slack_groups: workspaceGroups.length ? workspaceGroups : groups });
	});

	server.get(`/api/_/slack/workspaces`, (schema) => {
		const slackWorkspaces = schema.db["slackWorkspaces"] || [];
		return { workspaces: slackWorkspaces };
	});

}
