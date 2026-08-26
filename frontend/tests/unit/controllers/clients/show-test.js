import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';

module('Unit | Controller | clients/show', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let controller = this.owner.lookup('controller:clients/show');
    assert.ok(controller);
  });

  test('it has the correct queryParams', function(assert) {
    let controller = this.owner.lookup('controller:clients/show');
    assert.deepEqual(controller.queryParams, ['current_tab', 'per_page', 'page', 'order_by', 'order_type', 'selected_item', 'state'], 'queryParams property is correct');
  });

  test('resetViewQueryParams resets query parameters to their default values', function (assert) {
    assert.expect(5);

    // Get the controller instance
    let controller = this.owner.lookup('controller:clients/view/show');

    // Set initial values for the tracked properties
    controller.page = 5;
    controller.order_by = 'created_at';
    controller.order_type = 'desc';
    controller.query_hash = 'some-query-hash';
    controller.advanced_query_hash = 'advanced-query-hash';
    controller.default_query = 'default-query';

    // Call the resetViewQueryParams action
    controller.resetViewQueryParams();

    // Assert that all properties are reset to their default values
    assert.strictEqual(controller.page, 1, 'Page is reset to 1');
    assert.strictEqual(controller.order_by, undefined, 'order_by is reset to undefined');
    assert.strictEqual(controller.order_type, undefined, 'order_type is reset to undefined');
    assert.strictEqual(controller.query_hash, undefined, 'query_hash is reset to undefined');
    assert.strictEqual(controller.advanced_query_hash, undefined, 'advanced_query_hash is reset to undefined');
  });

  test('resetParamsAndData resets query parameters and unloads related data', function (assert) {
    assert.expect(5);

    let route = this.owner.lookup('route:clients/show');
    let controller = {
      setProperties: sinon.spy(),
    };

    route.resetParamsAndData(controller);

    assert.ok(
      controller.setProperties.calledOnce,
      'setProperties is called once on the controller'
    );
    assert.deepEqual(
      controller.setProperties.firstCall.args[0],
      {
        current_tab: null,
        selected_item: null,
        per_page: null,
        page: null,
        order_by: null,
        order_type: null,
        state: null,
      },
      'Query parameters are reset correctly'
    );

    let store = route.store;
    sinon.spy(store, 'unloadAll');

    route.resetParamsAndData(controller);

    assert.ok(
      store.unloadAll.calledWith('requester'),
      'Requester data is unloaded from the store'
    );
    assert.ok(
      store.unloadAll.calledWith('location'),
      'Location data is unloaded from the store'
    );
    assert.ok(
      store.unloadAll.calledWith('department'),
      'Department data is unloaded from the store'
    );

    store.unloadAll.restore();
  });

  test('resetController calls resetParamsAndData when exiting the route', function (assert) {
    assert.expect(2);

    let route = this.owner.lookup('route:clients/show');
    let controller = {
      setProperties: sinon.spy(),
    };

    sinon.spy(route, 'resetParamsAndData');

    route.resetController(controller, true);

    assert.ok(
      route.resetParamsAndData.calledOnce,
      'resetParamsAndData is called when exiting the route'
    );
    assert.ok(
      route.resetParamsAndData.calledWith(controller),
      'resetParamsAndData is called with the correct controller'
    );

    route.resetParamsAndData.restore();
  });

  test('resetController does not call resetParamsAndData when not exiting the route', function (assert) {
    assert.expect(1);

    let route = this.owner.lookup('route:clients/show');
    let controller = {
      setProperties: sinon.spy(),
    };

    sinon.spy(route, 'resetParamsAndData');

    route.resetController(controller, false);

    assert.notOk(
      route.resetParamsAndData.called,
      'resetParamsAndData is not called when not exiting the route'
    );

    route.resetParamsAndData.restore();
  });

});