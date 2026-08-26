import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';

import hbs from 'htmlbars-inline-precompile';

import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | module-sam | light-table-components | formated-cell', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it should render dash content when there is no data', async function(assert) {
		await render(hbs`<ModuleSam::LightTableComponents::formatedCell/>`);

		assert.equal(this.element.textContent.trim(), '-');
	});

	test('it should display the content when value is present', async function(assert) {
		this.set('value', 'freshservice');

		await render(hbs`<ModuleSam::LightTableComponents::formatedCell
                        @value={{this.value}}/>
                `);

		assert.equal(this.element.textContent.trim(), 'freshservice');
	});

	test('it should display the translated value when isTranslate is passed as true', async function(assert) {
		this.set('value', 'last_modified');

		this.set('column', {
			isTranslate: true,
			translationPath: 'fs.common'
		});

		await render(hbs`<ModuleSam::LightTableComponents::formatedCell
                        @value  = {{this.value}}
                        @column = {{column}}/>
                `);

		assert.equal(this.element.textContent.trim(), this.intl.t('fs.common.last_modified'));
	});

});
