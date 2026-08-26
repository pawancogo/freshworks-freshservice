import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | ui-components/link-to-pjax', function(hooks) {
  setupRenderingTest(hooks);

  test('Should render LinkToPjax without models', async function(assert) {
    await render(hbs`<UiComponents::LinkToPjax @transitionTo={{hash name="purchase_orders"}}>PO</UiComponents::LinkToPjax>`);
    assert.equal(document.querySelectorAll('a[data-pjax]').length, 1);
  });

  test('Should render LinkToPjax with single model', async function(assert) {
    await render(hbs`<UiComponents::LinkToPjax @transitionTo={{hash name="solutions.index.all_articles" models="all_articles"}}>KB Index</UiComponents::LinkToPjax>`);
    assert.equal(document.querySelectorAll('a[data-pjax]').length, 1);
  });

  test('Should render LinkToPjax with two models', async function(assert) {
    await render(hbs`<UiComponents::LinkToPjax @transitionTo={{hash name="solutions.index.categories.folders" models=(array 1 2)}}>Folder</UiComponents::LinkToPjax>`);
    assert.equal(document.querySelectorAll('a[data-pjax]').length, 1);
  });
});
