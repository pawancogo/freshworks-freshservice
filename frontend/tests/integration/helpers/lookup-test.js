import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';

module('Integration | Helper | lookup', function(hooks) {
setupRenderingTest(hooks);
  test('it returns the value for an existing key', async function(assert) {
    this.set('map', { foo: 'bar', baz: 42 });
    this.set('key', 'foo');
    await render(hbs`{{lookup this.map this.key}}`);
    assert.dom(this.element).hasText('bar');
  });

  test('it returns the value for an existing key with special char', async function(assert) {
    this.set('map', { 'foo.name': 'bar', baz: 42 });
    this.set('key', 'foo.name');
    await render(hbs`{{lookup this.map this.key}}`);
    assert.dom(this.element).hasText('bar');
  });

  test('it returns undefined for a missing key', async function(assert) {
    this.set('map', { foo: 'bar' });
    this.set('key', 'missing');
    await render(hbs`{{lookup this.map this.key}}`);
    assert.dom(this.element).hasText('');
  });

  test('it returns undefined if map is undefined', async function(assert) {
    this.set('map', undefined);
    this.set('key', 'foo');
    await render(hbs`{{lookup this.map this.key}}`);
    assert.dom(this.element).hasText('');
  });

  test('it returns undefined if map is null', async function(assert) {
    this.set('map', null);
    this.set('key', 'foo');
    await render(hbs`{{lookup this.map this.key}}`);
    assert.dom(this.element).hasText('');
  });

  test('it returns undefined if key is undefined', async function(assert) {
    this.set('map', { foo: 'bar' });
    this.set('key', undefined);
    await render(hbs`{{lookup this.map this.key}}`);
    assert.dom(this.element).hasText('');
  });

  test('it returns undefined if key is null', async function(assert) {
    this.set('map', { foo: 'bar' });
    this.set('key', null);
    await render(hbs`{{lookup this.map this.key}}`);
    assert.dom(this.element).hasText('');
  });
});
