import { module, test } from 'qunit';
import { set } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { fillIn, render,waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
module('Integration | Component | module-workloads/manage-assignment-slider/edit-assignment/ticket-form', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
	setupFroalaEditor(hooks);

  hooks.beforeEach(function () {
    set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload({ 'ticket_form_fields': [{ id: '120', name: 'description', label: 'Description',choices:[] }] });
  });

  test('it renders ticket form', async function (assert) {
    this.set('assignment', { entityName: 'ticket' });
    this.set('modelSchema', {
      agentId: '41',
      humanDisplayId: 'INC-8',
      displayId: 8,
      description: "Incident form",
			get:()=>{}
    });
    this.set('onUpdate', () => {
    });
    this.set('isDisabled', () => { return false});
    this.set('applyBusinessRules', () => { });
    this.set('brFormFields', []);
    this.set('agentOptions', []);
    await render(hbs`
      <ModuleWorkloads::ManageAssignmentSlider::EditAssignment::TicketForm @agentKey="agentId" @assignment={{this.assignment}} @onUpdate={{this.onUpdate}}
        @modelSchema={{this.modelSchema}} @isDisabled={{this.isDisabled}} @brFormFields={{this.brFormFields}}
        @agentOptions={{this.agentOptions}} @applyBusinessRules={{this.applyBusinessRules}}>
      </ModuleWorkloads::ManageAssignmentSlider::EditAssignment::TicketForm>
    `);
    let editForDisplayId = this.element.querySelector('[data-test-id="wlm-edit-heading"]');
    let entityUrl = (editForDisplayId.href).includes('a/tickets/8');
    assert.equal(editForDisplayId.innerText, '#INC-8', 'Display Id matches');
    assert.ok(entityUrl, 'Entity link matches');
    await waitFor('.fr-element.fr-view', { timeout: 1000 });
    await fillIn('.fr-element.fr-view', 'updated description');
    assert.equal(this.element.querySelector('.fr-element.fr-view').innerText, 'updated description', 'Description updated');
  });
});
