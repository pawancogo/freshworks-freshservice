import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { A } from '@ember/array';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { FREDDY_CONFIGS } from 'freshservice/constants/admin/freddy-configs';

function vaSummarizeSubConfig(configs) {
	const virtualAgentPanel = configs.find((c) => c.name === 'virtual_agent');
	return virtualAgentPanel.subConfigs.find((s) => s.name === 'va_summarize');
}

function findSimilarIncidentSuggesterSubConfig(freddyConfigPanels) {
	const copilotSection = freddyConfigPanels.find((panel) => panel.name === 'copilot');
	return copilotSection.subConfigs.find(
		(subConfig) => subConfig.name === 'similar_incident_suggester'
	);
}

module('Unit | constants | admin/freddy-configs', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			features: A(['virtual_agent', 'skill_based_routing']),
			temp_features: A([]),
			hasFreddyInsightFeatureEnabled: true,
			skipFreddyAddonCheck: true,
			accountData: { freddy_configs: {} },
			hasFreddyConfig: () => true,
			subscription: {
				subscription_plan: 'Enterprise'
			}
		});
		this.intl = this.owner.lookup('service:intl');
		this.currentAccount = this.owner.lookup('service:current-account');
	});

	test('va_summarize uses conversational_support copy when gchat bot temp features are off', function (assert) {
		const configs = FREDDY_CONFIGS(this.intl, this.currentAccount);
		const sub = vaSummarizeSubConfig(configs);
		const virtualAgent = this.intl.t(
			`fs.servicebot.${
				this.currentAccount.hasTempFeature('mee_legacy_va_migrate') ? 'freddy_ai_agent' : 'virtual_agent'
			}`
		);
		assert.strictEqual(sub.title, this.intl.t('freddy_configs.conversational_support'));
		assert.strictEqual(
			sub.description,
			this.intl.t('freddy_configs.conversational_support_desc', { virtualAgent })
		);
	});

	test('va_summarize uses bots_conversational_support copy when both gchat temp features are on', function (assert) {
		this.currentAccount.temp_features.pushObjects([
			'conversational_support_in_gchat_channel',
			'exai_gchat_integration_exception'
		]);
		const configs = FREDDY_CONFIGS(this.intl, this.currentAccount);
		const sub = vaSummarizeSubConfig(configs);
		assert.strictEqual(sub.title, this.intl.t('freddy_configs.bots_conversational_support'));
		assert.strictEqual(sub.description, this.intl.t('freddy_configs.bots_conversational_support_desc'));
	});

	test('va_summarize keeps conversational_support copy when only conversational_support_in_gchat_channel is on', function (assert) {
		this.currentAccount.temp_features.pushObject('conversational_support_in_gchat_channel');
		const configs = FREDDY_CONFIGS(this.intl, this.currentAccount);
		const sub = vaSummarizeSubConfig(configs);
		assert.strictEqual(sub.title, this.intl.t('freddy_configs.conversational_support'));
	});

	test('va_summarize keeps conversational_support copy when only exai_gchat_integration_exception is on', function (assert) {
		this.currentAccount.temp_features.pushObject('exai_gchat_integration_exception');
		const configs = FREDDY_CONFIGS(this.intl, this.currentAccount);
		const sub = vaSummarizeSubConfig(configs);
		assert.strictEqual(sub.title, this.intl.t('freddy_configs.conversational_support'));
	});

	test('similar_incident_suggester showProcessingBadge uses freddyConfigsApiData and account', function (assert) {
		this.currentAccount.isFreddyCopilotEnabled = true;
		this.currentAccount.temp_features.pushObject('ai_copilot_sts_geo_slider');

		this.currentAccount.hasFreddyConfig = (key) => (key === 'geo_limitation_consent' ? false : true);

		let freddyConfigPanels = FREDDY_CONFIGS(this.intl, this.currentAccount, {
			sts_onboarded: false,
			similar_incident_suggester: true,
		});
		let similarIncidentSuggesterRow = findSimilarIncidentSuggesterSubConfig(freddyConfigPanels);
		assert.false(
			similarIncidentSuggesterRow.configOptions.showProcessingBadge,
			'no badge without geo_limitation_consent',
		);

		this.currentAccount.hasFreddyConfig = () => true;

		freddyConfigPanels = FREDDY_CONFIGS(this.intl, this.currentAccount, {
			sts_onboarded: false,
			similar_incident_suggester: true,
		});
		similarIncidentSuggesterRow = findSimilarIncidentSuggesterSubConfig(freddyConfigPanels);
		assert.true(similarIncidentSuggesterRow.configOptions.showProcessingBadge);

		freddyConfigPanels = FREDDY_CONFIGS(this.intl, this.currentAccount, {
			sts_onboarded: true,
			similar_incident_suggester: true,
		});
		similarIncidentSuggesterRow = findSimilarIncidentSuggesterSubConfig(freddyConfigPanels);
		assert.false(similarIncidentSuggesterRow.configOptions.showProcessingBadge);
	});
});
