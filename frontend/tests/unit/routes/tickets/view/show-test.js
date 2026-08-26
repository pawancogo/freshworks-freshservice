import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import sinon from 'sinon';

module('Unit | Route | tickets/view/show', function(hooks) {
  setupTest(hooks);

  let route, mockTicketsService, mockCurrentAccount, mockStore, mockView;

  hooks.beforeEach(function() {
    route = this.owner.lookup('route:tickets/view/show');

    // Mock services
    mockTicketsService = this.owner.lookup('service:tickets');
    mockCurrentAccount = this.owner.lookup('service:current-account');
    mockStore = this.owner.lookup('service:store');

    // Mock view object
    mockView = {
      id: 'test-view-id',
      queryHash: [],
      advancedQueryHash: null,
      hasDirtyAttributes: false,
      rollbackAttributes: sinon.stub()
    };

    // Set properties on this context
    setProperties(this, {
      route,
      mockTicketsService,
      mockCurrentAccount,
      mockStore,
      mockView
    });

    // Stub the getView method
    sinon.stub(route, 'getView').resolves(mockView);
  });

  hooks.afterEach(function() {
    sinon.restore();
  });

  test('it exists', function(assert) {
    assert.ok(route);
  });

  module('model method', function() {
    test('should return params and view for successful execution', async function(assert) {
      // Arrange
      const params = {
        view: 'test-view-id',
        page: 1,
        per_page: 25,
        query_hash: null,
        advanced_query_hash: null,
        default_query: null
      };

      // Act
      const result = await route.model(params);

      // Assert
      assert.ok(route.getView.calledOnceWith('test-view-id'), 'getView called with correct view id');
      assert.deepEqual(result.params, params, 'params returned correctly');
      assert.equal(result.view, mockView, 'view returned correctly');
    });

    test('should handle getView returning null', async function(assert) {
      // Arrange
      route.getView.resolves(null);
      const params = { view: 'non-existent-view' };

      // Act
      const result = await route.model(params);

      // Assert
      assert.deepEqual(result.params, params, 'params returned even when view is null');
      assert.equal(result.view, null, 'null view returned correctly');
    });

    test('should not modify behavior when default_query is not 1', async function(assert) {
      // Arrange
      const params = {
        view: 'test-view-id',
        query_hash: '{"condition":"status","value":"open"}',
        default_query: '0'
      };

      // Act
      const result = await route.model(params);

      // Assert
      assert.ok(route.getView.calledOnceWith('test-view-id'), 'getView called correctly');
      assert.deepEqual(result.params, params, 'params returned correctly');
      assert.equal(result.view, mockView, 'view returned correctly');
    });

    test('should handle params with advanced_query_hash', async function(assert) {
      // Arrange
      const params = {
        view: 'test-view-id',
        advanced_query_hash: '{"all":[{"condition":"status","value":"open"}]}',
        default_query: '1'
      };

      // Act
      const result = await route.model(params);

      // Assert
      assert.ok(route.getView.calledOnceWith('test-view-id'), 'getView called with correct view id');
      assert.deepEqual(result.params, params, 'params with advanced_query_hash returned correctly');
      assert.equal(result.view, mockView, 'view returned correctly');
    });

    test('should handle params with pagination parameters', async function(assert) {
      // Arrange
      const params = {
        view: 'test-view-id',
        page: 2,
        per_page: 50,
        order_by: 'created_at',
        order_type: 'desc'
      };

      // Act
      const result = await route.model(params);

      // Assert
      assert.ok(route.getView.calledOnceWith('test-view-id'), 'getView called with correct view id');
      assert.deepEqual(result.params, params, 'pagination params returned correctly');
      assert.equal(result.view, mockView, 'view returned correctly');
    });

    test('should handle empty params object', async function(assert) {
      // Arrange
      const params = {};

      // Act
      const result = await route.model(params);

      // Assert
      assert.ok(route.getView.calledOnceWith(undefined), 'getView called with undefined view id');
      assert.deepEqual(result.params, params, 'empty params returned correctly');
      assert.equal(result.view, mockView, 'view returned correctly');
    });

    test('should propagate errors from getView', async function(assert) {
      assert.expect(1);

      // Arrange
      const error = new Error('View not found');
      route.getView.rejects(error);
      const params = { view: 'invalid-view-id' };

      // Act & Assert
      try {
        await route.model(params);
        assert.ok(false, 'Expected error to be thrown');
      } catch (thrownError) {
        assert.equal(thrownError, error, 'Error propagated correctly');
      }
    });

    test('should handle special view ids', async function(assert) {
      assert.expect(12); // 4 view IDs × 3 assertions per iteration

      // Arrange
      const specialViewIds = ['new_and_my_open', 'spam', 'deleted', 'archived_tickets'];

      for (const viewId of specialViewIds) {
        route.getView.resetHistory();
        const params = { view: viewId };

        // Act
        const result = await route.model(params);

        // Assert
        assert.ok(route.getView.calledOnceWith(viewId), `getView called with special view id: ${viewId}`);
        assert.deepEqual(result.params, params, `params returned correctly for view: ${viewId}`);
        assert.equal(result.view, mockView, `view returned correctly for view: ${viewId}`);
      }
    });

    test('should handle numeric view id', async function(assert) {
      // Arrange
      const params = { view: '12345' };

      // Act
      const result = await route.model(params);

      // Assert
      assert.ok(route.getView.calledOnceWith('12345'), 'getView called with numeric view id as string');
      assert.deepEqual(result.params, params, 'params returned correctly');
      assert.equal(result.view, mockView, 'view returned correctly');
    });

  });
});
