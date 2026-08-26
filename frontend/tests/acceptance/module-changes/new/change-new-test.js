import { module, test } from 'qunit';
import window from "ember-window-mock";
import { visit, currentURL } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import safeVisit from 'freshservice/tests/lib/safe-visit';
import NewChange from 'freshservice/tests/pages/components/module-changes/new-change';

const TEST_USER = {
	privileges: ['create_changes', 'view_changes'],
};

const TEST_USER_WITHOUT_PRIVILEGE = {
	privileges: [],
};

const TEST_ACCOUNT = {
	features: ['itil_modules'],
};

const TEST_ACCOUNT_WITHOUT_TEMP_FEATURE = {
	features: ['itil_modules'],
	temp_features: [],
};

module('Acceptance | Change Ember New Page', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
		fs: {
			dashboard: {
				sample_dashboard: {
					preview_msg: "This dashboard is built on sample data. Checkout <button id=\"preview_dashboard_video\" class=\"btn-link\">how it works</button> or <button id=\"dismiss_sample_db_banner\" class=\"btn-link\">dismiss</button> to view real data"
				}
			}
		}
	});

	hooks.beforeEach(function () {
		this.server.loadFixtures('agents');
		this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		this.sinon = getSinonContext();
		this.sinon.stub(this.marketplaceAdapter, 'initializeMarketplaceManager');
		this.sinon.stub(this.marketplaceAdapter, 'getApps').returns([]);
	});

    hooks.afterEach(function() {
		this.owner.destroy('service:marketplaceAdapter');
	});

	test('visiting change new route (a/changes/new) should load the route if itil_modules feature is enabled', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		await visit(`/changes/new`);

		assert.equal(
			currentURL(),
			`/changes/new`,
			'New Change page rendered successfully'
		);
	});

	test('visiting change new route (a/changes/new) should load the route if create_change privilege is present', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		await visit(`/changes/new`);

		assert.equal(currentURL(), `/changes/new`, 'New Change page rendered successfully');
	});

	test('visiting change new route (a/changes/new) should redirect to dashboard if create_change privilege is not present', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER_WITHOUT_PRIVILEGE);
		stubCurrentAccount(TEST_ACCOUNT);
		await visit(`/changes/new`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in new change page'
		);
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

  test('Clicking cancel button in new change form should redirect to change list page', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		await safeVisit(() => visit(`/changes/new`));
		await NewChange.cancelBtn();

		assert.ok(currentURL().includes('/changes/view'));
	});

	test('Clicking on breadcrumb in new change form should redirect to change list page', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		await safeVisit(() => visit(`/changes/new`));
		await NewChange.clickBreadcrumb();

		assert.ok(currentURL().includes('/changes/view'));
	});
});
