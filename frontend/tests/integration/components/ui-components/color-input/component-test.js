import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, fillIn } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | ui-components/color-input', function(hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function() {
    this.set('onChange', () => {});
    this.set('onInput', () => {});
  })

  test('it renders', async function(assert) {
    await render(hbs`
      <UiComponents::ColorInput
        @value="#abcdef"
        @onChange={{this.onChange}} 
        @onInput={{this.onInput}}
      />
    `);
    assert.dom('[data-test-id="color-input-wrapper"]').hasAttribute('style', 'background: #abcdef');
    assert.dom('[data-test-id="color-input-wrapper"]').doesNotHaveClass('transparent');
  });

  test('should add transparent class and no style for transparent color', async function(assert) {
    await render(hbs`
      <UiComponents::ColorInput
        @value="#00000000"
        @onChange={{this.onChange}} 
        @onInput={{this.onInput}}
      />
    `);
    assert.dom('[data-test-id="color-input-wrapper"]').doesNotHaveAttribute('style');
    assert.dom('[data-test-id="color-input-wrapper"]').hasClass('transparent');
  });

  test('should change color and trigger external action on input', async function(assert) {
    this.set('onInput', event => {
      assert.equal(event.target.value, '#111111');
    });

    await render(hbs`
      <UiComponents::ColorInput
        @value="#00000000"
        @onChange={{this.onChange}} 
        @onInput={{this.onInput}}
      />
    `); 
    await fillIn('input[type="color"]', '#111111');
    assert.dom('[data-test-id="color-input-wrapper"]').hasAttribute('style', 'background: #111111');
  });
});
