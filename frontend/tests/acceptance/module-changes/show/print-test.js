import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import commonUtils from 'freshservice/utils/common';

const USER_PRIVILEGES = [
	'create_changes',
	'edit_changes',
	'view_changes',
	'delete_changes',
	'view_time_entries',
];

const TEST_USER = {
	preferences: { shortcuts_enabled: true },
	scopes: ['all_changes'],
	scoped_privileges: { 0: USER_PRIVILEGES, 1: [], 2: [], 3: [] },
	privileges: USER_PRIVILEGES,
	language: 'en',
};

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	features: ['itil_modules'],
	temp_features: ['esm_enhancements'],
};

module('Acceptance | module-changes/show/print', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	let printStub;

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.sinon = getSinonContext();

		this.server.loadFixtures('requesters');
		this.server.loadFixtures('agentsGroups');
		this.server.loadFixtures('changes');
		await this.store.findAll('workspace');
		printStub = this.sinon.stub(window, 'print');

		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
	});

	hooks.afterEach(function () {
		printStub.restore();
	});

	test('Allow to visit change print page', async function (assert) {
		await visit('/changes/1/print');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/changes/1/print'), 'Print page is visited');
	});

	test('Do not allow to visit change print page if the change was in deleted state', async function (assert) {
		this.sinon.stub(commonUtils, "openUrl");
		assert.expect(2);
		try {
			await visit('/changes/7/print');
		} catch (e) {
			assert.equal(e.message, 'TransitionAborted');
		}
		assert.ok(commonUtils.openUrl.calledWith('a/changes', 7), 'Redirect to show page if user does not have privilege');

		this.sinon.restore();
	});

});
