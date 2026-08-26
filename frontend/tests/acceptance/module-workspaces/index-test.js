import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import commonUtils from 'freshservice/utils/common';

const TEST_USER = {
	isWSPlayGod: true
};

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
	subscription: { subscription_plan: 'Enterprise' }
};

module('Acceptance | admin | manage-workspaces | list', function (hooks) {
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


	test('Allow to visit workspace list page', async function (assert) {
		await visit('/admin/workspaces');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/workspaces'));
	});

	test('Do not allow to visit workspace list page if user is not play god', async function (assert) {
		stubCurrentUser();
		this.sinon.stub(commonUtils, "openUrl");
		assert.expect(2);
		try {
			await visit('/admin/workspaces');
		} catch (e) {
			assert.equal(e.message, 'TransitionAborted');
		}
		assert.ok(commonUtils.openUrl.calledWith('ws/8/admin/home'), 'Redirect to workspace admin page if is not play god');

		this.sinon.restore();
	});

});
