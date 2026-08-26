import { Factory } from 'ember-cli-mirage';

export default Factory.extend({
	upgrade_available: false,
	installed: true,
	virtual_agent_with_esm: true,
	workspaces: null, //Updated in afterCreate
	afterCreate(slackResponse, server) {
		if (slackResponse.workspaces?.length) return;

		const workspaces = server.createList('slack-workspace', 2);

		workspaces.forEach((workspace) => {
			const whitelistChannels = server.createList('channel-group', 2);
			const notifications = server.createList('slack-notification', 1);
			workspace.customize_url = "/dummy-customize-url"; // dummy customize URL for testing.
			workspace.feature_configs = [
				{
					name: 'virtual_agent',
					configs: {
						whitelisted_groups: whitelistChannels,
						notifications: notifications[0],
						mandate_business_rules: true,
						virtual_agent: true
					}
				},
				{
					name: 'collaborate',
					configs: {
						enabled: true,
						allow_channel_creation: true
					}
				}
			];
		});

		slackResponse.workspaces = workspaces;
	}
});
