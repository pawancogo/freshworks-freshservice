import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import {stubCurrentAccount} from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";

import workspaceList from 'freshservice/tests/pages/components/admin/module-workspaces/list';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import { find } from '@ember/test-helpers';

const ESM_TEST_ACCOUNT = {
    subscription: {
        subscription_plan: 'Enterprise'
    },
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1
};

module('Integration | Component | module-workspaces/list', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function(){
		this.store = this.owner.lookup('service:store');
		await this.store.pushPayload({ 'workspaces': [...workspaceListData.workspaces] });
		stubCurrentUser({
			userData: {
				privileged_workspaces: {
					manage_workspace: [8, 11, 9, 12, 23]
				},
				unaccessible_workspace_ids: []
			}
		});
        stubCurrentAccount({
            ...ESM_TEST_ACCOUNT,
            currentWorkspaceId: 1,
            hasOrIsOldSandboxAccount: false
        });
	});

	test('should show workspace list', async function(assert) {
		stubCurrentUser({ isWSPlayGod: true })
		await render(hbs`<Admin::ModuleWorkspaces::List/>`);
		assert.equal(workspaceList.workspacePrimaryCount, 1, 'should have only 1 primary workspace');
	});

	test('Disable create workspace button if account single workspace has sandbox', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			hasSandbox: true,
			subscription: { subscription_plan: 'Enterprise' }
		});
		stubCurrentUser({ isPlayGod: true });
		await render(hbs`<Admin::ModuleWorkspaces::List/>`);
		assert.ok(find('[data-test-id="create-ws"][disabled]'), 'Create workspace button was disabled');
	});

	test('Check table is loaded with all workspaces', async function(assert) {
        stubCurrentAccount({
            currentWorkspaceId: 1,
            isMultiWorkspaceMode: true,
			subscription: {subscription_plan: 'Enterprise'}
		});
		await render(hbs`<Admin::ModuleWorkspaces::List/>`);
		assert.dom('table').exists('worspace table exists');
	});

	test('Create workspace is disabled if max workspace limit reached', async function(assert) {
		stubCurrentAccount({
            currentWorkspaceId: 1,
			isMultiWorkspaceMode: true,
			maxWorkspacesLimit: 5,
			subscription: {subscription_plan: 'Enterprise'}
		});
		stubCurrentUser({ isPlayGod: true });
		await render(hbs`<Admin::ModuleWorkspaces::List/>`);
		assert.dom('#create-new-workspace').hasAttribute('disabled')
	});

	test('Create workspace is was enabled', async function(assert) {
		stubCurrentAccount({
			currentWorkspaceId: 1,
			isMultiWorkspaceMode: true,
			subscription: {subscription_plan: 'Enterprise'}
		});
		stubCurrentUser({ isPlayGod: true });
		await render(hbs`<Admin::ModuleWorkspaces::List/>`);
		assert.dom('#create-new-workspace').isNotDisabled();
	});

	test('Create workspace is disabled if account has sandbox & single workspace mode', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			hasSandbox: true,
			subscription: {subscription_plan: 'Enterprise'}
		});
		stubCurrentUser({ isPlayGod: true });
		await render(hbs`<Admin::ModuleWorkspaces::List/>`);
		assert.dom('#create-new-workspace').hasAttribute('disabled')
	});

	test('should show workspace list api error toaster', async function(assert) {
		const dangerFlash = spyFlashMessage("danger");
		stubCurrentUser({ isWSPlayGod: true })
		this.server.simulateWorkspaceListError = true;
		await render(hbs`<Admin::ModuleWorkspaces::List/>`);
		assert.ok(dangerFlash.calledOnce, 'Error message was shown');
	});

	test('Create workspace is disabled if account is a sandbox account', async function(assert) {
		stubCurrentAccount({
            currentWorkspaceId: 1,
			isMultiWorkspaceMode: true,
			isSandbox: true,
			subscription: {subscription_plan: 'Enterprise'}
		});
		stubCurrentUser({ isPlayGod: true });
		await render(hbs`<Admin::ModuleWorkspaces::List/>`);
		assert.dom('#create-new-workspace').hasAttribute('disabled')
	});

	test('List restricted workspace to user with account wide workspace admin access', async function (assert) {
		assert.expect(1);
		stubCurrentUser({ userId: 20, privileges: ["manage_workspace"] });
		const restWS =
			{
				"id": 32,
					"name": "Sample Restricted WS",
					"api_name": "legal",
					"business_workspace": true,
					"deletable_workspace": true,
					"description": "",
					"state": "draft",
					"template_type": "legal",
					"preferences": {
						"logo_id": 1,
						"logo_icon": "ws-icon-8"
					},
					"restricted": true,
					"primary": false,
					"agent_ids": [14, 15, 17],
				"workspace_logo": {}
			}
		await this.store.pushPayload({ 'workspaces': [restWS] });
		await render(hbs`<Admin::ModuleWorkspaces::List/>`);
		assert.ok(find('[data-test-row-count="8"]'), "Restricted Workspaces are listed");
		await this.store.unloadAll('workspace');
	});
});
