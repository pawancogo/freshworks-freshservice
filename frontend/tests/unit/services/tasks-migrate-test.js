import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupWindowMock } from 'ember-window-mock';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import * as moduleViewUtils from 'freshservice/utils/module-view';

module('Unit | Service | tasks-migrate', function (hooks) {
	setupTest(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function () {
		this.service = this.owner.lookup('service:tasks-migrate');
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
			privileges: ['view_tasks'],
			scopes: ['all_tasks']
		};

		// Stub currentAccount and currentUser
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		// Stub getUrlParams utility using sinon
		this.getUrlParamsStub = this.sinon.stub(moduleViewUtils, 'getUrlParams').returns({
			isPresent: true,
			params: {
				query_hash: '[{"condition":"workspace_id","value":["123","456"],"operator":"is_in"}]'
			}
		});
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

	test('migrateUrlQueryParams returns false for internal transitions', function (assert) {
		// Create transition with 'from' property (internal navigation)
		const transition = { 
			targetName: 'tasks.view.show',
			from: { name: 'tasks.view.index' }
		};
		
		const result = this.service.migrateUrlQueryParams(transition);
		
		assert.false(result, 'Should return false for internal transitions');
		assert.false(this.getUrlParamsStub.called, 'Should not call getUrlParams for internal transitions');
	});

	test('migrateUrlQueryParams returns false if feature flag is not enabled', function (assert) {
		// Create a new account without the feature flag
		const TEST_ACCOUNT_WITHOUT_FEATURE = {
			id: 123,
			features: ['itil_modules'],
			temp_features: [],
			hasTempFeature: () => false
		};
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_FEATURE);

		const transition = { targetName: 'tasks.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.false(result);
	});

	test('migrateUrlQueryParams returns false if route is not tasks.view.show', function (assert) {
		const transition = { targetName: 'tickets.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.false(result);
	});

	test('migrateUrlQueryParams returns false if no URL params present', function (assert) {
		// Override the stub to return no params
		this.getUrlParamsStub.returns({
			isPresent: false,
			params: {}
		});

		const transition = { targetName: 'tasks.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.false(result);
	});

	test('migrateUrlQueryParams returns true and updates URL when query_hash migration is needed', function (assert) {
		assert.expect(4);

		// Override the stub to return query_hash that needs migration
		this.getUrlParamsStub.returns({
			isPresent: true,
			params: {
				query_hash: '[{"condition":"workspace_id","value":["123","456"],"operator":"is_in"}]'
			}
		});

		let updateUrlQueryParamsCalled = false;
		this.service.updateUrlQueryParams = (updatedQueryParams, key) => {
			updateUrlQueryParamsCalled = true;
			assert.equal(key, 'query_hash');
			assert.notEqual(updatedQueryParams, '[{"condition":"workspace_id","value":["123","456"],"operator":"is_in"}]');
		};

		const transition = { targetName: 'tasks.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.true(result);
		assert.true(updateUrlQueryParamsCalled);
	});

	test('should not be migrated if query_hash is already migrated', function (assert) {
		// Override the stub to return already migrated query_hash
		this.getUrlParamsStub.returns({
			isPresent: true,
			params: {
				query_hash: '[{"condition":"workspace_id","value":[{"id":"123"},{"id":"456"}],"operator":"is_in"}]'
			}
		});

		const transition = { targetName: 'tasks.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.notOk(result, 'Migration is not performed if query_hash is already migrated');
	});

	test('migrateUrlQueryParams handles errors gracefully', function (assert) {
		const consoleErrorSpy = this.sinon.spy(console, 'error');

		// Override the stub to throw an error
		this.getUrlParamsStub.throws(new Error('Test error'));

		const transition = { targetName: 'tasks.view.show' };
		this.service.migrateUrlQueryParams(transition);
		assert.true(consoleErrorSpy.calledOnce);
	});

	test('_migrateQueryHashString migrates array workspace_id to object array format', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":["123","456"],"operator":"is_in"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		const expected = '[{"condition":"workspace_id","value":[{"id":"123"},{"id":"456"}],"operator":"is_in"}]';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString migrates mixed array workspace_id to object array format', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":[123,456,"789"],"operator":"is_in"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		const expected = '[{"condition":"workspace_id","value":[{"id":123},{"id":456},{"id":"789"}],"operator":"is_in"}]';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString does not migrate if workspace_id is already object array', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":[{"id":"123"},{"id":"456"}],"operator":"is_in"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles query hash without workspace_id condition', function (assert) {
		const queryHashString = '[{"condition":"status","value":"open","operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles empty query hash array', function (assert) {
		const queryHashString = '[]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles invalid JSON gracefully', function (assert) {
		const queryHashString = 'invalid json';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles null workspace_id value', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":null,"operator":"is_in"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles undefined workspace_id value', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":undefined,"operator":"is_in"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles query hash with multiple conditions', function (assert) {
		const queryHashString = '[{"condition":"status","value":"open","operator":"is"},{"condition":"workspace_id","value":["123","456"],"operator":"is_in"},{"condition":"priority","value":"high","operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		const expected = '[{"condition":"status","value":"open","operator":"is"},{"condition":"workspace_id","value":[{"id":"123"},{"id":"456"}],"operator":"is_in"},{"condition":"priority","value":"high","operator":"is"}]';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString does not migrate single string workspace_id value', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":"123","operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		// Tasks service only migrates arrays, not single values
		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString does not migrate single number workspace_id value', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":123,"operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		// Tasks service only migrates arrays, not single values
		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles empty workspace_id array', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":[],"operator":"is_in"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		const expected = '[{"condition":"workspace_id","value":[],"operator":"is_in"}]';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString handles workspace_id with mixed types in array', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":["123",456,true,null],"operator":"is_in"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		const expected = '[{"condition":"workspace_id","value":[{"id":"123"},{"id":456},{"id":true},{"id":null}],"operator":"is_in"}]';
		assert.equal(result, expected);
	});
});
