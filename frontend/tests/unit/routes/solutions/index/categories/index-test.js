import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Route | solutions/index/categories/index', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let route = this.owner.lookup('route:solutions/index/categories/index');
    assert.ok(route, 'Route exists');
  });

	test('mergeParams: should serialize included_workspaces query params', function(assert) {
		let route = this.owner.lookup('route:solutions/index/categories/index');
		let params = {
			page: 1,
			sort_by: 'title',
			category_id: 1,
			dir: 'asc',
			included_workspaces: '1,2,3',
		};
		let result = route.mergeParams(params);
		assert.deepEqual(result, {
			page: 1,
			sort_by: 'title',
			category_id: 1,
			dir: 'asc',
			included_workspaces: '1,2,3',
		}, 'Included workspaces is serialized correctly');
	});

	test('mergeParams: should serialize excluded_workspaces query params', function(assert) {
		let route = this.owner.lookup('route:solutions/index/categories/index');
		let params = {
			page: 1,
			sort_by: 'title',
			category_id: 1,
			dir: 'asc',
			excluded_workspaces: '1,2,3',
		};
		let result = route.mergeParams(params);
		assert.deepEqual(result, {
			page: 1,
			sort_by: 'title',
			category_id: 1,
			dir: 'asc',
			excluded_workspaces: '1,2,3',
		}, 'Excluded workspaces is serialized correctly');
	});
});
