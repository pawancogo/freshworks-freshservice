import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

const TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1,
	canSwitchAccountMode: true
};

module('Acceptance | admin | account-mode', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.router= this.owner.lookup('service:router');

		await this.store.findAll('workspace');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser({
			privileges: ['manage_account'],
		});
	});

	test('Allow to visit Account mode page', async function (assert) {
		await visit('/admin/account-mode');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/account-mode'), 'Account mode page was visited');
	});

	test('Do not allow to visit Account mode page if account does not have msp feature', async function (assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true, currentWorkspaceId: 1, canSwitchAccountMode: false });
		let failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.not_allowed");
		
		await visit('/admin/account-mode');
		
		assert.ok(failureToastrSpy.calledWith(EXPECTED_TOASTR_MSG), "Expected failure toastr is shown");
	});

		test('Do not allow to visit Account mode page if user doesnt have admin access', async function (assert) {
		stubCurrentUser();	//	without 'manage_account' privilege

		let failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.not_allowed");
		
		await visit('/admin/account-mode');
		
		assert.ok(failureToastrSpy.calledWith(EXPECTED_TOASTR_MSG), "Expected failure toastr is shown");
	});

});
