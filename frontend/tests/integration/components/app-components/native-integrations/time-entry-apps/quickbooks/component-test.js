import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { singularize } from 'ember-inflector';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubNativeService } from 'freshservice/tests/lib/stub-native-service';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { quickbooksPage, quickbooksSelectors } from 'freshservice/tests/pages/components/app-components/module-native-integrations/quickbooks';

const quickBooksRenderer = {
  async renderComponent(store, currentUser) {
    this.timeEntryModel = store.createRecord('time-entry', {
      agentId: currentUser.userId,
      executedAt: new Date(),
      billable: true
    });
    this.ticketModuleId = 1,
    this.app = {
      appName: 'quickbooks',
      displayName: 'QuickBooks',
      config: {
        enable: true,
        checked: true
      },
      component: 'app-components/native-integrations/time-entry-apps/quickbooks',
      image: '/a/assets/images/integrated-apps/time-entry-apps/quickbooks.svg'
    };


    await render(
      hbs`<AppComponents::NativeIntegrations::TimeEntryApps::Quickbooks
        @model={{this.model}}
        @moduleId={{this.ticketModuleId}}
        @actionType="add"
        @timeEntryModel={{this.timeEntryModel}}
        @checked={{this.app.config.checked}}
        @enabled={{this.app.config.enable}}
        @app={{this.app}}
      />`
    );
  }
};

const prepModuleProps = async (context, module, id) => {
  const modelName = singularize(module);
  const includeHash = { tickets: 'stats', problems: 'requester' };
  const model = await context.store.findRecord(modelName, id, { include: includeHash[module] });

  context.set('model', model);
  context.set('module', module);
};

module('Integration | Component | app-components | native-integrations | time-entry-apps | quickbooks', function (hooks) {
  setupRenderingTest(hooks);
  setupSinonSandbox(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.currentUser = this.owner.lookup('service:current-user');
    this.server.loadFixtures('tickets');
    this.server.loadFixtures('users');
    this.server.loadFixtures('problems');
    stubCurrentAccount();
  });
  hooks.afterEach(function () {
    this.store.destroy();
    this.currentUser.destroy();
  });

  test('quickbooks model has all fields', async function (assert) {
    stubNativeService(['quickbooks']);
    await prepModuleProps(this, 'tickets', 375);
    await quickBooksRenderer.renderComponent(this.store, this.currentUser);
    assert.ok(quickbooksPage.employeeIsVisible, 'employee accordion is present, as expected');
    assert.ok(quickbooksPage.customerIsVisible, 'customer accordion is present, as expected');
    assert.ok(quickbooksPage.serviceIsVisible, 'service accordion is present, as expected');
    assert.ok(quickbooksSelectors.description, 'Request for Andrea : Dell Monitor');
  });

  test('Pre selected value for employee', async function (assert) {
    stubNativeService(['quickbooks']);
    await prepModuleProps(this, 'tickets', 374);
    await quickBooksRenderer.renderComponent(this.store, this.currentUser);
    assert.ok(quickbooksSelectors.selectedEmp, "Sweta S");
  });

  test('Auto populate customer based on requester email or name', async function (assert) {
    //Auto populated customer is based on requester name
    stubNativeService(['quickbooks']);
    await prepModuleProps(this, 'tickets', 373);
    await quickBooksRenderer.renderComponent(this.store, this.currentUser);
    assert.equal(quickbooksPage.selectedCustomer, "Cool Cars", "Customer is auto populated based on requester name");

    //Auto populated customer is based on requester email
    await prepModuleProps(this, 'tickets', 375);
    await quickBooksRenderer.renderComponent(this.store, this.currentUser);
    assert.equal(quickbooksPage.selectedCustomer, "Amy's Bird Sanctuary", "Customer is auto populated based on requester email");
  });

  test('all fields are selectable', async function (assert) {
    stubNativeService(['quickbooks']);
    await prepModuleProps(this, 'tickets', 375);
    await quickBooksRenderer.renderComponent(this.store, this.currentUser);

    await quickbooksPage.openEmpDropdown();
    await quickbooksPage.selectEmpFromDropdown();
    assert.ok(quickbooksSelectors.selectedEmp, "Emily Platt");

    await quickbooksPage.openCustomerDropdown();
    await quickbooksPage.selectCustomerFromDropdown();
    assert.ok(quickbooksSelectors.selectedCus, "Cool Cars");

    await quickbooksPage.openServiceDropdown();
    await quickbooksPage.selectServiceFromDropdown();
    assert.ok(quickbooksSelectors.selctedService, "Concrete");
  });
})