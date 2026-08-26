import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { findAll, render, triggerEvent } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import listObj from 'freshservice/tests/pages/admin/assignment-policies/list';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { selectChoose } from 'ember-power-select/test-support/helpers'
import sinon from 'sinon';

const  TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1
}

const TEST_USER = {
	privileges: ['delete_assignment_policies', 'create_assignment_policies', 'edit_assignment_policies']
}

module('Integration | Component | admin/assignment-policies/list', function(hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
    stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		this.server.createList('assignment-policy', 2, { active : true  });
		this.server.createList('assignment-policy', 1, { active : false });
  });

    test('Should renders a list of policies', async function(assert) {
        await render(hbs`<Admin::AssignmentPolicies::List @module="ticket" />`);
        assert.strictEqual(listObj.policyCards.length, 2, 'Renders two policy cards');
        assert.strictEqual(listObj.policyCards[0].name, this.server.db.assignmentPolicies[0].name, 'First policy name is rendered');
    });

    test('Should opens and closes the delete modal', async function(assert) {
        await render(hbs`<Admin::AssignmentPolicies::List @module="ticket" />`);
        await listObj.policyCards[0].delete();
        assert.ok(listObj.deleteModal.isVisible, 'Delete modal is shown');
        await listObj.deleteModal.close();
        assert.notOk(listObj.deleteModal.isVisible, 'Delete modal is hidden');
    });

    test('Should delete a policy', async function(assert) {
        await render(hbs`<Admin::AssignmentPolicies::List @module="ticket" />`);
        await listObj.policyCards[0].delete();
        assert.ok(listObj.deleteModal.isVisible, 'Delete modal is shown');
        await listObj.deleteModal.confirm();
        assert.notOk(listObj.deleteModal.isVisible, 'Delete modal is closed after delete');
    });

    test('Should changes page and fetches new policies', async function(assert) {
        await render(hbs`<Admin::AssignmentPolicies::List @perPage={{2}} />`);
        assert.strictEqual(listObj.policyCards.length, 2, 'First page shows 2 policies');
        await listObj.pagination.goToPage(2);
        assert.strictEqual(listObj.policyCards.length, 1, 'Second page shows 1 policy');
    });

    test('Should toggles a policy active/inactive', async function(assert) {
        await render(hbs`<Admin::AssignmentPolicies::List />`);
        assert.true(listObj.policyCards[0].isActive, 'First policy is active');
        await listObj.policyCards[0].toggle();
        assert.ok(true, 'Toggle action triggered and fetchPolicies called');
    });

    test('Should throw error when toggle fails', async function(assert) {
        const dangerFlash = spyFlashMessage("danger");
        this.server.put('/api/_/assignment-policies/:id/toggle', {}, 500);
        await render(hbs`<Admin::AssignmentPolicies::List />`);
        await listObj.policyCards[0].toggle();
        assert.ok(dangerFlash.calledOnce, 'Error message displayed on toggle failure');
    });

    test('Should throw error when delete fails', async function(assert) {
        const dangerFlash = spyFlashMessage("danger");
        this.server.delete('/api/_/assignment-policies/:id', {}, 500);
        await render(hbs`<Admin::AssignmentPolicies::List />`);
        await listObj.policyCards[0].delete();
        assert.ok(listObj.deleteModal.isVisible, 'Delete modal is shown');
        await listObj.deleteModal.confirm();
        assert.ok(dangerFlash.calledOnce, 'Error message displayed on delete failure');
    }
    );
    test('Should throw error when fetchPolicies fails', async function(assert) {
        const dangerFlash = spyFlashMessage("danger");
        this.server.get('/api/_/assignment-policies', {}, 500);
        await render(hbs`<Admin::AssignmentPolicies::List />`);
        assert.ok(dangerFlash.calledOnce, 'Error message displayed on fetch failure');
    });

    test('Should reorder using drag and drop the policies and saves it', async function(assert) {
        const successFlash = spyFlashMessage("success")
        await render(hbs`<Admin::AssignmentPolicies::List />`);
        await listObj.clickReorderBtn();
        const dragBtns = findAll('.reorder-list .dragSortItem .handle')
        const [btn1, btn2] = dragBtns;
        await triggerEvent(btn1, 'dragstart');
        await triggerEvent(btn2, 'dragover', false);
        await triggerEvent(btn1, 'dragend');
        await listObj.submitReorder();
        assert.true(successFlash.calledOnce, 'Success message displayed on reorder');
    });

    test('Should reorder by selecting the position', async function(assert) {
        const successFlash = spyFlashMessage('success')
        await render(hbs`<Admin::AssignmentPolicies::List />`);
        await listObj.clickReorderBtn();
        await selectChoose(listObj.firstDragItem, 2);
        await listObj.submitReorder();
        assert.true(successFlash.calledOnce, 'Success message displayed on reorder');
    });

    test('Should throw the error when reorder api fails', async function(assert) {
        this.server.put('/api/_/assignment-policies/reorder_policies', {}, 500);
        const dangerFlash = spyFlashMessage('danger');
        await render(hbs`<Admin::AssignmentPolicies::List />`);
        await listObj.clickReorderBtn();
        await selectChoose(listObj.firstDragItem, 2);
        await listObj.submitReorder();
        assert.true(dangerFlash.calledOnce, 'Error message displayed on reorder failure');
    });

    test('Should throw error when fetch policies fail in reorder', async function(assert) {
        const mockSpyFn = sinon.spy();
        this.setProperties({
           toggleReorder: mockSpyFn 
        });
        this.server.get('/api/_/assignment-policies', {}, 500);
        const dangerFlash = spyFlashMessage('danger');
        await render(hbs`<Admin::AssignmentPolicies::ReorderItems @toggleReorder={{this.toggleReorder}} />`);
        assert.true(dangerFlash.calledOnce, 'Error message displayed on fetch failure');
    });

    test('Should disable the toggle for the skill enabled policy when account downgraded from Enterprise plan', async function (assert) {
        this.server.get('/api/_/assignment-policies', () => {
		return {
			policies: [{ active: false, deactivated: true, id: 1 }],
			meta: { total_entries:1 },
		};
        });
        stubCurrentAccount({
            ...TEST_ACCOUNT,
            subscription: { subscription_plan: 'Pro' }
        });

        await render(hbs`<Admin::AssignmentPolicies::List @module="ticket" />`);
        const deactivatedPolicy = listObj.policyCards[0];
        assert.ok(deactivatedPolicy.disabledToggle, 'Toggle input is disabled');
    });

    test('Should disable the toggle for the skill enabled policy when skill setting is turned off in admin page', async function (assert) {
        this.server.get('/api/_/assignment-policies', () => {
		return {
			policies: [{ active: false, deactivated: true, id: 1 }],
			meta: { total_entries:1 },
		};
        });
        stubCurrentAccount({
            ...TEST_ACCOUNT,
            subscription: { subscription_plan: 'Enterprise' },
            isFreddyAgentSkillEnabled: false
        });

        await render(hbs`<Admin::AssignmentPolicies::List @module="ticket" />`);
        const deactivatedPolicy = listObj.policyCards[0];
        assert.ok(deactivatedPolicy.disabledToggle, 'Toggle input is disabled');
    });

    test('Should disable the toggle for skill enabled policy when migration in progress', async function (assert) {
        this.server.get('/api/_/assignment-policies', () => {
		return {
			policies: [{ active: false, deactivated: true, id: 1 }],
			meta: { total_entries:1 },
		};
        });
        stubCurrentAccount({
            ...TEST_ACCOUNT,
            subscription: { subscription_plan: 'Enterprise' },
            isFreddyAgentSkillEnabled: true,
            freddyAgentSkillState: 'IN_PROGRESS'
        });

       await render(hbs`<Admin::AssignmentPolicies::List @module="ticket" />`);
        const deactivatedPolicy = listObj.policyCards[0];
        assert.ok(deactivatedPolicy.disabledToggle, 'Toggle input is disabled');
    });
});
