import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import commonUtils from 'freshservice/utils/common';

const TEST_USER = {
	isWSPlayGod: true,
	privileges: ["manage_workspace"],
	userData: {
		privileged_workspaces: { 
			manage_workspace: [8]
		}
	}
};

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
	subscription: { subscription_plan: 'Enterprise' }
};

module('Acceptance | admin | manage-workspaces | edit', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.sinon = getSinonContext();

		await this.store.findAll('workspace');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
	});


	test('Allow to visit workspace edit page', async function (assert) {
		await visit('/admin/workspaces/8/edit');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/workspaces/8/edit'), 'Workspace edit page was visited');
	});

	test('Do not allow to visit workspace edit page if user does not have privilege', async function (assert) {
		stubCurrentUser({ isWSPlayGod: true })
		await visit('/admin/workspaces/8/edit');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/workspaces'), 'Redirect to workspace list page if user does not have privilege to see the workspace');
	});

	test('Do not allow to visit workspace edit page if user is not play god', async function (assert) {
		stubCurrentUser();
		this.sinon.stub(commonUtils, "openUrl");
		assert.expect(2);
		try {
			await visit('/admin/workspaces/8/edit');
		} catch (e) {
			assert.equal(e.message, 'TransitionAborted');
		}
		assert.ok(commonUtils.openUrl.calledWith('ws/8/admin/home'), 'Redirect to workspace admin page if user is not play god');

		this.sinon.restore();
	});

	test('allow to visit restricted workspace edit page if user is an account wide workspace admin', async function (assert) {
		assert.expect(1);
		stubCurrentUser(TEST_USER);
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
		await visit('/admin/workspaces/32/edit');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/workspaces/32/edit'), 'Workspace edit page was visited');
		await this.store.unloadAll('workspace');
	});

});
