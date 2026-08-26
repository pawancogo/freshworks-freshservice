const CHANNEL_NAME_KEYS = {
	slack: 'fs.common.slack',
	msteams: 'fs.common.ms_teams',
	gchat: 'fs.common.gchat'
};

const CHANNEL_LIST_KEYS = {
	two: 'freddy_configs.ai_studio_channel_list_two',
	three: 'freddy_configs.ai_studio_channel_list_three'
};

const isGchatEnabled = (currentAccount) => Boolean(
	currentAccount?.hasTempFeature('conversational_support_in_gchat_channel') &&
	currentAccount?.hasTempFeature('exai_gchat_integration_exception')
);

const getRelevantChannelKeys = (currentAccount) => (
	isGchatEnabled(currentAccount) ? ['slack', 'msteams', 'gchat'] : ['slack', 'msteams']
);

const formatChannelLabels = (channelKeys, translate) => {
	const labels = channelKeys.map((key) => translate(CHANNEL_NAME_KEYS[key]));

	if (labels.length === 1) {
		return labels[0];
	}

	if (labels.length === 2) {
		return translate(CHANNEL_LIST_KEYS.two, { first: labels[0], second: labels[1] });
	}

	return translate(CHANNEL_LIST_KEYS.three, { first: labels[0], second: labels[1], third: labels[2] });
};

const getPartialAiAgentDeployment = (freddyConfigsApiData = {}, currentAccount) => {
	const channels = freddyConfigsApiData?.ai_agent_deployed_channels;
	if (!channels) {
		return null;
	}

	const relevantChannelKeys = getRelevantChannelKeys(currentAccount);
	const channelsWithStudioAgent = relevantChannelKeys.filter((key) => channels[key]);
	const channelsWithClassicAgent = relevantChannelKeys.filter((key) => !channels[key]);

	if (channelsWithStudioAgent.length === 0 || channelsWithStudioAgent.length === relevantChannelKeys.length) {
		return null;
	}

	return { channelsWithStudioAgent, channelsWithClassicAgent };
};

const isStudioAgentDeployedOnSupportPortal = (freddyConfigsApiData = {}) => (
	Boolean(freddyConfigsApiData?.ai_agent_deployed_channels?.support_portal)
);

const isAgentDeployedOnAllChannels = (freddyConfigsApiData = {}, currentAccount) => {
	const channels = freddyConfigsApiData.ai_agent_deployed_channels;
	if (!channels) {
		return false;
	}

	if (isGchatEnabled(currentAccount)) {
		return Boolean(channels.slack && channels.msteams && channels.gchat);
	}

	return Boolean(channels.slack && channels.msteams);
};

export {
	CHANNEL_NAME_KEYS,
	formatChannelLabels,
	getPartialAiAgentDeployment,
	getRelevantChannelKeys,
	isAgentDeployedOnAllChannels,
	isGchatEnabled,
	isStudioAgentDeployedOnSupportPortal
};
