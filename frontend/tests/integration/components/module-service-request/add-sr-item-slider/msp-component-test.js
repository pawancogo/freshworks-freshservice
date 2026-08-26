import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { set } from '@ember/object';

const TEST_USER = {
  userEmail: 'sample@freshservice.com'
};

module('MSP_ENV: Integration | Component | module-service-request/add-sr-item-slider', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function() {
    // Load test fixtures
    this.server.loadFixtures('service-categories');
    this.server.loadFixtures('service-items');
    this.server.loadFixtures('tickets');

    // Setup stores and user
    this.store = this.owner.lookup('service:store');
    stubCurrentUser(TEST_USER);
    set(this, 'store', this.owner.lookup('service:store'));

    // Create MSP workspace data
    this.server.create('workspace', { 
      id: 1, 
      name: 'Global Workspace' 
    });
    this.server.create('workspace', { 
      id: 2, 
      name: 'Amazon Client',
      state: 'active'
    });
    this.server.create('workspace', { 
      id: 3, 
      name: 'Microsoft Client',
      state: 'active'
    });

    // Mock API endpoint to track parameters
    this.server.get('/api/_/catalog/service-items', (schema, request) => {
      this.lastAPICall = {
        workspace_id: request.queryParams.workspace_id,
        applicable_to_workspace_id: request.queryParams.applicable_to_workspace_id,
        filter: request.queryParams.filter,
        queryParams: request.queryParams
      };

      return {
        service_items: schema.serviceItems.all().models,
        meta: { total_count: 10 }
      };
    });

    // Setup service request model
    const serviceRequest = this.store.findRecord('ticket', 12);
    this.set('model', serviceRequest);
    this.set('mockFunction', () => {});

    // Initialize API call tracking
    this.lastAPICall = null;
  });

  hooks.afterEach(function() {
    this.owner.destroy('service:store');
  });

  test('MSP_ENV: FS-300116 AC: passes selectedWorkspaceId from srWorkspaceFilter to ModuleServiceRequest::List', async function(assert) {
    // Arrange - Set up srWorkspaceFilter with workspace ID
    this.set('srWorkspaceFilter', {
      workspace: 2
    });

    await render(hbs`
      <ModuleServiceRequest::AddSrItemSlider
        @showAddItemModal={{true}}
        @model={{this.model}}
        @isAddItemRequest={{true}}
        @isAddChildSRRequest={{false}}
        @onCancel={{this.mockFunction}}
        @srWorkspaceFilter={{this.srWorkspaceFilter}}
      />
    `);

    // Wait for component to make API calls
    await new Promise(resolve => setTimeout(resolve, 100));

    // Assert - Verify that selectedWorkspaceId is passed correctly in MSP mode
    assert.ok(this.lastAPICall, 'API call was made');
    assert.equal(this.lastAPICall.applicable_to_workspace_id, '2', 
      'Should pass srWorkspaceFilter.workspace as applicable_to_workspace_id in MSP mode');
    assert.equal(this.lastAPICall.workspace_id, '1', 
      'Should set workspace_id to 1 in MSP mode');
  });

  test('MSP_ENV: FS-300116 AC: handles missing srWorkspaceFilter gracefully', async function(assert) {
    // Arrange - No srWorkspaceFilter provided
    this.set('srWorkspaceFilter', null);

    await render(hbs`
      <ModuleServiceRequest::AddSrItemSlider
        @showAddItemModal={{true}}
        @model={{this.model}}
        @isAddItemRequest={{true}}
        @isAddChildSRRequest={{false}}
        @onCancel={{this.mockFunction}}
        @srWorkspaceFilter={{this.srWorkspaceFilter}}
      />
    `);

    // Wait for component to make API calls
    await new Promise(resolve => setTimeout(resolve, 100));

    // Assert - Should handle null srWorkspaceFilter without errors, defaulting to Global Workspace
    assert.ok(this.lastAPICall, 'API call was made even without srWorkspaceFilter');
    assert.equal(this.lastAPICall.applicable_to_workspace_id, '1', 
      'Should default applicable_to_workspace_id to 1 (Global Workspace) when srWorkspaceFilter is null in MSP mode');
  });

  test('MSP_ENV: FS-300116 AC: handles empty srWorkspaceFilter object', async function(assert) {
    // Arrange - Empty srWorkspaceFilter object
    this.set('srWorkspaceFilter', {});

    await render(hbs`
      <ModuleServiceRequest::AddSrItemSlider
        @showAddItemModal={{true}}
        @model={{this.model}}
        @isAddItemRequest={{true}}
        @isAddChildSRRequest={{false}}
        @onCancel={{this.mockFunction}}
        @srWorkspaceFilter={{this.srWorkspaceFilter}}
      />
    `);

    // Wait for component to make API calls
    await new Promise(resolve => setTimeout(resolve, 100));

    // Assert - Should handle empty object without errors, defaulting to Global Workspace
    assert.ok(this.lastAPICall, 'API call was made with empty srWorkspaceFilter');
    assert.equal(this.lastAPICall.applicable_to_workspace_id, '1', 
      'Should default applicable_to_workspace_id to 1 (Global Workspace) when workspace property is missing in MSP mode');
  });

  test('MSP_ENV: FS-300116 AC: srWorkspaceFilter works with child SR requests', async function(assert) {
    // Arrange - Set up for child SR request with workspace filter
    this.set('srWorkspaceFilter', {
      workspace: 3
    });

    await render(hbs`
      <ModuleServiceRequest::AddSrItemSlider
        @showAddItemModal={{true}}
        @model={{this.model}}
        @isAddItemRequest={{false}}
        @isAddChildSRRequest={{true}}
        @newChildSR={{true}}
        @setNewChildSR={{this.mockFunction}}
        @onCancel={{this.mockFunction}}
        @srWorkspaceFilter={{this.srWorkspaceFilter}}
      />
    `);

    // Wait for component to make API calls
    await new Promise(resolve => setTimeout(resolve, 100));

    // Assert - Should work correctly with child SR requests
    assert.ok(this.lastAPICall, 'API call was made for child SR request');
    assert.equal(this.lastAPICall.applicable_to_workspace_id, '3', 
      'Should pass workspace filter for child SR requests');
    assert.equal(this.lastAPICall.filter, 'non_create_child',
      'Should apply correct filter for child SR requests');
  });

  test('MSP_ENV: FS-300116 AC: workspace filter affects service item filtering correctly', async function(assert) {
    // Arrange - Set up workspace filter for service items
    this.set('srWorkspaceFilter', {
      workspace: 2
    });

    await render(hbs`
      <ModuleServiceRequest::AddSrItemSlider
        @showAddItemModal={{true}}
        @model={{this.model}}
        @isAddItemRequest={{true}}
        @shouldShowLoanerItems={{false}}
        @onCancel={{this.mockFunction}}
        @srWorkspaceFilter={{this.srWorkspaceFilter}}
      />
    `);

    // Wait for component to make API calls
    await new Promise(resolve => setTimeout(resolve, 100));

    // Assert - Should apply workspace filtering to service items
    assert.ok(this.lastAPICall, 'API call was made');
    assert.equal(this.lastAPICall.applicable_to_workspace_id, '2',
      'Should filter service items by workspace in MSP mode');
    assert.equal(this.lastAPICall.filter, 'permanent_non_bundle',
      'Should apply correct base filter for non-loaner items');
  });

  test('MSP_ENV: FS-300116 AC: component renders with MSP workspace configuration', async function(assert) {
    // Arrange - Set up complete MSP configuration
    this.set('srWorkspaceFilter', {
      workspace: 2
    });

    await render(hbs`
      <ModuleServiceRequest::AddSrItemSlider
        @showAddItemModal={{true}}
        @model={{this.model}}
        @isAddItemRequest={{true}}
        @isAddChildSRRequest={{false}}
        @onCancel={{this.mockFunction}}
        @srWorkspaceFilter={{this.srWorkspaceFilter}}
      />
    `);

    // Assert - Component should render successfully with MSP configuration
    assert.dom('.add-req-item-modal').exists('Modal should be rendered');
    assert.dom('.list-items-in-slider').exists('Service item list should be rendered');
    assert.dom('#category-dropdown-container').exists('Category dropdown container should be present');
    
    // Verify no JavaScript errors occurred
    assert.ok(true, 'Component renders successfully with MSP workspace filter configuration');
  });

  test('MSP_ENV: FS-300116 AC: preserves existing slider functionality with workspace filter', async function(assert) {
    // Arrange - Test that existing functionality still works
    this.set('srWorkspaceFilter', {
      workspace: 2
    });

    await render(hbs`
      <ModuleServiceRequest::AddSrItemSlider
        @showAddItemModal={{true}}
        @model={{this.model}}
        @isAddItemRequest={{true}}
        @isAddChildSRRequest={{false}}
        @shouldShowLoanerItems={{true}}
        @onCancel={{this.mockFunction}}
        @srWorkspaceFilter={{this.srWorkspaceFilter}}
      />
    `);

    // Wait for component to render
    await new Promise(resolve => setTimeout(resolve, 100));

    // Assert - Should preserve existing slider functionality
    assert.dom('[data-test-id="add-item-modal-header"], #add-item-modal-header').exists(
      'Modal header should be present');
    
    assert.ok(this.lastAPICall, 'API call was made');
    assert.equal(this.lastAPICall.filter, 'non_bundle',
      'Should apply loaner items filter when shouldShowLoanerItems is true');
    assert.equal(this.lastAPICall.applicable_to_workspace_id, '2',
      'Should include workspace filtering alongside existing functionality');
  });
});
