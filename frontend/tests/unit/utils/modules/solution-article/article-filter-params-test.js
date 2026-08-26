import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { resolveStatusFilter, applyStatusFilterParams } from 'freshservice/utils/modules/solution-article/article-filter-params';

module('Unit | Utility | modules/solution-article/article-filter-params', function (hooks) {
	setupTest(hooks);

	test('resolveStatusFilter | Should return all flags as false and empty statusFromUrl when no params are given', function (assert) {
		const result = resolveStatusFilter({});
		assert.equal(result.statusFromUrl, '');
		assert.false(result.hasExplicitStatus);
		assert.false(result.hasReviewDateFilter);
		assert.false(result.filterApplied);
	});

	test('resolveStatusFilter | Should correctly derive all filter flags and trim status whitespace when both params are provided', function (assert) {
		const result = resolveStatusFilter({ status: ' 1,2 ', review_status: 'past' });
		assert.equal(result.statusFromUrl, '1,2');
		assert.true(result.hasExplicitStatus);
		assert.true(result.hasReviewDateFilter);
		assert.true(result.filterApplied);
	});

	test('applyStatusFilterParams | Should not set any filter keys on serializedParams when no filters are active', function (assert) {
		const serializedParams = {};
		applyStatusFilterParams(serializedParams, {});
		assert.deepEqual(serializedParams, {});
	});

	test('applyStatusFilterParams | Should set status_filter, status, and review_status on serializedParams when both filters are provided', function (assert) {
		const serializedParams = {};
		applyStatusFilterParams(serializedParams, { status: '1,2', review_status: 'past' });
		assert.true(serializedParams['status_filter']);
		assert.equal(serializedParams['status'], '1,2');
		assert.equal(serializedParams['review_status'], 'past');
	});
});
