import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';
import * as commonUtils from 'freshservice/utils/common';
import MspCatalogRequestItemsController from 'freshservice/msp/controllers/catalog/request-items/index';

module('MSP_ENV: Unit | Controller | catalog/request-items/index', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  let controller;

  hooks.beforeEach(function() {
    this.owner.register('controller:catalog/request-items/index', MspCatalogRequestItemsController);
    controller = this.owner.lookup('controller:catalog/request-items/index');

    // Mock getStickyTopOffset to control return values for testing
    this.getStickyTopOffsetStub = sinon.stub(commonUtils, 'getStickyTopOffset').callsFake((offset) => {
      // Simulate banner height additions
      return offset + 40; // Add simulated banner height
    });
  });

  hooks.afterEach(function() {
    this.getStickyTopOffsetStub.restore();
  });

  test('workspaceSearchUrl returns proper URL', function(assert) {
    assert.strictEqual(controller.workspaceSearchUrl, '/search/autocomplete/workspaces?state=active', 
      'workspaceSearchUrl should return proper url');
  });

  test('MSP_ENV: canRenderQuickActions returns true in MSP mode', function(assert) {
    // Act & Assert - MSP controller should enable quick actions
    assert.true(controller.canRenderQuickActions, 
      'canRenderQuickActions should return true in MSP mode');
  });

  test('MSP_ENV: stickyTop calculation includes quick actions height when enabled', function(assert) {
    // Arrange - Ensure canRenderQuickActions returns true
    assert.true(controller.canRenderQuickActions, 
      'Quick actions should be enabled');

    // Act - Get sticky top calculation
    const stickyTop = controller.stickyTop;

    // Assert - Should call getStickyTopOffset with base height + quick actions height
    assert.ok(this.getStickyTopOffsetStub.called, 
      'getStickyTopOffset should be called');
    
    const callArgs = this.getStickyTopOffsetStub.getCall(0).args[0];
    assert.equal(callArgs, 64 + 78, 
      'Should call getStickyTopOffset with base height (64) + quick actions height (78)');
    
    assert.equal(stickyTop, 64 + 78 + 40, 
      'Should return calculated sticky top including quick actions and banner height');
  });

  test('MSP_ENV: stickyQuickActionsTop calculation for quick actions positioning', function(assert) {
    // Act - Get sticky quick actions top calculation
    const stickyQuickActionsTop = controller.stickyQuickActionsTop;

    // Assert - Should call getStickyTopOffset with base height only
    assert.ok(this.getStickyTopOffsetStub.called, 
      'getStickyTopOffset should be called');
    
    const callArgs = this.getStickyTopOffsetStub.getCall(0).args[0];
    assert.equal(callArgs, 64, 
      'Should call getStickyTopOffset with base height (64) for quick actions');
    
    assert.equal(stickyQuickActionsTop, 64 + 40, 
      'Should return calculated sticky top for quick actions positioning');
  });

  test('MSP_ENV: onWorkspaceChange action updates selectedWorkspace', function(assert) {
    // Arrange
    const mockWorkspace = { id: 2, name: 'Amazon Client' };
    
    // Act - Call onWorkspaceChange action
    controller.onWorkspaceChange(null, 'selectedWorkspace', mockWorkspace);

    // Assert - selectedWorkspace should be updated
    assert.deepEqual(controller.selectedWorkspace, mockWorkspace,
      'selectedWorkspace should be updated with new workspace');

    // Test with different workspace
    const anotherWorkspace = { id: 3, name: 'Microsoft Client' };
    controller.onWorkspaceChange(null, 'selectedWorkspace', anotherWorkspace);
    
    assert.deepEqual(controller.selectedWorkspace, anotherWorkspace,
      'selectedWorkspace should update to new value');
  });

  test('MSP_ENV: onWorkspaceChange handles null workspace values', function(assert) {
    // Arrange - Set initial workspace
    controller.selectedWorkspace = { id: 2, name: 'Amazon Client' };

    // Act - Clear workspace selection
    controller.onWorkspaceChange(null, 'selectedWorkspace', null);

    // Assert - Should handle null gracefully
    assert.equal(controller.selectedWorkspace, null,
      'selectedWorkspace should be set to null when cleared');
  });

  test('MSP_ENV: controller extends parent functionality correctly', function(assert) {
    // Verify MSP-specific properties
    assert.true(controller.canRenderQuickActions,
      'Should override canRenderQuickActions to true in MSP');

    // Verify inherited properties from parent
    assert.ok(controller.queryParams, 'Should inherit query params from parent');
    assert.ok(controller.router, 'Should have router service');
    assert.ok(controller.intl, 'Should have intl service');
    assert.ok(controller.currentAccount, 'Should have currentAccount service');

    // Verify inherited methods work
    assert.equal(typeof controller.updateRouteSearchTerm, 'function',
      'Should inherit updateRouteSearchTerm method');
    assert.equal(typeof controller.clearRouteCategory, 'function',
      'Should inherit clearRouteCategory method');
  });
});
