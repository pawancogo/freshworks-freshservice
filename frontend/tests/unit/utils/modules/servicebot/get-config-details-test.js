import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { getFeatureConfig, CONFIG_DATA } from 'freshservice/utils/modules/servicebot/get-config-details';
import { SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING } from 'freshservice/constants/admin/servicebot/slack';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Unit | utils | modules/servicebot | get-config-details', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			subscription: { subscription_plan: 'Enterprise' },
			chatAiAgentStudioEnabled: true,
			virtualAgentEnabled: true,
			features: [],
			temp_features: [],
			hasFeature() {
				return false;
			},
			hasTempFeature() {
				return false;
			}
		});
		this.intl = this.owner.lookup('service:intl');
		this.currentAccount = this.owner.lookup('service:current-account');
	});

	test('getFeatureConfig keeps collaborate in plan when AI Agent Studio is enabled', function (assert) {
		const slackConfig = CONFIG_DATA.slack(this.intl, this.currentAccount);
		const configData = { ...slackConfig.collaborate };
		const plan = 'Enterprise';
		const planFeaturesForGating = SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING[plan];

		assert.ok(
			planFeaturesForGating.includes('virtual_agent'),
			'Enterprise plan includes virtual_agent when AI Agent Studio is enabled'
		);
		const apiData = {
			workspaces: [
				{
					id: 'ws-1',
					feature_configs: [{ name: 'collaborate', configs: {} }]
				}
			]
		};

		const result = getFeatureConfig({
			apiData,
			appType: 'slack',
			plan,
			configData,
			workspaceId: 'ws-1',
			currentAccount: this.currentAccount
		});

		assert.strictEqual(result.name, 'collaborate');
		assert.ok(planFeaturesForGating.includes('collaborate'));
		assert.notEqual(
			result.renderComponentPath,
			'admin/servicebot/msteams/plan-tags',
			'collaborate is in plan features, so plan upgrade path is not applied'
		);
	});

	test('getFeatureConfig keeps virtual_agent in plan when AI Agent Studio is enabled', function (assert) {
		const plan = 'Enterprise';
		const planFeaturesForGating = SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING[plan];

		assert.ok(
			planFeaturesForGating.includes('virtual_agent'),
			'Enterprise plan includes virtual_agent for slack when AI Agent Studio is enabled'
		);

		const slackConfig = CONFIG_DATA.slack(this.intl, this.currentAccount);
		const configData = { ...slackConfig.virtual_agent };
		const apiData = {
			workspaces: [
				{
					id: 'ws-1',
					feature_configs: [{ name: 'virtual_agent', configs: { virtual_agent: true } }]
				}
			]
		};

		const result = getFeatureConfig({
			apiData,
			appType: 'slack',
			plan,
			configData,
			workspaceId: 'ws-1',
			currentAccount: this.currentAccount
		});

		assert.strictEqual(result.name, 'virtual_agent');
		assert.notEqual(
			result.renderComponentPath,
			'admin/servicebot/msteams/plan-tags',
			'virtual_agent is in plan list, so plan upgrade path is not applied'
		);
	});
});
