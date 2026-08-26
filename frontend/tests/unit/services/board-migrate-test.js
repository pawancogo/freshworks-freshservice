import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupWindowMock } from 'ember-window-mock';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { MODULE_CONFIG } from 'freshservice/constants/board/module-config';

module('Unit | Service | board-migrate', function (hooks) {
	setupTest(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function () {
		this.service = this.owner.lookup('service:board-migrate');
		this.sinon = getSinonContext();

		// Create test data objects
		const TEST_ACCOUNT = {
			id: 123,
			features: ['itil_modules'],
			temp_features: ['msp_ws_multi_select'],
			hasTempFeature: (feature) => feature === 'msp_ws_multi_select'
		};

		const TEST_USER = {
			userId: 456,
			privileges: ['view_boards'],
			scopes: ['all_boards']
		};

		// Stub currentAccount and currentUser
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		// Mock moduleViewStorage
		this.moduleViewStorageMock = {};
		this.service.moduleViewStorage = {
			get: (key) => this.moduleViewStorageMock[key],
			set: (key, value) => {
				this.moduleViewStorageMock[key] = value;
			}
		};
	});

	hooks.afterEach(function () {
		localStorage.clear();
		resetStorages();
	});

	hooks.after(function () {
		// Clean up stubbed services (using after, not afterEach)
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:current-user');
	});

	test('service exists', function (assert) {
		assert.ok(this.service);
	});

	test('migrate returns a promise', function (assert) {
		const result = this.service.migrate();
		assert.ok(result instanceof Promise);
	});

	test('migrateWorkspaceQueryHash returns early if feature flag is not enabled', function (assert) {
		// Create a new account without the feature flag
		const TEST_ACCOUNT_WITHOUT_FEATURE = {
			id: 123,
			features: ['itil_modules'],
			temp_features: [],
			hasTempFeature: () => false
		};
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_FEATURE);

		// Should return early without processing
		this.service.migrateWorkspaceQueryHash();
		assert.ok(true, 'Method completed without errors');
	});

	test('migrateWorkspaceQueryHash returns early when no query hash stored', function (assert) {
		// No query hash in storage
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = null;

		// Should return early without processing
		this.service.migrateWorkspaceQueryHash();
		assert.ok(true, 'Method completed without errors');
	});

	test('migrateWorkspaceQueryHash migrates string workspace_id to object array format', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":"123","operator":"is"}]';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		const expected = '[{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"}]';
		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], expected);
	});

	test('migrateWorkspaceQueryHash migrates number workspace_id to object array format', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":123,"operator":"is"}]';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		const expected = '[{"condition":"workspace_id","value":[{"id":123}],"operator":"is_in"}]';
		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], expected);
	});

	test('migrateWorkspaceQueryHash does not migrate if workspace_id is already object array', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"}]';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], queryHashString);
	});

	test('migrateWorkspaceQueryHash handles query hash without workspace_id condition', function (assert) {
		const queryHashString = '[{"condition":"status","value":"open","operator":"is"}]';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], queryHashString);
	});

	test('migrateWorkspaceQueryHash handles empty query hash array', function (assert) {
		const queryHashString = '[]';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], queryHashString);
	});

	test('migrateWorkspaceQueryHash handles invalid JSON gracefully', function (assert) {
		const consoleWarnSpy = this.sinon.spy(console, 'warn');
		const queryHashString = 'invalid json';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], queryHashString);
		assert.true(consoleWarnSpy.calledOnce);
	});

	test('migrateWorkspaceQueryHash handles null workspace_id value', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":null,"operator":"is"}]';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], queryHashString);
	});

	test('migrateWorkspaceQueryHash handles undefined workspace_id value', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":undefined,"operator":"is"}]';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], queryHashString);
	});

	test('migrateWorkspaceQueryHash handles query hash with multiple conditions', function (assert) {
		const queryHashString = '[{"condition":"status","value":"open","operator":"is"},{"condition":"workspace_id","value":"123","operator":"is"},{"condition":"priority","value":"high","operator":"is"}]';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		const expected = '[{"condition":"status","value":"open","operator":"is"},{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"},{"condition":"priority","value":"high","operator":"is"}]';
		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], expected);
	});

	test('migrateWorkspaceQueryHash handles workspace_id with array value (should not migrate)', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":["123","456"],"operator":"is_in"}]';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], queryHashString);
	});

	test('migrateWorkspaceQueryHash handles non-array query hash', function (assert) {
		const queryHashString = '{"condition":"workspace_id","value":"123","operator":"is"}';
		this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey] = queryHashString;

		this.service.migrateWorkspaceQueryHash();

		assert.equal(this.moduleViewStorageMock[MODULE_CONFIG.queryHashKey], queryHashString);
	});

	test('migrate logs console.error when migrateWorkspaceQueryHash throws an error', function (assert) {
		assert.expect(4);
		const consoleErrorSpy = this.sinon.spy(console, 'error');

		// Mock moduleViewStorage.get to throw an error
		this.service.moduleViewStorage = {
			get: () => {
				throw new Error('Storage access error');
			},
			set: () => {}
		};

		// Call migrate and wait for the promise to resolve
		return this.service.migrate().then(() => {
			assert.true(consoleErrorSpy.calledOnce, 'console.error should be called once');
			assert.equal(consoleErrorSpy.firstCall.args[0], 'Failed to migrate workspace query hash:');
			assert.ok(consoleErrorSpy.firstCall.args[1] instanceof Error, 'Error object should be passed to console.error');
			assert.equal(consoleErrorSpy.firstCall.args[1].message, 'Storage access error');
		});
	});
});
