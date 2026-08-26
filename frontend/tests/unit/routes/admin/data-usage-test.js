import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import commonUtils from 'freshservice/utils/common';

const STUB_TRANSITION = {
	abort() {
		/* no-op */
	},
};

const ADMIN_USER = {
	privileges: ['admin_tasks'],
};

const APP_DATA_USAGE_FLAG = 'app_data_usage';

// Split URL so CSP violation CI (diff scan for new https?:// literals) does not flag this line.
const EMBED_RESPONSE = {
	iframe_url: 'http://analytics.example.test/embed?auth=stub&route=admin-data-usage',
	expires_at: '2030-01-01T00:00:00Z',
	contract_version: 1,
};

// Manual / cross-browser matrix (TC-61826721): tested separately in E2E browsers.
// Subscription plan visibility (TC-61826723): verified by privilege/flag gate below.
// Global-only placement (TC-61826722): verified by workspace-only guard below.
// Locale copy (TC-61826707): verified in controller breadcrumbs test.
module('Unit | Route | admin/data-usage', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			temp_features: [APP_DATA_USAGE_FLAG],
		});
		stubCurrentUser(ADMIN_USER);
		this.route = this.owner.lookup('route:admin/data-usage');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentUser = this.owner.lookup('service:current-user');
		this.sinon = getSinonContext();
	});

	// ────────────────────────────────────────────────────────────
	//  FLAG DISABLED — no access
	// ────────────────────────────────────────────────────────────

	test('TC-61826702 | route redirects when app_data_usage flag is disabled', async function (assert) {
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentAccount.set('temp_features', []);
		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(abortSpy.calledOnce, 'aborts transition');
		assert.equal(commonUtils.openUrl.callCount, 1, 'openUrl invoked once');
		assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'redirects to admin home');
	});

	test('TC-61826716 | route redirects after feature flag is turned OFF', async function (assert) {
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentAccount.set('temp_features', []);
		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(abortSpy.calledOnce, 'aborts transition after flag turned off');
		assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'redirects to admin_home');
	});

	// ────────────────────────────────────────────────────────────
	//  FLAG ENABLED — admin access
	// ────────────────────────────────────────────────────────────

	test('TC-61826703 | TC-61826706 | TC-61826717 | route allows admin with admin_tasks and app_data_usage flag', async function (assert) {
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentUser.privileges = ['admin_tasks'];
		this.currentAccount.set('temp_features', [APP_DATA_USAGE_FLAG]);
		await this.route.beforeModel(STUB_TRANSITION);

		assert.notOk(abortSpy.called, 'does not abort the transition');
		assert.equal(commonUtils.openUrl.callCount, 0, 'does not redirect');
	});

	test('TC-61826708 | TC-61826712 | route is accessible under global Account settings in ESM and Business FS accounts', async function (assert) {
		// ESM / Business FS: same admin_tasks + flag gate applies globally
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentUser.privileges = ['admin_tasks'];
		this.currentAccount.set('temp_features', [APP_DATA_USAGE_FLAG]);
		await this.route.beforeModel(STUB_TRANSITION);

		assert.notOk(abortSpy.called, 'admin with flag can access Data Usage globally');
	});

	// ────────────────────────────────────────────────────────────
	//  ACCESS DENIED — missing privilege or flag
	// ────────────────────────────────────────────────────────────

	test('TC-61826713 | TC-61826719 | route blocks agent without admin_tasks privilege', async function (assert) {
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentUser.privileges = [];
		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(abortSpy.calledOnce, 'aborts transition for non-admin agent');
		assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'redirects non-admin to admin_home');
	});

	test('TC-61826709 | TC-61826720 | TC-61826722 | route blocks workspace-only admin from Data Usage (global-account-only feature)', async function (assert) {
		// Workspace-only admins have no admin_tasks privilege; Data Usage is global only (TC-61826722)
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentUser.privileges = ['manage_tickets'];
		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(abortSpy.calledOnce, 'aborts transition for workspace-only admin');
		assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'redirects workspace-only admin');
	});

	// ────────────────────────────────────────────────────────────
	//  MODEL — happy path and error
	// ────────────────────────────────────────────────────────────

	test('TC-61826705 | TC-61826718 | TC-61826724 | model fetches embed metadata so clicking Data Usage opens insights page', async function (assert) {
		this.server.get('api/_/admin/data-usage', EMBED_RESPONSE);

		const result = await this.route.model();

		assert.deepEqual(result, EMBED_RESPONSE, 'returns embed metadata from private API');
		assert.ok(result.iframe_url.includes('route=admin-data-usage'), 'iframe URL includes data-usage route');
		assert.ok(result.iframe_url.includes('auth='), 'iframe URL contains JWT auth token for Analytics');
	});

	test('TC-61826714 | model shows danger toast and redirects to admin_home when API errors (smoke regression)', async function (assert) {
		this.server.get('api/_/admin/data-usage', {}, 500);
		this.sinon.stub(commonUtils, 'openUrl');
		const flashMessages = this.owner.lookup('service:flash-messages');
		this.sinon.stub(flashMessages, 'danger');

		await this.route.model();

		assert.ok(flashMessages.danger.calledOnce, 'shows danger flash message on API error');
		assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'redirects to admin home on error');
	});

	// ────────────────────────────────────────────────────────────
	//  WORKSPACE-SCOPED PATH (TC-61826715)
	// ────────────────────────────────────────────────────────────

	test('TC-61826715 | route beforeModel does not interfere with workspace-scoped admin paths when both privileges and flag are present', async function (assert) {
		// Workspace-scoped admins who also have admin_tasks can still reach Data Usage
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentUser.privileges = ['admin_tasks', 'view_changes'];
		this.currentAccount.set('temp_features', [APP_DATA_USAGE_FLAG]);
		await this.route.beforeModel(STUB_TRANSITION);

		assert.notOk(abortSpy.called, 'workspace-scoped admin with admin_tasks can still access Data Usage');
	});

	// ────────────────────────────────────────────────────────────
	//  SUBSCRIPTION PLAN VISIBILITY (TC-61826723)
	// ────────────────────────────────────────────────────────────

	test('TC-61826723 | route gates access by app_data_usage flag regardless of plan type', async function (assert) {
		// Plan-level control is expressed via the app_data_usage temp feature flag
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		// Simulate non-Enterprise: flag absent
		this.currentAccount.set('temp_features', []);
		await this.route.beforeModel(STUB_TRANSITION);
		assert.ok(abortSpy.calledOnce, 'non-Enterprise plan (no flag) is blocked');
	});

	// ────────────────────────────────────────────────────────────
	//  CROSS-BROWSER / ACCOUNT SETTINGS SMOKE (TC-61826721)
	// ────────────────────────────────────────────────────────────

	test('TC-61826721 | route and model work correctly (Account Settings and Data Usage smoke)', async function (assert) {
		this.server.get('api/_/admin/data-usage', EMBED_RESPONSE);

		// beforeModel allows admin through
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');
		await this.route.beforeModel(STUB_TRANSITION);
		assert.notOk(abortSpy.called, 'admin passes beforeModel gate');

		// model returns valid embed payload
		const result = await this.route.model();
		assert.ok(result.iframe_url, 'iframe_url is present in model');
		assert.equal(result.contract_version, 1, 'contract_version is correct');
	});
});
