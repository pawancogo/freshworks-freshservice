import { module, test } from 'qunit';
import { A } from '@ember/array';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { StubReactComponent } from 'freshservice/tests/lib/react-mfe-test-utils';
import { SIMILAR_TICKET_SUGGESTER_LEARN_MORE_URL } from 'freshservice/constants/freddy-ai';

module('Integration | Component | admin/freddy-configs/additional-configs/sts-consent-banner', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			overrideAccountAttribute: () => {},
			isFreddyCopilotEnabled: true,
			isSimilarIncidentSuggesterEnabled: true,
			accountData: { freddy_configs: {} },
			temp_features: A(['ai_copilot_sts_geo_slider']),
		});
		this.currentAccount = this.owner.lookup('service:current-account');
		this.sinon = getSinonContext();
	});

	test('it renders banner content and external learn-more link', async function (assert) {
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::StsConsentBanner />`);

		assert.dom('[data-test-id="similar-ticket-suggester-banner"]').exists('banner is rendered');
		assert.dom('[data-test-id="beta-tag"]').exists('new tag is rendered');
		assert.dom('.similar-ticket-suggester-banner .btn.btn-primary').exists('get-it button is rendered');
		assert.dom('.learn-more-link').hasAttribute(
			'href',
			SIMILAR_TICKET_SUGGESTER_LEARN_MORE_URL,
			'learn more link points to docs'
		);
		assert.dom('.learn-more-link').hasAttribute('target', '_blank', 'learn more opens in new tab');
	});

	test('it invokes onBannerMounted via did-insert callback', async function (assert) {
		const onBannerMounted = this.sinon.spy();
		this.set('onBannerMounted', onBannerMounted);

		await render(hbs`
			<Admin::FreddyConfigs::AdditionalConfigs::StsConsentBanner
				@onBannerMounted={{this.onBannerMounted}}
			/>
		`);

		assert.true(onBannerMounted.calledOnce, 'onBannerMounted callback is invoked once');
	});

	module('with React MFE stubbed', function (hooks) {
		hooks.beforeEach(function () {
			this.reactStub = new StubReactComponent();
		});

		hooks.afterEach(function () {
			this.reactStub.restore();
		});

		test('it opens popup on get-it and applies account overrides on proceed', async function (assert) {
			const overrideSpy = this.sinon.stub(this.currentAccount, 'overrideAccountAttribute');

			await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::StsConsentBanner />`);
			await click('.similar-ticket-suggester-banner .btn.btn-primary');

			const props = this.reactStub.capturedProps;
			assert.ok(props, 'react props are captured after popup opens');
			assert.true(props.open, 'popup is opened');

			props.onProceed();
			await settled();

			assert.deepEqual(
				overrideSpy.args,
				[
					['similar_incident_suggester_enabled', true],
					['geo_limitation_consent', true],
				],
				'proceed updates both account attributes'
			);
		});
	});
});
