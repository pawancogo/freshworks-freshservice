import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { A } from '@ember/array';
import ServicebotInstallPage from 'freshservice/tests/pages/components/admin/servicebot/install-page';
import settingsPageData from 'freshservice/mirage/fixtures/service_bot/settings-page';
import mspSettingsPageData from 'freshservice/mirage/fixtures/msp/service_bot/settings-page';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | admin/servicebot/slack/overview', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function() {
    this.model = A(settingsPageData).findBy('name', 'slack');

  });
  
  test('it should render key-features', async function(assert) {
    this.model.virtual_agent_with_esm = false;
    await render(hbs`<Admin::Servicebot::Slack::Overview @model = {{this.model}}/>`);
    assert.ok(ServicebotInstallPage.keyFeatures.isVisible, 'should render key features');
  });

  test('MSP_ENV: it should render key-features', async function(assert) {
    this.model = A(mspSettingsPageData).findBy('name', 'slack');
    await render(hbs`<Admin::Servicebot::Slack::Overview @model = {{this.model}}/>`);
    assert.ok(ServicebotInstallPage.keyFeatures.isVisible, 'should render key features');
  })
});
