import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import settingsPageData from 'freshservice/mirage/fixtures/service_bot/settings-page';
import { A } from '@ember/array';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import FeatureUpgrade from 'freshservice/tests/pages/components/admin/servicebot/feature-upgrade';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Integration | Component | admin/servicebot/additional-configs/feature-upgrade', function(hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);
    setupMirage(hooks);

	function renderComponent(){
		return render(hbs`
            <div id='subconfig-meta-virtual_agent'></div>
            <Admin::Servicebot::AdditionalConfigs::FeatureUpgrade
              @model = {{this.model}}
              @wrapperName = "virtual_agent"
              @apiMapping = {{this.APIMapping}}
          />
		`)
	}
   const STUB_ACCOUNT = {
        subscription: {
            subscription_plan: 'Enterprise'
        },
        temp_features: ['mee_legacy_va_migrate']
    }

    hooks.beforeEach(function(){
		this.model = A(settingsPageData).findBy('name', 'msteams');
		this.intl = this.owner.lookup('service:intl');
    stubCurrentAccount(STUB_ACCOUNT);
    this.currentAccount = this.owner.lookup('service:current-account');
    this.APIMapping = {
      api: 'msteams'
    }
    this.apiData = this.model.feature_configs.find(config => config.name === 'virtual_agent').configs;
    this.apiData.legacy_va_customer = true;
	})

  test('Should show the upgrade Advance VA only to the legacy VA customer and opt for Advanced VA is false with feature enable account', async function(assert) {
    await renderComponent();
	  assert.ok(FeatureUpgrade.upgradeCard.isVisible, 'upgrade Advance VA container should visible initially');
  });

  test( 'Should show the downgrad Advance VA only to the legacy VA customer and opt for Advanced VA is true with feature enable account', async function(assert) {
    this.apiData.opt_for_advance_va = true;
    await renderComponent();
	  assert.ok(FeatureUpgrade.downgradeCard.isVisible, 'add channels modal should not be visible initially');
  });

  test('Should upgrade to the advanced VA successfully and see the success popup', async function(assert) {
    this.apiData.opt_for_advance_va = false;

    await renderComponent();
    await FeatureUpgrade.updateButton.click();

    assert.ok(FeatureUpgrade.vaUpgradeSuccessModal.isVisible);
  });

  test('Should see the success popup with Add channels button if the account doesn`t have the channels', async function(assert) {
    this.apiData.opt_for_advance_va = false;

    await renderComponent();
    await FeatureUpgrade.updateButton.click();

    assert.ok(FeatureUpgrade.vaUpgradeSuccessModal.isVisible);
    assert.ok(FeatureUpgrade.sumbitButton.isVisible,  'should see the submit button');
    assert.equal(FeatureUpgrade.vaUpgradeSuccessDesc.text, this.intl.t('fs.servicebot.advanced_va.add_channels_desc'), 'should see the add channels description');
  });

  test('Should not see the success popup with Add channels button if the account has the channels', async function(assert) {
    this.apiData.opt_for_advance_va = false;
    this.apiData.whitelisted_groups = [{id: '1'}];

    await renderComponent();
    await FeatureUpgrade.updateButton.click();

    assert.ok(FeatureUpgrade.vaUpgradeSuccessModal.isVisible);
    assert.notOk(FeatureUpgrade.sumbitButton.isVisible, 'should not see the submit button');
    assert.equal(FeatureUpgrade.vaUpgradeSuccessDesc.text, this.intl.t('fs.servicebot.advanced_va.success_desc'),   'should see the success popup description');
  });

  test('Should get error message if i get 500 from the backend', async function(assert) {
    const dangerFlash = spyFlashMessage('danger');
    this.apiData.opt_for_advance_va = false;
    this.server.put('/api/_/msteams', {}, 500);

    await renderComponent();
    await FeatureUpgrade.updateButton.click();

    assert.ok(dangerFlash.calledOnce, 'should flash message on update channels');
  });

  test('Should downgrade from the advanced VA and see the confirmation popup', async function(assert) {
    this.apiData.opt_for_advance_va = true;
    await renderComponent();
    await (FeatureUpgrade.downgradeButton.click());
    assert.ok(FeatureUpgrade.vaDowngradeConfirmationModal.isVisible);
  });

  test('Should downgrade from the advanced VA successfully', async function(assert) {
    const successFlash = spyFlashMessage('success');
    this.apiData.opt_for_advance_va = true;

    await renderComponent();
    await FeatureUpgrade.downgradeButton.click();
    await FeatureUpgrade.sumbitButton.click();
    assert.ok(successFlash.calledOnce, 'should flash message on update channels');
  });

});
