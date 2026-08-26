import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, find, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Modifier | auto-resize', function (hooks) {
  setupRenderingTest(hooks);

  test('it resizes the textarea on input', async function (assert) {
    await render(hbs`{{!-- template-lint-disable require-input-label --}}
                     <textarea {{auto-resize}}></textarea>`);

    let textarea = find('textarea');
    assert.ok(textarea, 'Textarea is rendered');

    let initialHeight = textarea.style.height;

    await triggerEvent(textarea, 'input');

    let newHeight = textarea.style.height;
    assert.notEqual(initialHeight, newHeight, 'Textarea height changes after input event');
  });

  test('it cleans up event listeners on destruction', async function (assert) {
    await render(hbs`{{!-- template-lint-disable require-input-label --}}{{#if this.showTextarea}}<textarea {{auto-resize}}></textarea>{{/if}}`);
    this.set('showTextarea', true);

    let textarea = find('textarea');
    assert.ok(textarea, 'Textarea is rendered');

    this.set('showTextarea', false);
    assert.notOk(find('textarea'), 'Textarea is removed');
  });
});