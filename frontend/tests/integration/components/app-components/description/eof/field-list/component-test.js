import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { employeeOffboardingData } from 'freshservice/mirage/constants/module-tickets/eob-eof-description';

// Add all the field types
const eofData = JSON.parse(JSON.stringify(employeeOffboardingData));
let fieldData = eofData.field_data;
let attachField = fieldData.find(f => f.name === 'cf_attch_field');
eofData.asset_data.common_fields = [...eofData.asset_data.common_fields, ...fieldData];
// Create multiple attachments
while(attachField?.value?.length < 6) {
	attachField.value.push(attachField.value[0]);
}

module('Integration | Component | app-components | description | eof | field-list', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.employeeOffboardingData = eofData;
		this.intl = this.owner.lookup('service:intl');
	});

	test('Display the EOF Asset fields mapped to the ticket', async function(assert) {
		await render(hbs`
			<div class="module-details-description-wrapper">
				<div class="eof-wrapper">
					<AppComponents::Description::Eof::FieldList
						@entityData = {{this.employeeOffboardingData.asset_data}}
						@type       = "asset"
					/>
				</div>
			</div>`);
		assert.dom('[data-test-id="section-title"]').hasText(this.intl.t('fs.tickets.details.offboarding.asset_section_title'));
		assert.dom('[data-test-id="entity-info"]').exists({count : 2 }, '2 asset info sections are displayed');
		await click('[data-test-id="entity-fields"]:last-child [data-test-id="cf_attch_field"] button.btn-link');
		assert.dom('[data-test-id="entity-fields"]:last-child [data-test-id="cf_attch_field"] .list-file-item').exists({count : 6}, '6 attachments are displayed');
		await click('[data-test-id="entity-fields"]:last-child [data-test-id="cf_attch_field"] button.btn-link');
		assert.dom('[data-test-id="entity-fields"]:last-child [data-test-id="cf_attch_field"] .list-file-item').exists({count : 3}, '3 attachments are displayed');
	});

	test('Display the EOF Software fields mapped to the ticket', async function(assert) {
		await render(hbs`
			<div class="module-details-description-wrapper">
				<div class="eof-wrapper">
					<AppComponents::Description::Eof::FieldList
						@entityData = {{this.employeeOffboardingData.software_data}}
						@type       = "software"
					/>
				</div>
			</div>`);
		assert.dom('[data-test-id="section-title"]').hasText(this.intl.t('fs.tickets.details.offboarding.software_section_title'));
		assert.dom('[data-test-id="entity-info"]').exists({count : 3}, '3 software info sections are displayed');
	});

});
