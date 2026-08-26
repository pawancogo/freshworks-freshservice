import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';


module('Integration | Component | module-ams/list/table-components/asset-cell/asset-link', function(hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function() {
    stubCurrentAccount({ isD42Enabled: false });
  });

  test('it renders asset name as link to services.show when D42 is disabled', async function(assert) {
    this.set('asset', { id: 123, name: 'Asset One' });
    await render(hbs`
      <ModuleAms::List::TableComponents::AssetCell::AssetLink @asset={{this.asset}} />
    `);
    const link = this.element.querySelector('a.asset-link');
    assert.ok(link, 'Asset link exists');
    assert.ok(link.getAttribute('href').includes('/services/123'), 'Links to services.show route');
    assert.dom('a.asset-link').hasText('Asset One');
  });

  test('it renders asset name as external link when D42 is enabled', async function(assert) {
    stubCurrentAccount({ isD42Enabled: true });
    this.set('asset', { id: 456, name: 'Asset Two' });
    await render(hbs`
      <ModuleAms::List::TableComponents::AssetCell::AssetLink @asset={{this.asset}} />
    `);
    assert.dom('a.asset-link').hasAttribute('href', '/itam/core/businessservice/456/', 'Links to D42 external URL');
    assert.dom('a.asset-link').hasText('Asset Two');
  });

  test('it disables tooltip if enableTooltip is false', async function(assert) {
    this.set('asset', { id: 789, name: 'Asset Three' });
    await render(hbs`
      <ModuleAms::List::TableComponents::AssetCell::AssetLink @asset={{this.asset}} @enableTooltip={{false}} />
    `);
    assert.dom('[data-test-tippy-tooltip]').doesNotExist('Tooltip is disabled');
  });
});
