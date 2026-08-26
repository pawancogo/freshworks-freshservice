import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Modifier | autofocus', function(hooks) {
  setupRenderingTest(hooks);

  test('check if focuses properly with no selector', async function(assert) {
		await render(hbs`
			<div>
				<input id="one"/>
				<input {{autofocus}} id="two"/>
			</div>
    `);

    assert.equal(document.activeElement.getAttribute('id'), 'two');
  });

  test('check if focuses properly with default selector', async function(assert) {
		await render(hbs`
			<div {{autofocus}}>
				<input id="one" disabled={{true}}/>
				<input id="two"/>
			</div>
    `);

    assert.equal(document.activeElement.getAttribute('id'), 'two');
  });

  test('check if focuses properly with custom selector', async function(assert) {
		await render(hbs`
			<div {{autofocus '#two'}}>
				<input id="one"/>
				<input id="two"/>
			</div>
    `);

    assert.equal(document.activeElement.getAttribute('id'), 'two');
  });
});
