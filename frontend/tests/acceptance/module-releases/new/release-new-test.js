import { module, test } from 'qunit';
import window from "ember-window-mock";
import { visit, currentURL } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import safeVisit from 'freshservice/tests/lib/safe-visit';

const TEST_USER = {
	privileges: ['create_releases', 'view_releases'],
};

const TEST_USER_WITHOUT_PRIV = {
	privileges: [],
};

const TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: [],
};

const TEST_ACCOUNT_WITHOUT_TEMP_FEATURE = {
	features: ['itil_modules'],
	temp_features: [],
};

const TEST_ACCOUNT_WITHOUT_FEATURE = {
	features: [],
	temp_features: [],
};

module('Acceptance | Release Ember New Page', function (hooks) {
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
	});

	test('visiting release new route (a/releases/new) should load the route if ember_release temp feature & itil_modules feature is enabled', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		await visit(`/releases/new`);

		assert.equal(currentURL(), `/releases/new`, 'New Release page rendered successfully');
	});

	test('visiting release new route (a/releases/new) should redirect to dashboard if itil_modules feature is not enabled', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_FEATURE);
		await visit(`/releases/new`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in new release page'
		);
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

	test('visiting release new route (a/releases/new) should load the route if create_release privilege is present', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		await visit(`/releases/new`);

		assert.equal(currentURL(), `/releases/new`, 'New Release page rendered successfully');
	});

	test('visiting release new route (a/releases/new) should redirect to dashboard if create_release privilege is not present', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER_WITHOUT_PRIV);
		stubCurrentAccount(TEST_ACCOUNT);
		await visit(`/releases/new`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in new release page'
		);
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

});
