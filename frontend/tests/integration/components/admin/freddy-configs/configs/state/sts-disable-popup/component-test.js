import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { StubReactComponent } from 'freshservice/tests/lib/react-mfe-test-utils';

module('Integration | Component | admin/freddy-configs/configs/state/sts-disable-popup', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({ overrideAccountAttribute: () => {} });
		this.currentAccount = this.owner.lookup('service:current-account');
		this.sinon = getSinonContext();
		this.set('popupOpen', true);
		this.set('setPopupOpen', (v) => this.set('popupOpen', v));
		this.set('setToggleState', this.sinon.spy());
		this.set('updateConfig', { perform: this.sinon.stub().resolves() });
	});

	module('with React MFE stubbed', function (hooks) {
		hooks.beforeEach(function () {
			this.reactStub = new StubReactComponent();
		});

		hooks.afterEach(function () {
			this.reactStub.restore();
		});

		test('it mounts RenderReactComponent at the copilot-disable-popup host', async function (assert) {
			await render(hbs`
				<Admin::FreddyConfigs::Configs::State::StsDisablePopup
					@open={{this.popupOpen}}
					@setPopupOpen={{this.setPopupOpen}}
					@setToggleState={{this.setToggleState}}
					@updateConfig={{this.updateConfig}}
				/>
			`);

			assert
				.dom('#copilot-disable-popup[data-test-id="react-content-wrapper"]')
				.exists('host id matches REACT_COMPONENTS_MAP.copilotDisablePopup');
			const props = this.reactStub.capturedProps;
			assert.ok(props?.onOpenChange, 'MFE receives onOpenChange (dismiss / close uses false)');
			assert.ok(props?.onProceed, 'MFE receives onProceed');
			assert.notOk(props?.onCancel, 'onCancel is not passed; dismiss is onOpenChange(false)');
		});

		test('onOpenChange(false) dismiss without disable restores toggle and similar_incident_suggester_enabled', async function (assert) {
			const overrideStub = this.sinon.stub(this.currentAccount, 'overrideAccountAttribute');

			await render(hbs`
				<Admin::FreddyConfigs::Configs::State::StsDisablePopup
					@open={{this.popupOpen}}
					@setPopupOpen={{this.setPopupOpen}}
					@setToggleState={{this.setToggleState}}
					@updateConfig={{this.updateConfig}}
				/>
			`);

			const props = this.reactStub.capturedProps;
			assert.ok(props, 'MFE received props from RenderReactComponent');
			props.onOpenChange(false);

			assert.false(this.popupOpen, 'setPopupOpen(false) closes the popup');
			assert.true(this.setToggleState.calledOnceWith(true), 'dismiss sets STS toggle on via setToggleState(true)');
			assert.deepEqual(overrideStub.args, [['similar_incident_suggester_enabled', true]]);
		});

		test('onProceed from React turns similar incident suggester off and closes', async function (assert) {
			const overrideStub = this.sinon.stub(this.currentAccount, 'overrideAccountAttribute');

			await render(hbs`
				<Admin::FreddyConfigs::Configs::State::StsDisablePopup
					@open={{this.popupOpen}}
					@setPopupOpen={{this.setPopupOpen}}
					@setToggleState={{this.setToggleState}}
					@updateConfig={{this.updateConfig}}
				/>
			`);

			const props = this.reactStub.capturedProps;
			assert.ok(props, 'MFE received props from RenderReactComponent');
			props.onProceed();

			assert.deepEqual(overrideStub.args, [['similar_incident_suggester_enabled', false]]);
			assert.true(this.setToggleState.calledOnceWith(false), 'toggle reflects disabled');
			assert.false(this.popupOpen, 'popup closes');
			assert.false(this.setToggleState.calledWith(true), 'proceed does not restore toggle to on');
		});
	});
});
