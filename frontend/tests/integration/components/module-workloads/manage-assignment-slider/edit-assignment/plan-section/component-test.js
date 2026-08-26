import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { set } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | module-workloads/manage-assignment-slider/edit-assignment/plan-section', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    set(this, 'store', this.owner.lookup('service:store'));
    this.store.pushPayload({
      agents: [{ id: 41, time_zone: 'Chennai' }]
    });
		this.server.loadFixtures('tickets');
  });
  test('it renders plan section', async function(assert) {
    this.set('onUpdate', () => {
    });
    this.set('assignment', { entityName: 'task', isEditable: true });
    this.set('isDisabled', () => { });
    this.set('applyBusinessRules', () => { });
    this.set('brFormFields', []);
    this.set('agentOptions', []);
    this.set('formFields', [
      { name: 'planned_start_date', choices: [] },
      { name: 'planned_end_date', choices: [] },
      { name: 'planned_effort', choices: [] }
    ]);
    this.set('modelSchema', {
      agentId: '41',
      humanDisplayId: 'TSK-8',
      id: 8,
			get:()=>{ return '41'},
      taskableType: 'tickets',
      taskableDisplayId: 12,
      description: "Task form",
      plannedStartDate:'2022-05-22T18:30:00.000Z',
      plannedEndDate:'',
      plannedEffort: '1hr 20m'
    });
    await render(hbs`
    <FormFor
        data-test-id    = "wlm-edit-assignments-form"
        @object         = {{this.modelSchema}} @update = {{this.onUpdate}} as |f|>
     <ModuleWorkloads::ManageAssignmentSlider::EditAssignment::PlanSection
        @f={{f}}
        @onUpdate={{this.onUpdate}}
        @planProperties={{this.planProperties}}
				@assignment={{this.assignment}}
        @entityName={{this.assignment.entityName}}
        @isEditable={{this.assignment.isEditable}}
        @isDisabled={{this.isDisabled}}
        @applyBusinessRules={{this.applyBusinessRules}}
        @formFields={{this.formFields}}
        @zoneOffset="Chennai"
				@agentKey="agentId"
        @modelSchema={{this.modelSchema}}
      />
    </FormFor>`);
    let dateBannerMessage = this.element.querySelectorAll('[data-test-id="wlm-edit-banner-date"]');
    let timezoneOffset = this.element.querySelector('[data-test-id="wlm-edit-zoneOffset"]');
    assert.equal(timezoneOffset.innerText, 'Chennai', 'Agent timezone matched');
    assert.equal(dateBannerMessage[0].innerText, '05-23-2022, 12:00 AM', 'Timezone converted')
    assert.equal(dateBannerMessage[1].innerText, this.intl.t('fs.common.not_set'), 'No date set flow');
    let toggleSwitch = this.element.querySelector('[data-test-id="data-test-manage-assignment-user-timezone"]');
    await click(toggleSwitch.children[0]);
    assert.equal(toggleSwitch.children[0].checked, false, 'Timezone switch disabled');
  });
});
