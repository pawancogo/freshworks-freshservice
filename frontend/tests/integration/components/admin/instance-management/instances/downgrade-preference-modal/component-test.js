import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import IM from 'freshservice/tests/pages/components/admin/instance-management';

const ESM_TEST_USER = {
	isPlayGod: true,
	privileges: ['admin_tasks'],
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};
const ESM_TEST_ACCOUNT = {
	features: ['instance_management_enable'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

module('Integration | Component | admin/instance-management/instances/downgrade-preference-modal', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubRouter();

		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload(workspaceListData);
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		this.router = this.owner.lookup('service:router');

		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
		this.server.loadFixtures('users');

		// here we are assuming that we have purchased 2 add-ons, so the maximum sandbox limit is 3 including the one free sandbox.
		// (this value utilized in -> endpoints/instance-management/cloned-instances.js)
		this.server.sandbox_clone_limit = 3;
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.owner.destroy("service:current-user");
		this.sinon.restore();
	});

	async function renderComponent() {
		const prodAccount = this.server.create('cloned-instance', 'asProd');
		this.server.create('cloned-instance');
		this.server.createList('cloned-instance', 2, 'asScheduledForDeletion');

		// set the current account as the prod account
		this.currentAccount.id = prodAccount.cloned_account.id;

		await render(hbs`<Admin::InstanceManagement @currentTab="index"/>`);
		await IM.SANDBOX.INLINE_MESSAGE.changePreferenceButton.click();
	}

	test('Should render the modal with initial selection', async function(assert) {
		await renderComponent.call(this);

		assert.ok(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.isVisible, 'downgrade preference modal should be displayed');
		assert.equal(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.length, 3, '3 sandboxes should be shown');
		assert.equal(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.selected.length, 2, '2 sandboxes should be selected');

		assert.notOk(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(0).isSelected, 'sandbox 1 should NOT selected');
		assert.ok(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(1).isSelected, 'sandbox 2 should be selected, since this scheduled');
		assert.ok(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(2).isSelected, 'sandbox 3 should be selected, since this scheduled');

		assert.ok(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.submitButton.isDisabled, 'submit should be disabled until any selection change');
		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.submitButton.click();
		assert.ok(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.isVisible, 'without selection change, submit should NOT close the modal');
	});

	test('Validations while change the selections', async function(assert) {
		await renderComponent.call(this);

		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(0).toggle();``
		assert.equal(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.selected.length, 3, 'now 3 sandboxes should be selected');
		assert.ok(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.hasErrorMessage, 'error message should be shown, since the valid selection is 2 only');
		assert.ok(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.submitButton.isDisabled, 'now submit also disabled, due to invalid selection');

		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(1).toggle();
		assert.equal(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.selected.length, 2, 'now 2 sandboxes should be selected');
		assert.notOk(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.hasErrorMessage, 'error message should be gone, since 2 is valid selection');
		assert.notOk(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.submitButton.isDisabled, 'submit also should be enabled');

		// now change the selection to initial state (i.e., 1st - not selected, 2nd & 3rd - selected)
		// in that case the selection was not changed, so the submit should be disabled.
		// When we have valid selection / new selection at that time only the submit should be enabled
		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(0).toggle();
		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(1).toggle();
		assert.equal(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.selected.length, 2, 'now 2 sandboxes only selected, but this is the initial selection');
		assert.ok(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.submitButton.isDisabled, 'so submit should be disabled');
	});

	test('Valid selections should allow to Save', async function(assert) {
		await renderComponent.call(this);
		const successFlash = spyFlashMessage('success');

		// now do a valid selection by selecting 1st sandbox, and unselect the 2nd one
		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(0).toggle();
		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(1).toggle();
		assert.notOk(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.submitButton.isDisabled, 'submit should be enabled now');

		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.submitButton.click();
		assert.ok(successFlash.calledOnce);
		assert.notOk(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.isVisible, 'modal should be closed');
	});

	test('When facing issue while save, the error message should be thrown', async function(assert) {
		await renderComponent.call(this);
		const errorFlash = spyFlashMessage('danger');
		this.server.put('/api/_/instance-management/cloned-instances/update-scheduled-instances', {}, 500);

		// now do a valid selection by selecting 1 sandbox, and unselection 2nd one
		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(0).toggle();
		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.items.all.objectAt(1).toggle();
		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.submitButton.click();

		assert.ok(errorFlash.calledOnce);
		assert.notOk(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.isVisible, 'modal should be closed');
	});

	test('When cancel the modal it should be closed', async function(assert) {
		await renderComponent.call(this);

		await IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.footer.cancelButton.click();
		assert.notOk(IM.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.isVisible);
	});

});
