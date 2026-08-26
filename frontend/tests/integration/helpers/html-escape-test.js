import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Helper | html-escape', function(hooks) {
  setupRenderingTest(hooks);

  test('Should escape html content', async function(assert) {
    this.set('inputValue', '<img src=x onerror=alert(document.cookie)>');

    await render(hbs`{{html-escape inputValue}}`);

    assert.equal(this.element.textContent.trim(), '&lt;img src&#x3D;x onerror&#x3D;alert(document.cookie)&gt;');
  });
});
