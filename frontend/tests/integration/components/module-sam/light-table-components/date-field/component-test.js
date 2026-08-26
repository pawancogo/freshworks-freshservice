import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';

const INPUT_DATE = '2019-12-05T20:12:49+05:30';
const RESULT_DATE = 'Thu, 05 Dec 2019';

module('Integration | Component | module-sam | light-table-components | date-field', function(hooks) {
	setupRenderingTest(hooks);

	test('it should render dash content when there is no data', async function(assert) {
		await render(hbs`<ModuleSam::LightTableComponents::dateField/>`);

		assert.equal(this.element.textContent.trim(), '-');
	});

	skip('it should display date with proper format when value is passed', async function(assert) {
		this.set('value', INPUT_DATE);

		await render(hbs`<ModuleSam::LightTableComponents::dateField
                        @value={{this.value}}/>
                `);

		assert.equal(this.element.textContent.trim(), RESULT_DATE);
	});

});
