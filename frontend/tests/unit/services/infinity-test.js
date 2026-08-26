import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Service | infinity-bi-directional', function (hooks) {
  setupTest(hooks);

  test('it loads pages unidirectionally by default', function (assert) {
    let service = this.owner.lookup('service:infinity');
    let mockInfinityModel = {
      isBirectional: false,
      currentPage: 1,
      lastKnownPage: 1,
      leastKnownPage: 1,
      _totalPages: 5,
    };

    service.infinityLoad(mockInfinityModel);

    assert.strictEqual(mockInfinityModel.currentPage, 1, 'Current page remains unchanged for unidirectional loading');
  });

  test('it correctly loads next page in bidirectional mode', function (assert) {
    let service = this.owner.lookup('service:infinity');
    let mockInfinityModel = {
      isBirectional: true,
      currentPage: 1,
      lastKnownPage: 1,
      leastKnownPage: 1,
      _totalPages: 5,
    };

    service.infinityLoad(mockInfinityModel);

    assert.strictEqual(mockInfinityModel.currentPage, 1, 'Current page remains at the last known page');
    assert.strictEqual(mockInfinityModel.lastKnownPage, 2, 'Last known page is updated');
  });

  test('it correctly loads previous page in bidirectional mode', function (assert) {
    let service = this.owner.lookup('service:infinity');
    let mockInfinityModel = {
      isBirectional: true,
      currentPage: 3,
      lastKnownPage: 3,
      leastKnownPage: 2,
      _totalPages: 5,
      canLoadPrevPage: true,
    };

    service.infinityLoad(mockInfinityModel, -1);

    assert.strictEqual(mockInfinityModel.currentPage, 2, 'Current page moves to the least known page');
    assert.strictEqual(mockInfinityModel.leastKnownPage, 1, 'Least known page is updated');
    assert.false(mockInfinityModel.canLoadPrevPage, 'Previous page loading is disabled when reaching page 1');
  });

  test('it prevents loading previous page below page 1', function (assert) {
    let service = this.owner.lookup('service:infinity');
    let mockInfinityModel = {
      isBirectional: true,
      currentPage: 1,
      lastKnownPage: 1,
      leastKnownPage: 1,
      _totalPages: 5,
      canLoadPrevPage: true,
    };

    service.infinityLoad(mockInfinityModel, -1);

    assert.strictEqual(mockInfinityModel.currentPage, 1, 'Current page does not go below 1');
    assert.false(mockInfinityModel.canLoadPrevPage, 'Previous page loading is disabled');
  });

  test('it prevents loading beyond total pages', function (assert) {
    let service = this.owner.lookup('service:infinity');
    let mockInfinityModel = {
      isBirectional: true,
      currentPage: 4,
      lastKnownPage: 4,
      leastKnownPage: 2,
      _totalPages: 4,
    };

    service.infinityLoad(mockInfinityModel);

    assert.strictEqual(mockInfinityModel.currentPage, 4, 'Current page does not exceed total pages');
    assert.strictEqual(mockInfinityModel.lastKnownPage, 4, 'Last known page remains unchanged');
  });
});
