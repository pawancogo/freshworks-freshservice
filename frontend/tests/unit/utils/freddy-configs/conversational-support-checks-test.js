import { module, test } from 'qunit';
import {
	formatChannelLabels,
	getPartialAiAgentDeployment,
	isAgentDeployedOnAllChannels,
	isGchatEnabled,
	isStudioAgentDeployedOnSupportPortal
} from 'freshservice/utils/freddy-configs/conversational-support-checks';

const GCHAT_TEMP_FEATURES = ['conversational_support_in_gchat_channel', 'exai_gchat_integration_exception'];

const mockAccount = (tempFeatures = []) => ({
	hasTempFeature: (flag) => tempFeatures.includes(flag)
});

module('Unit | utils | freddy-configs/conversational-support-checks', function () {
	test('isGchatEnabled returns true only when both gchat temp features are on', function (assert) {
		assert.false(isGchatEnabled(mockAccount()));
		assert.false(isGchatEnabled(mockAccount(['conversational_support_in_gchat_channel'])));
		assert.true(isGchatEnabled(mockAccount(GCHAT_TEMP_FEATURES)));
	});

	test('isStudioAgentDeployedOnSupportPortal returns true when support_portal is deployed', function (assert) {
		assert.true(isStudioAgentDeployedOnSupportPortal({
			ai_agent_deployed_channels: { support_portal: true }
		}));
		assert.false(isStudioAgentDeployedOnSupportPortal({
			ai_agent_deployed_channels: { support_portal: false }
		}));
		assert.false(isStudioAgentDeployedOnSupportPortal({}));
	});

	test('isAgentDeployedOnAllChannels returns false when ai_agent_deployed_channels is missing', function (assert) {
		assert.false(isAgentDeployedOnAllChannels({}, mockAccount()));
	});

	test('isAgentDeployedOnAllChannels returns true when slack and msteams are deployed and gchat flags are off', function (assert) {
		assert.true(isAgentDeployedOnAllChannels({
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: false }
		}, mockAccount()));
	});

	test('isAgentDeployedOnAllChannels returns false when gchat flags are on and gchat is not deployed', function (assert) {
		assert.false(isAgentDeployedOnAllChannels({
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: false }
		}, mockAccount(GCHAT_TEMP_FEATURES)));
	});

	test('isAgentDeployedOnAllChannels returns true when gchat flags are on and all three channels are deployed', function (assert) {
		assert.true(isAgentDeployedOnAllChannels({
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: true }
		}, mockAccount(GCHAT_TEMP_FEATURES)));
	});

	test('isAgentDeployedOnAllChannels returns false when slack is not deployed', function (assert) {
		assert.false(isAgentDeployedOnAllChannels({
			ai_agent_deployed_channels: { slack: false, msteams: true, gchat: true }
		}, mockAccount(GCHAT_TEMP_FEATURES)));
	});

	test('getPartialAiAgentDeployment returns null when no channels are deployed', function (assert) {
		assert.strictEqual(getPartialAiAgentDeployment({
			ai_agent_deployed_channels: { slack: false, msteams: false, gchat: false }
		}, mockAccount(GCHAT_TEMP_FEATURES)), null);
	});

	test('getPartialAiAgentDeployment returns null when all relevant channels are deployed', function (assert) {
		assert.strictEqual(getPartialAiAgentDeployment({
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: true }
		}, mockAccount(GCHAT_TEMP_FEATURES)), null);

		assert.strictEqual(getPartialAiAgentDeployment({
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: false }
		}, mockAccount()), null);
	});

	test('getPartialAiAgentDeployment returns deployed and enabled keys for partial deployment', function (assert) {
		assert.deepEqual(getPartialAiAgentDeployment({
			ai_agent_deployed_channels: { slack: true, msteams: false, gchat: false }
		}, mockAccount(GCHAT_TEMP_FEATURES)), {
			channelsWithStudioAgent: ['slack'],
			channelsWithClassicAgent: ['msteams', 'gchat']
		});

		assert.deepEqual(getPartialAiAgentDeployment({
			ai_agent_deployed_channels: { slack: false, msteams: true, gchat: true }
		}, mockAccount(GCHAT_TEMP_FEATURES)), {
			channelsWithStudioAgent: ['msteams', 'gchat'],
			channelsWithClassicAgent: ['slack']
		});
	});

	test('getPartialAiAgentDeployment ignores gchat when gchat flags are off', function (assert) {
		assert.deepEqual(getPartialAiAgentDeployment({
			ai_agent_deployed_channels: { slack: true, msteams: false, gchat: true }
		}, mockAccount()), {
			channelsWithStudioAgent: ['slack'],
			channelsWithClassicAgent: ['msteams']
		});
	});

	test('formatChannelLabels joins channel names using localized list strings', function (assert) {
		const strings = {
			'fs.common.slack': 'Slack',
			'fs.common.ms_teams': 'Microsoft Teams',
			'fs.common.gchat': 'GChat',
			'freddy_configs.ai_studio_channel_list_two': '{first} and {second}',
			'freddy_configs.ai_studio_channel_list_three': '{first}, {second} and {third}'
		};
		const translate = (key, params = {}) => {
			let value = strings[key];

			Object.keys(params).forEach((paramKey) => {
				value = value.replace(`{${paramKey}}`, params[paramKey]);
			});

			return value;
		};

		assert.strictEqual(formatChannelLabels(['slack'], translate), 'Slack');
		assert.strictEqual(
			formatChannelLabels(['msteams', 'gchat'], translate),
			'Microsoft Teams and GChat'
		);
		assert.strictEqual(
			formatChannelLabels(['slack', 'msteams', 'gchat'], translate),
			'Slack, Microsoft Teams and GChat'
		);
	});
});
