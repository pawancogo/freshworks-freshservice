import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { render } from '@ember/test-helpers';
import { module, test } from 'qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupRenderingTest } from 'ember-qunit';

module('Integration | Component | module-workloads/manage-assignment-slider/date-banner', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload({
			agents: [{ id: 41, time_zone: 'Chennai', timeZone: 'Chennai' }]
		});
	})

	test('it renders date banner', async function (assert) {
		this.set('modelSchema', {
			agentId: '41',
			humanDisplayId: 'CHN-8',
			plannedStartDate: '2022-05-22T18:30:00.000Z',
			plannedEndDate: '',
			displayId: 8,
			get:()=>{ return '41'},
			description: "change form"
		});
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::DateBanner @modelSchema={{this.modelSchema}} @fieldName="planned_start_date"
  @entityName="change" @agentKey="agentId" />`);
		let dateElementText = this.element.querySelector('[data-test-id="wlm-edit-banner-date"]').
			innerText;
		assert.equal(dateElementText, '05-23-2022, 12:00 AM', 'Timezone converted date');
		await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::DateBanner @modelSchema={{this.modelSchema}} @fieldName="planned_end_date"
  @entityName="change" @agentKey="agentId" />`);
		let notSetElementText = this.element.querySelector('[data-test-id="wlm-edit-banner-date"]').innerText;
		assert.equal(notSetElementText, this.intl.t('fs.common.not_set'), 'Not set date')
		assert.ok('Converted and rendered dates');
	});
});
