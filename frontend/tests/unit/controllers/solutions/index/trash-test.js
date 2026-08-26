import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { settled } from '@ember/test-helpers';

module('Unit | Controller | solutions/index/trash', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.controller = this.owner.lookup('controller:solutions/index/trash');
	});

	test('it exists', function (assert) {
		assert.ok(this.controller);
	});

	test('normalizeQueryParams resets invalid tab, sort_by, dir and page to defaults', function (assert) {
		this.controller.tab = 'invalid_tab';
		this.controller.sort_by = 'invalid_sort';
		this.controller.dir = 'invalid_dir';
		this.controller.page = 0;

		this.controller.normalizeQueryParams();

		assert.strictEqual(this.controller.tab, 'articles', 'tab reset to default');
		assert.strictEqual(this.controller.sort_by, 'updated_at', 'sort_by reset to default');
		assert.strictEqual(this.controller.dir, 'desc', 'dir reset to default');
		assert.strictEqual(this.controller.page, 1, 'page reset to 1 via toValidPage');
	});

	test('normalizeQueryParams normalizes NaN page to 1', function (assert) {
		this.controller.page = Number.NaN;

		this.controller.normalizeQueryParams();

		assert.strictEqual(this.controller.page, 1, 'NaN page becomes 1');
	});

	test('[test-id: 61803559] onPageChange updates page with valid value', function (assert) {
		this.controller.onPageChange({ page: 2 });
		assert.strictEqual(this.controller.page, 2, 'page set to 2');
	});

	test('onPageChange normalizes invalid page to 1', function (assert) {
		this.controller.onPageChange({ page: -1 });
		assert.strictEqual(this.controller.page, 1, 'negative page becomes 1');
		this.controller.onPageChange({ page: 0 });
		assert.strictEqual(this.controller.page, 1, 'zero page becomes 1');
	});

	test('[test-id: 61803559] onSort updates page, sort_by and dir when provided', function (assert) {
		this.controller.onSort({ page: 2, sortBy: 'updated_at', dir: 'asc' });
		assert.strictEqual(this.controller.page, 2, 'page updated');
		assert.strictEqual(this.controller.sort_by, 'updated_at', 'sort_by updated');
		assert.strictEqual(this.controller.dir, 'asc', 'dir updated');
	});

	test('onSort normalizes invalid page to 1 when page is provided', function (assert) {
		this.controller.onSort({ page: 0, sortBy: 'updated_at', dir: 'desc' });
		assert.strictEqual(this.controller.page, 1, 'invalid page becomes 1');
	});

	test('onSort ignores null/undefined page', function (assert) {
		this.controller.page = 2;
		this.controller.onSort({ sortBy: 'updated_at', dir: 'asc' });
		assert.strictEqual(this.controller.page, 2, 'page unchanged when not provided');
	});

	test('[test-id: 61803559] onTabChange updates tab and resets query params after run loop', async function (assert) {
		this.controller.tab = 'articles';
		this.controller.page = 2;
		this.controller.sort_by = 'updated_at';
		this.controller.dir = 'asc';

		this.controller.onTabChange('folders');
		await settled();

		assert.strictEqual(this.controller.tab, 'folders', 'tab updated');
		assert.strictEqual(this.controller.page, 1, 'page reset');
		assert.strictEqual(this.controller.sort_by, 'updated_at', 'sort_by reset');
		assert.strictEqual(this.controller.dir, 'desc', 'dir reset');
	});
});
