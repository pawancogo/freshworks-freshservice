import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { defaultBasicQueryHash } from 'freshservice/utils/advanced-view-query-form';
import { WORKSPACE_GLOBAL_FILTER, WORKSPACE_PRIMARY_FILTER } from 'freshservice/constants/common/form-field-configs/default';

module('Unit | Utility | advanced-view-query-form', function (hooks) {
	setupTest(hooks);

	test('defaultBasicQueryHash adds WORKSPACE_GLOBAL_FILTER when advancedQueryHash is not available and in multi-workspace mode', function (assert) {
		const currentAccount = {
			isMultiWorkspaceMode: true,
			isSingleWsMode: false,
		};

		const result = defaultBasicQueryHash(null, currentAccount, false);

		// Should have the default created_at filter and workspace filter
		assert.equal(result.length, 2, 'Should have 2 filters');
		assert.equal(result[0].condition, 'created_at', 'First filter should be created_at');
		assert.equal(result[1].condition, 'workspace_id', 'Second filter should be workspace_id');
		assert.deepEqual(result[1], WORKSPACE_GLOBAL_FILTER, 'Should use WORKSPACE_GLOBAL_FILTER');
	});

	test('defaultBasicQueryHash adds WORKSPACE_PRIMARY_FILTER when advancedQueryHash is not available and in single workspace mode', function (assert) {
		// Mock currentAccount to be in single workspace mode
		const currentAccount = {
			isMultiWorkspaceMode: false,
			isSingleWsMode: true,
		};

		const result = defaultBasicQueryHash(null, currentAccount, false);

		// Should have the default created_at filter and workspace filter
		assert.equal(result.length, 2, 'Should have 2 filters');
		assert.equal(result[0].condition, 'created_at', 'First filter should be created_at');
		assert.equal(result[1].condition, 'workspace_id', 'Second filter should be workspace_id');
		assert.deepEqual(result[1], WORKSPACE_PRIMARY_FILTER, 'Should use WORKSPACE_PRIMARY_FILTER');
	});

	test('defaultBasicQueryHash adds WORKSPACE_GLOBAL_FILTER with is_in operator when workspace is multi-select and in multi-workspace mode', function (assert) {
		const currentAccount = {
			isMultiWorkspaceMode: true,
			isSingleWsMode: false,
		};
		const isWorkspaceMultiSelectField = true;

		const result = defaultBasicQueryHash(null, currentAccount, isWorkspaceMultiSelectField);

		// Should have the default created_at filter and workspace filter with is_in operator
		assert.equal(result.length, 2, 'Should have 2 filters');
		assert.equal(result[0].condition, 'created_at', 'First filter should be created_at');
		assert.equal(result[1].condition, 'workspace_id', 'Second filter should be workspace_id');
		assert.equal(result[1].operator, 'is_in', 'Should use is_in operator when workspace is multi-select');
	});

	test('defaultBasicQueryHash adds WORKSPACE_PRIMARY_FILTER with is_in operator when workspace is multi-select and in single workspace mode', function (assert) {
		// Mock currentAccount to be in single workspace mode
		const currentAccount = {
			isMultiWorkspaceMode: false,
			isSingleWsMode: true,
		};
		const isWorkspaceMultiSelectField = true;

		const result = defaultBasicQueryHash(null, currentAccount, isWorkspaceMultiSelectField);

		// Should have the default created_at filter and workspace filter with is_in operator
		assert.equal(result.length, 2, 'Should have 2 filters');
		assert.equal(result[0].condition, 'created_at', 'First filter should be created_at');
		assert.equal(result[1].condition, 'workspace_id', 'Second filter should be workspace_id');
		assert.equal(result[1].operator, 'is_in', 'Should use is_in operator when workspace is multi-select');
	});
});
