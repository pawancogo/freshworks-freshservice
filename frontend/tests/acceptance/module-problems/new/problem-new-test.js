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
import NewProblem from 'freshservice/tests/pages/components/module-problems/new-problem';

const TEST_USER = {
	privileges: ['create_problems', 'view_problems'],
};

const TEST_USER_WITHOUT_PRIV = {
	privileges: [],
};

const TEST_ACCOUNT = {
	features: ['itil_modules'],
};

const TEST_ACCOUNT_WITHOUT_FEATURE = {
	features: [],
	temp_features: [],
};

module('Acceptance | Problem Ember New Page', function (hooks) {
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

	test('visiting problem new route (a/problems/new) should load the route if itil_modules feature is enabled', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await visit(`/problems/new`);

		assert.equal(currentURL(), `/problems/new`, 'New Problem page rendered successfully');
	});

	test('visiting problem new route (a/problems/new) should redirect to dashboard if itil_modules feature is not enabled', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_FEATURE);
		await visit(`/problems/new`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in new problem page'
		);
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

	test('visiting problem new route (a/problems/new) should load the route if create_problem privilege is present', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		await visit(`/problems/new`);

		assert.equal(currentURL(), `/problems/new`, 'New Problem page rendered successfully');
	});

	test('visiting problem new route (a/problems/new) should redirect to dashboard if create_problem privilege is not present', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER_WITHOUT_PRIV);
		stubCurrentAccount(TEST_ACCOUNT);
		await visit(`/problems/new`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in new problem page'
		);
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

	test('Clicking cancel button in new problem form should redirect to problem list page', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		await safeVisit(() => visit(`/problems/new`));
		await NewProblem.cancelBtn();

		assert.ok(currentURL().includes('/problems/view'));
	});

});
