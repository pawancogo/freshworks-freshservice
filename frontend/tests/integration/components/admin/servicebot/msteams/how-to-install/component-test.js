import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import MSteams from 'freshservice/tests/pages/components/admin/servicebot/msteams';

module('Integration | Component | admin/servicebot/msteams/how-to-install', function(hooks) {
  setupRenderingTest(hooks);

  test('it should render how-to-install component', async function(assert) {
    await render(hbs`<Admin::Servicebot::Msteams::HowToInstall />`);
    assert.ok(MSteams.installPage.isHowToInstallTabVisible, 'should render how-to-install content');
  });
});
