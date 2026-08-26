import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import ELEMENTS from 'freshservice/tests/pages/components/admin/instance-management';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

const ESM_TEST_USER = {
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

module('Integration | Component | admin/instance-management/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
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

		const prodAccount = this.server.create('cloned-instance', 'asProd');
		this.server.create('cloned-instance');

		// set the current account as the prod account
		this.currentAccount.id = prodAccount.cloned_account.id;
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`<Admin::InstanceManagement @currentTab="index"/>`);
	}

	test('Should render Sandbox Tab',  async function(assert) {
		await renderComponent();
		assert.dom('.tabs__content__pane#index').exists({count: 1}, 'Sandbox tab is present');
		assert.dom('.tabs__content__pane#index').hasClass('active', 'Sandbox tab is currently active');
		assert.dom('.instance-management-helptext').exists({count: 1}, 'Helpcard section is present');
	});

	test('Should render sandbox tab with feedback widget',  async function(assert) {
		localStorage.setItem('sandbox-feedback-widget-open', true);
		localStorage.removeItem('sandbox-feedback-widget-shown')

		await renderComponent();
		assert.dom('.feedback-widget-wrap').exists({count: 1}, 'Feedback modal is auto opened');

		// feedback widget cases
		this.server.post('/capture-feedback', {}, 200);
		await ELEMENTS.SANDBOX.feedbackBtn();
		assert.dom('.feedback-widget-wrap').exists({count: 1}, 'Feedback modal is opened');
		await ELEMENTS.SANDBOX.feebackContent('Test feedback');
		await ELEMENTS.SANDBOX.feedbackSubmitBtn();
		assert.dom('.feedback-widget-wrap').doesNotExist('Feedback modal is closed');
	});

	test('Should show sandbox feature not enabled state',  async function(assert) {
		this.currentAccount.features = [];
		await renderComponent();
		assert.dom('.empty-state').exists({count: 1});
	});
});
