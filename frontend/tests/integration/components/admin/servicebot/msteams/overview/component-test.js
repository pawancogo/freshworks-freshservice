import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import ServicebotInstallPage from 'freshservice/tests/pages/components/admin/servicebot/install-page';

module('Integration | Component | admin/servicebot/msteams/overview', function(hooks) {
  setupRenderingTest(hooks);

  test('it should render key-features', async function(assert) {
		this.model = {};
    await render(hbs`<Admin::Servicebot::Msteams::Overview @model={{this.model}}/>`);
    assert.ok(ServicebotInstallPage.keyFeatures.isVisible, 'should render key features');
  });
});
