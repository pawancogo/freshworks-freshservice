import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';

import { setupTranslations } from 'freshservice/tests/lib/intl';

const DRAFT_STATUS_ID = 1;

module('Integration | Component | module-sam | light-table-components | license-status ', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it should render dash content when there is no data', async function(assert) {
		await render(hbs`<ModuleSam::LightTableComponents::licenseStatus/>`);

		assert.equal(this.element.textContent.trim(), '-');
	});

	test('it should display the the license status from translation when proper status id is passed', async function(assert) {
		this.set('value', DRAFT_STATUS_ID);

		await render(hbs`<ModuleSam::LightTableComponents::licenseStatus
                        @value={{this.value}}/>
                `);

		assert.equal(this.element.textContent.trim(), this.intl.t('fs.applications.detail.license.table.draft'));
	});

});
