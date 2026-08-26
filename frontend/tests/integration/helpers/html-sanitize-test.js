import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Helper | html-sanitize', function(hooks) {
  setupRenderingTest(hooks);

  test('Should sanitize all html content', async function(assert) {
    this.set('inputValue', '<b>hello</b>');
    await render(hbs`{{html-sanitize inputValue noTags=true}}`);
    assert.equal(this.element.textContent.trim(), 'hello');
  });

  test('Should sanitize html content', async function(assert) {
    this.set('inputValue', '<img src=x onerror=alert(1)/>');
    await render(hbs`{{html-sanitize inputValue}}`);
    assert.equal(this.element.textContent.trim(), '<img src="x">');
  });
});
