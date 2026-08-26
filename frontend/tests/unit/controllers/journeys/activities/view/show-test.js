import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Controller | journeys/activities/view/show', function (hooks) {
  setupTest(hooks);

  hooks.beforeEach(function () {
    this.controller = this.owner.lookup('controller:journeys/activities/view/show');
  });

  test('it exists', function (assert) {
    assert.ok(this.controller);
  });

  test('resetViewQueryParams resets query params correctly', function (assert) {
    this.controller.page = 2;
    this.controller.per_page = 20;
    this.controller.order_by = 'name';
    this.controller.order_type = 'asc';
    this.controller.query_hash = 'hash';
    this.controller.advanced_query_hash = 'advanced_hash';

    this.controller.resetViewQueryParams();

    assert.equal(this.controller.page, 1, 'page is reset to 1');
    assert.equal(this.controller.per_page, undefined, 'per_page is reset to undefined');
    assert.equal(this.controller.order_by, undefined, 'order_by is reset to undefined');
    assert.equal(this.controller.order_type, undefined, 'order_type is reset to undefined');
    assert.equal(this.controller.query_hash, undefined, 'query_hash is reset to undefined');
    assert.equal(this.controller.advanced_query_hash, undefined, 'advanced_query_hash is reset to undefined');
  });
});
