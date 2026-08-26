import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import formFields from 'freshservice/tests/pages/components/utils/form-fields';
import ELEMENTS from 'freshservice/tests/pages/components/admin/instance-management';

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
const SELECTORS = {
	emptyState: '.empty-state',
	allInstances: '.all-instances',
	instanceCard: '.instance-card',
	prodInstanceCard: '.instance-card.prod-instance',
	createBtn: '#create-sandbox-btn',
	instanceInProgress: '.instance-card.in-progress',
	instanceWithError: '.instance-card.create-error',
	instanceNameWithErrorBadge: '.instance-card .info .name .ember-badge-error',
	cloneForm: '.clone-instance-form',
	cloneFormInfo: '.clone-instance-form .inline-messages-info',
	deleteInstanceModal: '.delete-instance-modal',
	deleteInstanceInfo: '.delete-instance-modal .inline-messages-error'
};

const translationsData = {
	fs: {
		instance_management: {
			instances: {
				downgrade_warning: {
					banner_text: "Sandbox add-on downgrade requested. Highlighted Sandboxes will be deleted as scheduled.",
					redirect_to_prod: "<a href={url} target=\"_blank\" rel=\"noopener noreferrer\">Go to Production</a> to change your preference.",
					change_preference: "Change Preference"
				}
			}
		}
	}
};

module('Integration | Component | admin/instance-management/instances/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, translationsData);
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

		// prod account is the mandatory one, so we can create this at all time
		this.prodAccount = this.server.create('cloned-instance', 'asProd');

		// set the current account as the prod account
		this.currentAccount.id = this.prodAccount.cloned_account.id;
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.owner.destroy("service:current-user");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`<Admin::InstanceManagement @currentTab="index"/>`);
	}

	test('Should render sandbox list items', async function(assert) {
		this.server.create('cloned-instance');
		this.currentUser.isPlayGod = false;

		await renderComponent();

		assert.dom(SELECTORS.allInstances).exists({count: 1});
		assert.dom(SELECTORS.instanceCard).exists({count: 1});
		assert.dom(SELECTORS.createBtn).doesNotExist('Create sandbox button is not present when user is not WSPlayGod');
	});

	test('Sandbox listview: should render in progress sandboxes', async function(assert) {
		this.server.create('cloned-instance', { status: "in_progress" });

		await renderComponent();

		assert.dom(SELECTORS.instanceCard).exists({count: 1});
		assert.dom(SELECTORS.instanceInProgress).exists({count: 1}, 'In progress sandbox is shown');
	});

	test('Sandbox listview: should render error sandboxes', async function(assert) {
		this.server.create('cloned-instance', { status: "creation_error" });
		const successFlash = spyFlashMessage('success');

		await renderComponent();

		assert.dom(SELECTORS.instanceCard).exists({count: 1});
		assert.dom(SELECTORS.instanceWithError).exists({count: 1}, 'Error sandbox is shown');

		assert.ok(ELEMENTS.SANDBOX.CARD.immediateDeleteButton.isVisible, 'sandox with creation_error should have the immediate delete button');
		await ELEMENTS.SANDBOX.CARD.immediateDeleteButton.click();
		assert.dom(SELECTORS.deleteInstanceModal).doesNotExist('this delete button should NOT open the confirm delete modal');
		assert.ok(successFlash.calledWith(this.intl.t('fs.instance_management.instances.delete.success_msg')), 'Delete success msg shown');
	});

	test('Sandbox listview: Create sandbox button should be disabled when clone limit is exhausted', async function(assert) {
		this.server.create('cloned-instance');

		await renderComponent();

		assert.dom(SELECTORS.createBtn).exists({count: 1}, 'Create sandbox is present when user isPlayGod');
		assert.dom(SELECTORS.createBtn).hasAttribute('disabled');
	});

	test('Sandbox listview: Create Sandbox button should be enabled when clone limit is available', async function(assert) {
		this.server.create('cloned-instance');
		this.server.sandbox_clone_limit = 2;

		await renderComponent();

		assert.dom(SELECTORS.createBtn).doesNotHaveAttribute('disabled');
	});

	test('Sandbox listview: clicking on create Sandbox should open create sandbox form', async function(assert) {
		this.server.create('cloned-instance');
		this.server.sandbox_clone_limit = 2;

		await renderComponent();
		await ELEMENTS.SANDBOX.createBtn();
		assert.dom(SELECTORS.cloneForm).exists({count: 1}, 'Create sandbox form is displayed');
		assert.dom(SELECTORS.cloneFormInfo).exists({count: 1}, 'Create sandbox form with create info is present');
		await ELEMENTS.SANDBOX.FORM.closeBtn();
		assert.dom(SELECTORS.cloneForm).doesNotExist('Create sandbox form is closed');
	});

	test('Sandbox listview: Create Sandbox form should not open when disabled btn is modified when limit is exhausted', async function(assert) {
		this.server.create('cloned-instance');

		await renderComponent();
		find(SELECTORS.createBtn).disabled = false;
		await ELEMENTS.SANDBOX.createBtn();
		assert.dom(SELECTORS.cloneForm).doesNotExist('Create sandbox form is not displayed');
	});

	test('Sandbox listview: Edit Sandbox should open edit sandbox form', async function(assert) {
		const sandbox = this.server.create('cloned-instance');

		await renderComponent();
		await formFields.selectBasicDropdown('more-sandbox-menu', 'fs.common.edit');
		await ELEMENTS.SANDBOX.editBtn();
		assert.dom(SELECTORS.cloneForm).exists({count: 1}, 'Edit sandbox form is displayed');
		assert.dom(SELECTORS.cloneFormInfo).doesNotExist('Edit sandbox form create info is not present');
		assert.equal(find('input[name="cloned-instance[name]"]').value, sandbox.name, 'Edit sandbox form name is populated');
	});

	test('Sandbox listview: should update sandbox when form is edited', async function(assert) {
		this.server.create('cloned-instance');
		this.server.sandbox_clone_limit = 2;
		const successFlash = spyFlashMessage('success');
		const newSandboxName = 'Prod Testing';

		await renderComponent();
		await formFields.selectBasicDropdown('more-sandbox-menu', 'fs.common.edit');
		await ELEMENTS.SANDBOX.editBtn();
		await ELEMENTS.SANDBOX.FORM.nameField(newSandboxName);
		await ELEMENTS.SANDBOX.FORM.descField('This is the test sandbox - edited');
		await ELEMENTS.SANDBOX.FORM.submitBtn();
		assert.ok(successFlash.calledWith(this.intl.t('fs.instance_management.instances.update_success_msg', {name: newSandboxName})));
	});

	test('Sandbox listview: should create sandbox when form is submitted', async function(assert) {
		this.server.create('cloned-instance');
		this.server.sandbox_clone_limit = 2;
		const successFlash = spyFlashMessage('success');

		await renderComponent();
		await ELEMENTS.SANDBOX.createBtn();
		await ELEMENTS.SANDBOX.FORM.nameField('xyz sandbox');
		await ELEMENTS.SANDBOX.FORM.submitBtn();
		assert.ok(successFlash.calledWith(this.intl.t('fs.instance_management.instances.create_success_msg', {name: 'xyz sandbox'})));
	});

	test('Sandbox listview: should throw name taken error when same name is used to create sandbox', async function(assert) {
		this.server.create('cloned-instance');
		this.server.sandbox_clone_limit = 2;
		const errorFlash = spyFlashMessage('danger');
		const errors = [{ detail: { field: 'name', message: 'Name has been already taken' } }];
		this.server.post('/api/_/instance-management/cloned-instances', { errors }, 500);

		await renderComponent();
		await ELEMENTS.SANDBOX.createBtn();
		await ELEMENTS.SANDBOX.FORM.nameField('New Sandbox 1');
		await ELEMENTS.SANDBOX.FORM.submitBtn();

		assert.ok(errorFlash.calledWith('Name has been already taken'));
	});

	test('Sandbox listview: Delete Sandbox should open confirm delete modal', async function(assert) {
		const sandbox = this.server.create('cloned-instance');
		const successFlash = spyFlashMessage('success');

		await renderComponent();
		await formFields.selectBasicDropdown('more-sandbox-menu', 'fs.common.delete');
		await ELEMENTS.SANDBOX.deleteBtn();
		assert.dom(SELECTORS.deleteInstanceModal).exists({count: 1}, 'Delete sandbox confirm modal is displayed');
		assert.dom(SELECTORS.deleteInstanceInfo).exists({count: 1}, 'Delete sandbox warning message is present');

		assert.ok(ELEMENTS.SANDBOX.DELETE_MODAL.submitBtn.disabled, 'By default the delete button should be disabled');
		assert.ok(ELEMENTS.SANDBOX.DELETE_MODAL.confirmInstanceName.isVisible, 'Instance name validator field should be availale to proceed the deletion');
		await ELEMENTS.SANDBOX.DELETE_MODAL.submitBtn.click();
		assert.dom(SELECTORS.deleteInstanceModal).exists({count: 1}, 'Without confirming the sandbox name you can NOT delete it');

		await ELEMENTS.SANDBOX.DELETE_MODAL.confirmInstanceName.enterInstanceName(sandbox.name);
		assert.notOk(ELEMENTS.SANDBOX.DELETE_MODAL.submitBtn.disabled, 'Once entered the sandbox name, the delete button should be enabled');

		await ELEMENTS.SANDBOX.DELETE_MODAL.submitBtn.click();
		assert.dom(SELECTORS.deleteInstanceModal).doesNotExist('Delete sandbox confirm modal is closed');
		assert.ok(successFlash.calledWith(this.intl.t('fs.instance_management.instances.delete.success_msg')), 'Delete success msg shown');
	});

	test('Sandbox listview: Delete Sandbox should throw access denied error', async function(assert) {
		const sandbox = this.server.create('cloned-instance');
		const errorFlash = spyFlashMessage('danger');
		const errorMessage = "Access restricted. Only admins with \"Play God with Super Admin\" permissions can destroy a Sandbox";
		const errors = [{ detail: { field: 'name', message: errorMessage } }];
		this.server.delete(`/api/_/instance-management/cloned-instances/${sandbox.id}`, { errors }, 403);

		await renderComponent();
		await formFields.selectBasicDropdown('more-sandbox-menu', 'fs.common.delete');
		await ELEMENTS.SANDBOX.deleteBtn();
		await ELEMENTS.SANDBOX.DELETE_MODAL.confirmInstanceName.enterInstanceName(sandbox.name);
		await ELEMENTS.SANDBOX.DELETE_MODAL.submitBtn.click();
		assert.ok(errorFlash.calledOnceWithExactly(errorMessage), 'Access restricted error message shown');
	});

	test('Sandbox listview: Delete Sandbox should throw something went wrong error', async function(assert) {
		const sandbox = this.server.create('cloned-instance');
		const errorFlash = spyFlashMessage('danger');
		const flashMessagesService = this.owner.lookup('service:flash-messages');
		flashMessagesService.success = null;
		this.server.delete(`/api/_/instance-management/cloned-instances/${sandbox.id}`, { success: true }, 200);
		await renderComponent();
		await formFields.selectBasicDropdown('more-sandbox-menu', 'fs.common.delete');
		await ELEMENTS.SANDBOX.deleteBtn();
		await ELEMENTS.SANDBOX.DELETE_MODAL.confirmInstanceName.enterInstanceName(sandbox.name);
		await ELEMENTS.SANDBOX.DELETE_MODAL.submitBtn.click();
		assert.ok(errorFlash.calledOnceWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'throw something went wrong error message shown');
	});

	test('Should show sandboxes empty state', async function(assert) {
		// without creating any sandbox we can directly render the component
		await renderComponent();
		assert.dom(SELECTORS.emptyState).exists({count: 1});
	});


	/**
	 * --------------------------------------------------------------
	 * >--- SUB-MODULE FOR GROUPING SANDBOX ADD-ON RELATED CASES ---<
	 * --------------------------------------------------------------
	 */
	module('Sandbox add-on scenario', function (hooks) {
		hooks.beforeEach(async function () {
			// here we assume 2 add-ons purchased, so including the free sandbox the max limit is 3
			this.server.sandbox_clone_limit = 3;
		});

		test('Should render sandbox list items based on additional add-ons count', async function(assert) {
			this.server.createList('cloned-instance', 3);
	
			await renderComponent();
	
			assert.dom(SELECTORS.instanceCard).exists({count: 3}, '3 instances should be shown');
			assert.dom(SELECTORS.createBtn).isDisabled('Create sandbox button should be disabled, since max limit reached');
		});

		test('Should enabled the create button when we have the limit remaining', async function(assert) {
			this.server.create('cloned-instance');
	
			await renderComponent();
	
			assert.dom(SELECTORS.instanceCard).exists({count: 1});
			assert.dom(SELECTORS.createBtn).isNotDisabled();
		});

		test('When we downgraded the add-ons, the additional instances should be scheduled for deletion', async function(assert) {
			this.server.create('cloned-instance');
			this.server.createList('cloned-instance', 2, 'asScheduledForDeletion');
	
			await renderComponent();
	
			assert.dom(SELECTORS.instanceCard).exists({count: 3}, 'all the 3 instances should be displayed');
			assert.dom(SELECTORS.instanceNameWithErrorBadge).exists({count: 2}, '2 instances scheduled for deletion');

			assert.ok(ELEMENTS.SANDBOX.INLINE_MESSAGE.isVisible, 'sandox add-on downgrade info banner should be displayed');
			assert.ok(ELEMENTS.SANDBOX.INLINE_MESSAGE.changePreferenceButton.isVisible, 'the Change Preference button should be shown in the prod account');
			assert.notOk(ELEMENTS.SANDBOX.INLINE_MESSAGE.gotoProdLink.isVisible, 'the GoToProduction link should NOT shown in the prod account');
		});

		test('The instances with any status can be scheduled for deletion', async function(assert) {
			this.server.create('cloned-instance');
			this.server.create('cloned-instance', 'asScheduledForDeletion', { status: "in_progress" });
			this.server.create('cloned-instance', 'asScheduledForDeletion', { status: "creation_error" });
	
			await renderComponent();
	
			assert.dom(SELECTORS.instanceCard).exists({count: 3}, 'all the 3 instances should be displayed');
			assert.dom(SELECTORS.instanceNameWithErrorBadge).exists({count: 2}, '2 instances scheduled for deletion');
		});

		test('When click change proference button it should open the preference modal', async function(assert) {
			this.server.create('cloned-instance');
			this.server.createList('cloned-instance', 2, 'asScheduledForDeletion');
	
			await renderComponent();
	
			await ELEMENTS.SANDBOX.INLINE_MESSAGE.changePreferenceButton.click();
			assert.ok(ELEMENTS.SANDBOX.DOWNGRADE_PREFERENCE_MODAL.isVisible, 'downgrade preference modal should be displayed');
		});

		test('When user opens the sandbox account', async function(assert) {
			const firstSandbox = this.server.create('cloned-instance');
			this.server.createList('cloned-instance', 2, 'asScheduledForDeletion');

			// update the currentAccount ID as the sandbox ID so that it can be opened
			this.currentAccount.id = firstSandbox.cloned_account.id;
	
			await renderComponent();

			assert.dom(SELECTORS.instanceCard).exists({count: 3}, 'all the 3 instances should be displayed');
			assert.dom(SELECTORS.prodInstanceCard).exists({count: 1}, 'amoung them 1 should be the prod instances, since we are inside the sandbox');
			assert.dom(SELECTORS.instanceNameWithErrorBadge).exists({count: 2}, 'remaining 2 should be scheduled for deletion');

			assert.ok(ELEMENTS.SANDBOX.INLINE_MESSAGE.isVisible, 'sandox add-on downgrade info banner should be displayed');
			assert.notOk(ELEMENTS.SANDBOX.INLINE_MESSAGE.changePreferenceButton.isVisible, 'the Change Preference button should NOT shown inside the sandbox');
			assert.ok(ELEMENTS.SANDBOX.INLINE_MESSAGE.gotoProdLink.isVisible, 'the GoToProduction link should be shown inside the sandbox');
			const prodDomain = this.prodAccount.cloned_account.full_domain;
			assert.ok(ELEMENTS.SANDBOX.INLINE_MESSAGE.gotoProdLink.href.includes(prodDomain), 'GoToProduction link should points prod');
		});

		test('When user opens the sandbox account which is scheduled for deletion', async function(assert) {
			this.server.create('cloned-instance');
			const secondSandbox = this.server.create('cloned-instance', 'asScheduledForDeletion');
			this.server.create('cloned-instance', 'asScheduledForDeletion');

			// update the currentAccount ID as the sandbox ID so that it can be opened
			this.currentAccount.id = secondSandbox.cloned_account.id;
	
			await renderComponent();

			assert.dom(SELECTORS.instanceCard).exists({count: 3}, 'all the 3 instances should be displayed');
			assert.dom(SELECTORS.prodInstanceCard).exists({count: 1}, '1 should be the prod instances');
			assert.dom(SELECTORS.instanceNameWithErrorBadge).exists({count: 1}, '1 should be scheduled for deletion, since another scheduled was currently opened');
		});
	});
	/*-- SANDBOX ADD-ON sub-module ends --*/
});
