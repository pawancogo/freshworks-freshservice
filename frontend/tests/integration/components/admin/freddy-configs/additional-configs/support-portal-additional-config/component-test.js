import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ConfigsPage from 'freshservice/tests/pages/components/admin/freddy-configs';
import AiAgentRolloutBannerPage from 'freshservice/tests/pages/components/admin/freddy-configs/ai-agent-rollout-banner';

const SUPPORT_PORTAL_TRANSLATIONS = {
	freddy_configs: {
		ai_studio_support_portal_conflict:
			'An AI agent in AI Agent Studio is already deployed on support portal. Only one agent can be deployed per channel at a time.'
	}
};

module('Integration | Component | admin/freddy-configs/additional-configs/support-portal-additional-config', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks, SUPPORT_PORTAL_TRANSLATIONS);

	hooks.beforeEach(function () {
		this.freddyConfigsData = this.owner.lookup('service:freddy-configs-data');
		this.freddyConfigsData.apiData = {};
	});

	test('it renders AI Agent Studio conflict message when support portal has a studio agent', async function (assert) {
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { support_portal: true }
		};

		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::SupportPortalAdditionalConfig />`);

		assert.ok(
			ConfigsPage.additionalConfigs.isSupportPortalAiAgentConflictMessageVisible,
			'conflict message is shown when support portal has an AI Studio agent'
		);
		assert.strictEqual(
			ConfigsPage.additionalConfigs.supportPortalAiAgentConflictMessageText,
			'An AI agent in AI Agent Studio is already deployed on support portal. Only one agent can be deployed per channel at a time.'
		);
		assert.notOk(
			AiAgentRolloutBannerPage.banner.isVisible,
			'rollout banner is hidden when Studio conflict is shown'
		);
	});

	test('it renders rollout banner when there is no Studio conflict and portal is in testing mode', async function (assert) {
		stubCurrentAccount({
			virtual_agent_portal_enabled_enabled: true,
			portalTestingConfig: {
				testing_mode: true,
				enabled: true,
				testing_group: {
					users: [{ id: 1, name: 'User 1' }],
					start_date: '2023-11-15T00:00:00Z'
				}
			}
		});
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { support_portal: false }
		};

		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::SupportPortalAdditionalConfig />`);

		assert.notOk(
			ConfigsPage.additionalConfigs.isSupportPortalAiAgentConflictMessageVisible,
			'conflict message is hidden when support portal has no AI Studio agent'
		);
		assert.ok(
			AiAgentRolloutBannerPage.banner.isVisible,
			'rollout banner is shown when there is no Studio conflict'
		);
	});

	test('it does not render AI Agent Studio conflict message when support portal has no studio agent', async function (assert) {
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { support_portal: false }
		};

		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::SupportPortalAdditionalConfig />`);

		assert.notOk(
			ConfigsPage.additionalConfigs.isSupportPortalAiAgentConflictMessageVisible,
			'conflict message is hidden when support portal has no AI Studio agent'
		);
	});
});
