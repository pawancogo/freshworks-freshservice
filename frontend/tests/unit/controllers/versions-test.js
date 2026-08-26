import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Controller | article-version', function (hooks) {
  setupTest(hooks);

  test('it has the correct queryParams', function (assert) {
    let controller = this.owner.lookup('controller:solutions/articles/versions');
    assert.deepEqual(controller.queryParams, ['version_id'], 'Query params should include version_id');
  });

  test('it initializes version_id as null', function (assert) {
    let controller = this.owner.lookup('controller:solutions/articles/versions');
    assert.strictEqual(controller.version_id, null, 'version_id should be initialized as null');
  });

  test('resetQueryParams action sets version_id to null', function (assert) {
    let controller = this.owner.lookup('controller:solutions/articles/versions');
    controller.version_id = '123'; 
    controller.resetQueryParams();
    assert.strictEqual(controller.version_id, null, 'resetQueryParams should reset version_id to null');
  });
});
