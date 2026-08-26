import WorkloadSliderPage from 'freshservice/tests/pages/components/module-workloads/sliders';

import { hbs } from 'ember-cli-htmlbars';
import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Integration | Component | module-workloads/manage-assignment-slider/edit-assignment/details-section', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
	setupTranslations(hooks);

  hooks.beforeEach(async function () {
    stubCurrentAccount();
  });

  test('it renders details section', async function(assert) {
    this.set('onUpdate', () => { });
    this.set('assignment', { entityName: 'change', isEditable: true });
    this.set('isDisabled', () => { });
    this.set('applyBusinessRules', () => { });
    this.set('brFormFields', []);
    this.set('agentOptions', [{ id:17, value :'Agent One'}]);
    this.set('formFields', [
      { name: 'planned_start_date', choices: [] },
      { name: 'planned_end_date', choices: [] },
      { name: 'planned_effort', choices: [] }
    ]);
    this.set('modelSchema', {
      agentId: '17',
      humanDisplayId: 'TSK-8',
      id: 8,
			get:()=>{},
      taskableType: 'tickets',
      taskableDisplayId: '1',
      description: "Task form",
      plannedStartDate:'2022-05-22T18:30:00.000Z',
      plannedEndDate:'',
      plannedEffort: '1hr 20m'
    });
    await render(hbs`
    <FormFor
        data-test-id    = "wlm-edit-assignments-form"
        @object         = {{this.modelSchema}} @update = {{this.onUpdate}} as |f|>
     <ModuleWorkloads::ManageAssignmentSlider::EditAssignment::DetailsSection
        @f={{f}}
        @onUpdate={{this.onUpdate}}
				@brFormFields={{this.brFormFields}}
				@agentOptions={{this.agentOptions}}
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
		let agentDetailSection = this.element.querySelector('[data-test-field-name="agentId"]');
    assert.equal(agentDetailSection.querySelector('.ember-power-select-selected-item').innerText,this.agentOptions[0].value,'Agent details rendered');
  });

  test('show group choice from bussiness rules choices', async function(assert) {
    this.set('onUpdate', () => { });
    this.set('assignment', { entityName: 'change', isEditable: true });
    this.set('isDisabled', () => { });
    this.set('applyBusinessRules', () => { });
    this.set('brFormFields', [{ name: 'group_id', getChoices: [{id: 1, value: 'BR Group 1'}, {id: 2, value: 'BR Group 2'}]}]);
    this.set('agentOptions', [{ id:17, value :'Agent One'}]);
    this.set('formFields', [
      { name: 'planned_start_date', choices: [] },
      { name: 'planned_end_date', choices: [] },
      { name: 'planned_effort', choices: [] }
    ]);
    this.set('modelSchema', {
      agentId: '17',
      humanDisplayId: 'CHN-123',
      id: 123,
			get:()=>{},
      description: "Change-123 in the tests",
      plannedStartDate:'2022-05-22T18:30:00.000Z',
      plannedEndDate:'',
      plannedEffort: '1hr 20m'
    });
    await render(hbs`
    <FormFor
        data-test-id    = "wlm-edit-assignments-form"
        @object         = {{this.modelSchema}} @update = {{this.onUpdate}} as |f|>
     <ModuleWorkloads::ManageAssignmentSlider::EditAssignment::DetailsSection
        @f={{f}}
        @onUpdate={{this.onUpdate}}
				@brFormFields={{this.brFormFields}}
				@agentOptions={{this.agentOptions}}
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
    await WorkloadSliderPage.editForm.group.openDropdown();
		assert.equal(WorkloadSliderPage.editForm.group.allGroups.length, 3 ,'3 groups options should be listed, 2 groups from BR rule, 1 is for reset group');
    assert.equal(WorkloadSliderPage.editForm.group.allGroups[0].value, '...' ,'group value should ... to reset/empty the group choice at 1st position');
    assert.equal(WorkloadSliderPage.editForm.group.allGroups[1].value, 'BR Group 1' ,'group value should "BR Group 1" at 2nd position');
    assert.equal(WorkloadSliderPage.editForm.group.allGroups[2].value, 'BR Group 2' ,'group value should "BR Group 2" at 3rd position');
  });
});
