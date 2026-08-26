import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { translationsData } from 'freshservice/mirage/constants/translations';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ServicebotInstallPage from 'freshservice/tests/pages/components/admin/servicebot/install-page';

/** Test bundle has no gchat overview strings; without these, intl renders `t:key:(...)` placeholders. */
const GCHAT_OVERVIEW_INTL = {
	fs: {
		gchat: {
			important_info_text:
				'<h4 class="note-title">NOTE</h4><ul class="info-list"><li class="info-list-item">Make sure your organization has a Google Workspace account with Google Chat enabled.</li><li class="info-list-item">Sign in using a Freshservice admin account to complete the setup.</li>{mspNote}</ul>',
			msp_note: 'Freddy AI agent is not supported in MSP mode',
		},
	},
};

module('Integration | Component | admin/servicebot/gchat/overview', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks, { ...translationsData, ...GCHAT_OVERVIEW_INTL });

	hooks.beforeEach(function () {
		stubCurrentAccount({
			subscription: { subscription_plan: 'Enterprise' },
			isSingleWsMode: false,
			currentWorkspaceId: 1,
		});
		this.model = { virtual_agent_with_esm: true };
	});

	test('it should render key-features', async function (assert) {
		await render(hbs`<Admin::Servicebot::Gchat::Overview @model={{this.model}} />`);

		assert.ok(ServicebotInstallPage.keyFeatures.isVisible, 'should render key features');
	});

	test('it includes MSP note in info banner when MSP without ESM virtual agent', async function (assert) {
		stubCurrentAccount({
			subscription: { subscription_plan: 'Enterprise' },
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			features: ['msp_plugin'],
		});
		this.model = { virtual_agent_with_esm: false };

		await render(hbs`<Admin::Servicebot::Gchat::Overview @model={{this.model}} />`);

		assert
			.dom('.large-info-banner')
			.includesText(
				this.intl.t('fs.gchat.msp_note'),
				'inline message includes gchat MSP note when isMspMode'
			);
	});

	test('it omits MSP note when ESM virtual agent is enabled even with MSP plugin', async function (assert) {
		stubCurrentAccount({
			subscription: { subscription_plan: 'Enterprise' },
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			features: ['msp_plugin'],
		});
		this.model = { virtual_agent_with_esm: true };

		await render(hbs`<Admin::Servicebot::Gchat::Overview @model={{this.model}} />`);

		assert
			.dom('.large-info-banner')
			.doesNotContainText(this.intl.t('fs.gchat.msp_note'));
	});
});
