import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import colorLabel from 'freshservice/tests/pages/components/ui-components/color-label';

module('Integration | Component | color-label', function (hooks) {
	setupRenderingTest(hooks);

	test('it renders and displays color and label correctly', async function (assert) {

		this.set('option', { name: 'Red', color: 'red' });

		// Render the component
		await render(hbs`<UiComponents::ColorLabel @option={{this.option}} @class="custom-class" />`);

		assert.equal(colorLabel.textLabel, 'Red', 'The label text is correct');

		assert.equal(colorLabel.colorLabel.backgroundColor, 'background-color: red;', 'The background color is correct');
		
		assert.ok(colorLabel.class.includes('custom-class'), 'The custom class is applied');
  });
});