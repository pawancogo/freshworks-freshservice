import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { setupWindowMock } from 'ember-window-mock';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import clientTableHeadersWithPortal from 'freshservice/mirage/fixtures/workspaces/client-table-headers-with-portal';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

async function renderComponent() {
  await render(hbs`<ModuleClients::List 
        @modelView={{this.model.view}}
        @modelParams = {{this.model.params}}
        @updateIndexPage = {{this.updateIndexPage}}
    />`);
}

const TEST_USER = {
  preferences: { shortcuts_enabled: true },
  isAdmin: true,
  privileges: [
    'view_workspace',
    'manage_workspace'
  ]
};

const TEST_ACCOUNT = {
  msp: true,
};

const DEFAULT_PARAMS = {
  order_by: 'updated_at',
  order_type: 'asc',
  page: 1,
  per_page: 20,
  query_hash: undefined,
  view: 'active',
};

const viewPayload = {
  data: {
    id: 'active',
    type: 'workspace-filter',
    name: 'fs.common.module_views.default_views.active',
    attributes: {
      queryHash: []
    },
  }
};

let defaultView;

module('Integration | Component | clients | list', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupWindowMock(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    stubCurrentUser(TEST_USER);
    stubCurrentAccount(TEST_ACCOUNT);
    this.store = this.owner.lookup('service:store');
    this.clientsService = this.owner.lookup('service:clients');
    this.owner.lookup('service:moment').setLocale('en');
    this.clientsService.pageParamsPref = { page: 1, order_by: 'updated_at', order_type: 'asc' };

    defaultView = this.store.push(viewPayload);

    this.setProperties({
      model: { params: DEFAULT_PARAMS, view: defaultView },
      updateIndexPage: sinon.spy(),
    });
  });

  test('MSP_ENV: Should render the clients list with correct default view and portal columns', async function (assert) {
    this.server.get('/api/_/workspace_views/headers', () => {
      return { headers: clientTableHeadersWithPortal };
    });
    
    await renderComponent();

    assert
      .dom('.clients-list-table')
      .exists('The ClientsList component renders');
    assert
      .dom('[data-test-row-count="2"]')
      .exists('The table body has the correct row count');
    assert
      .dom('.clients-list-table table thead th')
      .exists({ count: 8 }, 'Display correct columns including portal mapping');
    assert.dom('.view-selected').hasText(
      this.intl.t('fs.common.module_views.workspace.active'),
      'The title displays default view active as the text'
    );
  });
  
  test('MSP_ENV: it supports pagination', async function (assert) {
    await renderComponent();
    // In fixture, both the pages has 2 records only. 
    // In this test we are ensuring the buttons are not disabled as it has next page. 
    assert
      .dom('[data-test-row-count="2"]')
      .exists('The table body has the correct row count');
    
    await click('[data-test-id = "pageNavNext"]');

    assert
      .dom('[data-test-row-count="2"]')
      .exists('The table body has the correct row count');
  });

  test('MSP_ENV: it should show error toast if request failed', async function (assert) {
    assert.expect(1);
  
    // Spy on the flashMessages service
    const flashMessages = this.owner.lookup('service:flashMessages');
    const errorToastSpy = sinon.spy(flashMessages, 'danger'); // Spying on 'danger'
  
    // Mock the store.query method to throw an error
    const store = this.owner.lookup('service:store');
    const queryStub = sinon.stub(store, 'query').rejects(new Error('Mock error'));
  
    await renderComponent();
  
    assert.ok(
      errorToastSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')),
      'Error toast is shown with the correct message'
    );
    queryStub.restore();
    errorToastSpy.restore();
  });
  
  test('MSP_ENV: it transitions to clients.new route when button is clicked', async function (assert) {
    assert.expect(2);
    const router = this.owner.lookup('service:router');

    await renderComponent();
  
    assert.dom('[data-test-id="create-client"]').exists('The add client button is rendered');

    // Simulate the button click
    await click('[data-test-id="create-client"]');

    assert.equal(router.currentRouteName, 'clients.new', 'current route is clients.new');
  });

  test('MSP_ENV: updateIndexPage is called on pageNavNext click', async function (assert) {

    await renderComponent();

    await click('[data-test-id = "pageNavNext"]');

    this.setProperties({
      model: { params: { ...DEFAULT_PARAMS, page: 2 }, view: defaultView },
    });

    assert.ok(this.updateIndexPage.calledOnce, 'Update is called on page change');
  });

  test('MSP_ENV: Filter button (view-query-form-trigger) is rendered and clickable', async function (assert) {
    assert.expect(4);

    // Render the component
    await renderComponent();

    // Check if the filter button is rendered
    assert.dom('#view-query-form-trigger').exists('Filter tickets button is shown');

    // Check if the sidebar is opened
    assert.dom('.page-sidebar').exists('Sidebar is opened by default');

    // Simulate a click on the filter button
    await click('#view-query-form-trigger');

    // Check if the sidebar is opened
     assert.dom('.page-sidebar').doesNotExist('Sidebar is close after clicking the filter button');

    // Simulate a click on the filter button
    await click('#view-query-form-trigger');

    // Check if the sidebar is opened
    assert.dom('.page-sidebar').exists('Sidebar is opened after clicking the filter button');
  });

  test('MSP_ENV: UiComponents::CommonModule::ViewQueryForm is rendered in the sidebar', async function (assert) {
    assert.expect(1);

    // Render the component
    await renderComponent();

    // Check if the ViewQueryForm component is rendered
    assert.dom('[data-test-field-name="client-filter-form"]').exists('ViewQueryForm component is rendered in the sidebar');

  });

  test('MSP_ENV: UiComponents::CommonModule::ViewQueryForm has the correct status field', async function (assert) {
    assert.expect(1);

    // Render the component
    await renderComponent();

    // Check if the status field is rendered in the ViewQueryForm
    assert.dom('[data-test-field-name="state"]').exists('Status field is rendered in the ViewQueryForm');
  });

  test('MSP_ENV: On applying filters, query hash is updated in the URL and storage', async function (assert) {
    assert.expect(1);

    // Mock the clientService
    const clientService = this.owner.lookup('service:clients');
    clientService.viewQueryHash = null;

    // Render the component
    await renderComponent();

    // Find the status input field
    const statusInput = '[data-test-field-name="state"] input';
    await click(statusInput); // Click to open the dropdown

    // Select the "Active" option using a stable selector
    await click('.ember-power-select-option[data-option-index="0"]'); // Use `data-option-index` to select the first option

    // Simulate applying filters
    await click('[data-test-id="view-query-form-submit"]');

    // Check if the query hash is updated in the clientService
    assert.ok(clientService.viewQueryHash, 'Query hash is updated in the clientService');
  });
});