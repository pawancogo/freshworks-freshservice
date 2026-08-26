import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { set } from '@ember/object';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import workspace from "freshservice/utils/workspace";
import escalationPolicy from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/escalation-policy';

// Render helper function
async function renderComponent() {
    await render(hbs`
      <Admin::Itom::OncallSchedules::EscalationPolicies @schedule={{this.model}} />
    `);
}

const TEST_USER = { privileges: ["manage_schedules"] };

const ESM_TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

module('Integration | Component | admin/itom/oncall-schedules/escalation-policies', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function () {
    stubCurrentUser(TEST_USER);
    stubCurrentAccount(ESM_TEST_ACCOUNT)
    this.store = this.owner.lookup('service:store');
    set(this, 'sinon', getSinonContext());
    this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
    this.server.get("/api/_/oncall/ws/:ws_id/schedules/:id/escalation-policies", (schema, request) => {
      if(request.params.id === '2') return [];
      return {
        escalation_policies: schema.db.escalationPolicies,
        meta: {
          total_items: schema.db.escalationPolicies.length
        }
      };
    });
  });

  //1. Basic render test
  test('should renders create button and basic card with escalation policy details', async function(assert) {
    const schedule = await this.store.createRecord('schedule', 1);
    set(this, 'model', schedule);
    this.server.createList('escalation-policy', 3);
    await renderComponent();

    assert.ok(escalationPolicy.createButton, "Create escalation policy button is visible");
    assert.equal(escalationPolicy.detailCard, 3, "All 3 ep cards are visible");
  });

  //2.Catch block
  test('should renders catch block if response is not proper', async function(assert) {
    let schedule = await this.store.createRecord('schedule', {id: 2});
    const errorFlash = spyFlashMessage('danger');
    set(this, 'model', schedule);

    await renderComponent();
    assert.ok(errorFlash.calledOnce);
  });

  //3.Toggle status
  test('should toggle the ep status on toggle icon click', async function(assert) {
    this.server.put('/api/_/oncall/ws/:ws_id/schedules/:id/escalation-policies/:policyId', () => null);
    let schedule = await this.store.createRecord('schedule', 1);
    this.server.createList('escalation-policy', 4, {status: 'ACTIVE'});
    set(this, 'model', schedule);
    await renderComponent();
    let toggleSwitch = this.element.querySelector('[data-test-id="ep-status-toggle"]');

    await click(toggleSwitch.children[0]);
    assert.equal(toggleSwitch.children[0].checked, false, 'Escalation policy status is inactive');

    await click(toggleSwitch.children[0]);
    assert.equal(toggleSwitch.children[0].checked, true, 'Escalation policy status is active');
  });

  // 4.Delete escalation policy
  test('should delete the ep when clicked on delete and confirmation', async function(assert) {
    this.server.delete('/api/_/oncall/ws/:ws_id/schedules/:id/escalation-policies/:policyId', {}, 204);
    let schedule = await this.store.createRecord('schedule', 1);
    this.server.createList('escalation-policy', 2);

    set(this, 'model', schedule);
    await renderComponent();
    await escalationPolicy.moreActionBtn();

    assert.ok(escalationPolicy.isDeleteEpBtnVisible, "Delete escalation policy button is visible");

    await escalationPolicy.clickDeleteEpBtn();
    assert.equal(escalationPolicy.dltConfirmModal, this.intl.t('fs.oncall_schedule.ep.delete_modal.title'), "Delete confirmation modal is visible");

    await escalationPolicy.dltConfirmBtn();
    assert.equal(escalationPolicy.detailCard, 1, "Escalation policy is deleted");
  });

  // 5.Reordering of policies
  test('Should perform reordering of escalation policies and save reordered positions', async function (assert) {
    this.server.put("/api/_/oncall/ws/:ws_id/schedules/:id/escalation-policies/reorder", () => new Response(204, {}, {}));
    let schedule = await this.store.createRecord('schedule', 1);
    this.server.createList('escalation-policy', 5);
    set(this, 'model', schedule);
    await renderComponent();
    const indexPolicyText = escalationPolicy.reordering.list.objectAt(0).text;

    await escalationPolicy.reordering.lib.sort(0, 3, false);

    assert.equal(escalationPolicy.reordering.lib.items().count, 5, "All the 5 ep are present after reorder");
    assert.notEqual(escalationPolicy.reordering.list.objectAt(0).text, indexPolicyText, "The first object is reordered");
    assert.equal(escalationPolicy.reordering.list.objectAt(3).text, indexPolicyText, "The first object is in the 4th place after reoder");
  });

  // 6.Create button should be disabled when escalation policies length is equal to 40
  test('Should disable create if escalation policies length is equal to 40', async function (assert) {
    const schedule = await this.store.createRecord('schedule', 1);
    set(this, 'model', schedule);
    this.server.createList('escalation-policy', 75);
    await renderComponent();

    assert.ok(escalationPolicy.createButtonDisabled, 'Create escalation policy button is disabled');
  });
});
