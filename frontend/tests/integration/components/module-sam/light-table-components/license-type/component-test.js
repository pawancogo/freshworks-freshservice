import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';

import { setupTranslations } from 'freshservice/tests/lib/intl';

const OPEN_SOURCE_ID = 1;

module('Integration | Component | module-sam | light-table-components | license-type ', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it should render dash content when there is no data', async function(assert) {
		await render(hbs`<ModuleSam::LightTableComponents::licenseType/>`);

		assert.equal(this.element.textContent.trim(), '-');
	});

	test('it should display the the license type from translation when proper license type id is passed', async function(assert) {
		this.set('value', OPEN_SOURCE_ID);

		await render(hbs`<ModuleSam::LightTableComponents::licenseType
                        @value={{this.value}}/>
                `);

		assert.equal(this.element.textContent.trim(), this.intl.t('fs.applications.detail.license.table.open_source'));
	});

});
