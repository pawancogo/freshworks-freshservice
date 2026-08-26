import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';

import hbs from 'htmlbars-inline-precompile';

module('Integration | Component | module-sam | light-table-components | link', function(hooks) {
	setupRenderingTest(hooks);

	test('it should render dash content when there is no data', async function(assert) {
		await render(hbs`<ModuleSam::LightTableComponents::Link/>`);

		assert.equal(this.element.textContent.trim(), '-');
	});

	test('it should render the value', async function(assert) {
		this.set('value', '123');

		// Stubbing the actions
		this.set('cellClick', () => {});
		this.set('tableActions', { cellClick: this.cellClick });

		await render(hbs`<ModuleSam::LightTableComponents::Link
                        @value={{this.value}}
                        @tableActions={{tableActions}}/>
                `);

		assert.equal(this.element.textContent.trim(), '123');
	});
});
