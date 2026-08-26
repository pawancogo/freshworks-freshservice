import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupWindowMock } from 'ember-window-mock';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import * as moduleViewUtils from 'freshservice/utils/module-view';

module('Unit | Service | tickets-migrate', function (hooks) {
	setupTest(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function () {
		this.service = this.owner.lookup('service:tickets-migrate');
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
			privileges: ['view_tickets'],
			scopes: ['all_tickets']
		};

		// Stub currentAccount and currentUser
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		// Stub getUrlParams utility using sinon
		this.getUrlParamsStub = this.sinon.stub(moduleViewUtils, 'getUrlParams').returns({
			isPresent: true,
			params: {
				query_hash: '[{"condition":"workspace_id","value":"123","operator":"is"}]'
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
			targetName: 'tickets.view.show',
			from: { name: 'tickets.view.index' }
		};
		
		const result = this.service.migrateUrlQueryParams(transition);
		
		assert.false(result, 'Should return false for internal transitions');
		assert.false(this.getUrlParamsStub.called, 'Should not call getUrlParams for internal transitions');
	});

	test('migrateUrlQueryParams returns undefined if feature flag is not enabled', function (assert) {
		// Create a new account without the feature flag
		const TEST_ACCOUNT_WITHOUT_FEATURE = {
			id: 123,
			features: ['itil_modules'],
			temp_features: [],
			hasTempFeature: () => false
		};
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_FEATURE);

		const transition = { targetName: 'tickets.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.strictEqual(result, undefined);
	});

	test('migrateUrlQueryParams returns undefined if route is not tickets.view.show', function (assert) {
		const transition = { targetName: 'tasks.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.strictEqual(result, undefined);
	});

	test('migrateUrlQueryParams returns undefined if no URL params present', function (assert) {
		// Override the stub to return no params
		this.getUrlParamsStub.returns({
			isPresent: false,
			params: {}
		});

		const transition = { targetName: 'tickets.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.strictEqual(result, undefined);
	});

	test('migrateUrlQueryParams returns true and updates URL when query_hash migration is needed', function (assert) {
		assert.expect(4);

		// Override the stub to return query_hash that needs migration
		this.getUrlParamsStub.returns({
			isPresent: true,
			params: {
				query_hash: '[{"condition":"workspace_id","value":"123","operator":"is"}]'
			}
		});

		let updateUrlQueryParamsCalled = false;
		this.service.updateUrlQueryParams = (updatedQueryParams, key) => {
			updateUrlQueryParamsCalled = true;
			assert.equal(key, 'query_hash');
			assert.notEqual(updatedQueryParams, '[{"condition":"workspace_id","value":"123","operator":"is"}]');
		};

		const transition = { targetName: 'tickets.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.true(result);
		assert.true(updateUrlQueryParamsCalled);
	});

	test('migrateUrlQueryParams returns true and updates URL when advanced_query_hash migration is needed', function (assert) {
		assert.expect(5);

		// Override the stub to return advanced_query_hash that needs migration
		this.getUrlParamsStub.returns({
			isPresent: true,
			params: {
				advanced_query_hash: '{"all":[{"condition":"workspace_id","value":"123","operator":"is"}]}'
			}
		});

		let updateUrlQueryParamsCalled = false;
		let capturedParams = null;
		let capturedKey = null;

		this.service.updateUrlQueryParams = (updatedQueryParams, key) => {
			updateUrlQueryParamsCalled = true;
			capturedParams = updatedQueryParams;
			capturedKey = key;
		};

		const transition = { targetName: 'tickets.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.true(result);
		assert.true(updateUrlQueryParamsCalled);
		assert.equal(capturedKey, 'advanced_query_hash');

		// Verify the migration actually happened by checking the updated params
		const migratedParams = JSON.parse(capturedParams);
		const workspaceCondition = migratedParams.all.find(condition => condition.condition === 'workspace_id');
		assert.equal(workspaceCondition.operator, 'is_in', 'Operator should be migrated to is_in');
		assert.deepEqual(workspaceCondition.value, [{id: '123'}], 'Value should be migrated to object array format');
	});

	test('migrateUrlQueryParams returns undefined when no migration needed', function (assert) {
		// Override the stub to return already migrated query_hash
		this.getUrlParamsStub.returns({
			isPresent: true,
			params: {
				query_hash: '[{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"}]'
			}
		});

		const transition = { targetName: 'tickets.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.strictEqual(result, undefined);
	});

	test('migrateUrlQueryParams handles errors gracefully', function (assert) {
		const consoleErrorSpy = this.sinon.spy(console, 'error');

		// Override the stub to throw an error
		this.getUrlParamsStub.throws(new Error('Test error'));

		const transition = { targetName: 'tickets.view.show' };
		const result = this.service.migrateUrlQueryParams(transition);

		assert.strictEqual(result, undefined);
		assert.true(consoleErrorSpy.calledOnce);
	});

	test('_migrateQueryHashString migrates string workspace_id to array format', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":"123","operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		const expected = '[{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"}]';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString migrates number workspace_id to array format', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":123,"operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		const expected = '[{"condition":"workspace_id","value":[{"id":123}],"operator":"is_in"}]';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString does not migrate if workspace_id is already array', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles advanced query hash with string workspace_id', function (assert) {
		const queryHashString = '{"all":[{"condition":"workspace_id","value":"123","operator":"is"}]}';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		const expected = '{"all":[{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"}]}';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString handles advanced query hash with number workspace_id', function (assert) {
		const queryHashString = '{"all":[{"condition":"workspace_id","value":123,"operator":"is"}]}';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		const expected = '{"all":[{"condition":"workspace_id","value":[{"id":123}],"operator":"is_in"}]}';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString handles advanced query hash with already migrated workspace_id', function (assert) {
		const queryHashString = '{"all":[{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"}]}';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles query hash without workspace_id condition', function (assert) {
		const queryHashString = '[{"condition":"status","value":"open","operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles advanced query hash without workspace_id condition', function (assert) {
		const queryHashString = '{"all":[{"condition":"status","value":"open","operator":"is"}]}';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles empty query hash array', function (assert) {
		const queryHashString = '[]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles empty advanced query hash', function (assert) {
		const queryHashString = '{"all":[]}';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles invalid JSON gracefully', function (assert) {
		const queryHashString = 'invalid json';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles invalid advanced query hash JSON gracefully', function (assert) {
		const queryHashString = 'invalid json';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles null workspace_id value', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":null,"operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles undefined workspace_id value', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":undefined,"operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles query hash with multiple conditions', function (assert) {
		const queryHashString = '[{"condition":"status","value":"open","operator":"is"},{"condition":"workspace_id","value":"123","operator":"is"},{"condition":"priority","value":"high","operator":"is"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		const expected = '[{"condition":"status","value":"open","operator":"is"},{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"},{"condition":"priority","value":"high","operator":"is"}]';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString handles advanced query hash with multiple conditions', function (assert) {
		const queryHashString = '{"all":[{"condition":"status","value":"open","operator":"is"},{"condition":"workspace_id","value":"123","operator":"is"},{"condition":"priority","value":"high","operator":"is"}]}';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		const expected = '{"all":[{"condition":"status","value":"open","operator":"is"},{"condition":"workspace_id","value":[{"id":"123"}],"operator":"is_in"},{"condition":"priority","value":"high","operator":"is"}]}';
		assert.equal(result, expected);
	});

	test('_migrateQueryHashString handles workspace_id with array value (should not migrate)', function (assert) {
		const queryHashString = '[{"condition":"workspace_id","value":["123","456"],"operator":"is_in"}]';
		const result = this.service._migrateQueryHashString(queryHashString);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles advanced query hash with array workspace_id value', function (assert) {
		const queryHashString = '{"all":[{"condition":"workspace_id","value":["123","456"],"operator":"is_in"}]}';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles non-array query hash for advanced', function (assert) {
		const queryHashString = '{"condition":"workspace_id","value":"123","operator":"is"}';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		assert.equal(result, queryHashString);
	});

	test('_migrateQueryHashString handles advanced query hash without all property', function (assert) {
		const queryHashString = '{"condition":"workspace_id","value":"123","operator":"is"}';
		const result = this.service._migrateQueryHashString(queryHashString, true);

		assert.equal(result, queryHashString);
	});
});
