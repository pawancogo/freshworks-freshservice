import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Integration | Component | admin/servicebot/gchat/how-to-install', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			subscription: { subscription_plan: 'Enterprise' },
			isSingleWsMode: false,
			currentWorkspaceId: 1,
		});
	});

	test('renders install steps container and virtual agent label (default)', async function (assert) {
		await render(hbs`<Admin::Servicebot::Gchat::HowToInstall />`);

		assert.dom('[data-test-id="how-to-install-container"]').exists();

		const virtualAgent = this.intl.t(
			`fs.servicebot.${
				this.owner.lookup('service:current-account').hasTempFeature('mee_legacy_va_migrate')
					? 'freddy_ai_agent'
					: 'virtual_agent'
			}`
		);
		assert
			.dom('[data-test-id="how-to-install-container"]')
			.includesText(virtualAgent, 'how-to-install content interpolates virtual agent label');
	});

	test('uses Freddy AI agent label when mee_legacy_va_migrate temp feature is on', async function (assert) {
		stubCurrentAccount({
			subscription: { subscription_plan: 'Enterprise' },
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['mee_legacy_va_migrate'],
		});

		await render(hbs`<Admin::Servicebot::Gchat::HowToInstall />`);

		const virtualAgent = this.intl.t('fs.servicebot.freddy_ai_agent');
		assert
			.dom('[data-test-id="how-to-install-container"]')
			.includesText(virtualAgent, 'uses Freddy label when legacy VA migrate THP is enabled');
	});
});
